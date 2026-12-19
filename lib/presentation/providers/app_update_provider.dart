import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../data/services/app_update_service.dart';

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  updateAvailable,
  downloading,
  readyToInstall,
  permissionRequired,
  error,
}

class AppUpdateState {
  final AppUpdateStatus status;
  final String currentVersion;
  final GitHubRelease? latestRelease;
  final double downloadProgress;
  final int downloadedBytes;
  final int totalBytes;
  final String? downloadedFilePath;
  final String? errorMessage;
  final bool hasAutoChecked;

  const AppUpdateState({
    this.status = AppUpdateStatus.idle,
    this.currentVersion = AppConstants.appVersion,
    this.latestRelease,
    this.downloadProgress = 0.0,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.downloadedFilePath,
    this.errorMessage,
    this.hasAutoChecked = false,
  });

  bool get isChecking => status == AppUpdateStatus.checking;
  bool get isDownloading => status == AppUpdateStatus.downloading;
  bool get hasUpdate =>
      latestRelease != null &&
      AppUpdateService.isNewerVersion(latestRelease!.version, currentVersion);

  AppUpdateState copyWith({
    AppUpdateStatus? status,
    String? currentVersion,
    GitHubRelease? latestRelease,
    double? downloadProgress,
    int? downloadedBytes,
    int? totalBytes,
    String? downloadedFilePath,
    String? errorMessage,
    bool clearError = false,
    bool? hasAutoChecked,
  }) {
    return AppUpdateState(
      status: status ?? this.status,
      currentVersion: currentVersion ?? this.currentVersion,
      latestRelease: latestRelease ?? this.latestRelease,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedFilePath: downloadedFilePath ?? this.downloadedFilePath,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      hasAutoChecked: hasAutoChecked ?? this.hasAutoChecked,
    );
  }
}

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  return AppUpdateService();
});

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  CancelToken? _cancelToken;

  AppUpdateService get _service => ref.read(appUpdateServiceProvider);

  @override
  AppUpdateState build() {
    ref.onDispose(() {
      _cancelToken?.cancel('Provider disposed');
    });
    return const AppUpdateState();
  }

  /// Checks GitHub for a newer release.
  /// When [silent] is true, network errors do not surface as error UI.
  /// Returns `true` if a newer update is available.
  Future<bool> checkForUpdate({bool silent = false}) async {
    if (state.isChecking || state.isDownloading) {
      return state.hasUpdate;
    }

    if (silent && state.hasAutoChecked) {
      return false;
    }

    state = state.copyWith(
      status: AppUpdateStatus.checking,
      clearError: true,
      hasAutoChecked: silent ? true : state.hasAutoChecked,
    );

    try {
      final result = await _service.checkForUpdate();
      if (result.hasUpdate) {
        state = state.copyWith(
          status: AppUpdateStatus.updateAvailable,
          currentVersion: result.currentVersion,
          latestRelease: result.latestRelease,
          downloadProgress: 0.0,
          downloadedBytes: 0,
          totalBytes: result.latestRelease.apkSizeBytes ?? 0,
          clearError: true,
        );
        return true;
      } else {
        state = state.copyWith(
          status: AppUpdateStatus.upToDate,
          currentVersion: result.currentVersion,
          latestRelease: result.latestRelease,
          clearError: true,
        );
        return false;
      }
    } catch (e) {
      if (silent) {
        state = state.copyWith(
          status: AppUpdateStatus.idle,
          clearError: true,
        );
      } else {
        final msg = e is AppUpdateException ? e.message : 'Unable to check for updates.';
        state = state.copyWith(
          status: AppUpdateStatus.error,
          errorMessage: msg,
        );
      }
      return false;
    }
  }

  /// Downloads the APK for the latest release and launches the Android installer.
  Future<void> downloadAndInstall() async {
    final release = state.latestRelease;
    if (release == null || state.isDownloading) return;

    if (!release.hasApkAsset) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        errorMessage: 'No APK found in this GitHub release.',
      );
      return;
    }

    _cancelToken?.cancel();
    _cancelToken = CancelToken();

    state = state.copyWith(
      status: AppUpdateStatus.downloading,
      downloadProgress: 0.0,
      downloadedBytes: 0,
      totalBytes: release.apkSizeBytes ?? 0,
      clearError: true,
    );

    try {
      final path = await _service.downloadApk(
        release,
        cancelToken: _cancelToken,
        onProgress: (received, total) {
          final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          state = state.copyWith(
            status: AppUpdateStatus.downloading,
            downloadedBytes: received,
            totalBytes: total,
            downloadProgress: progress,
          );
        },
      );

      state = state.copyWith(
        status: AppUpdateStatus.readyToInstall,
        downloadProgress: 1.0,
        downloadedFilePath: path,
        clearError: true,
      );

      await installDownloadedApk();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        state = state.copyWith(
          status: AppUpdateStatus.updateAvailable,
          downloadProgress: 0.0,
          downloadedBytes: 0,
          clearError: true,
        );
        return;
      }
      state = state.copyWith(
        status: AppUpdateStatus.error,
        errorMessage: 'Download failed. Please check your connection and retry.',
      );
    } catch (e) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        errorMessage: e is AppUpdateException ? e.message : 'Download failed.',
      );
    } finally {
      _cancelToken = null;
    }
  }

  /// Launches the Android package installer for an already-downloaded APK.
  Future<void> installDownloadedApk() async {
    final path = state.downloadedFilePath;
    if (path == null || path.isEmpty) return;

    try {
      final result = await _service.installApk(path);
      switch (result) {
        case ApkInstallResult.launched:
          state = state.copyWith(
            status: AppUpdateStatus.readyToInstall,
            clearError: true,
          );
          break;
        case ApkInstallResult.permissionRequired:
          state = state.copyWith(
            status: AppUpdateStatus.permissionRequired,
            clearError: true,
          );
          break;
        case ApkInstallResult.unsupportedPlatform:
          state = state.copyWith(
            status: AppUpdateStatus.error,
            errorMessage: 'Direct APK install is only supported on Android.',
          );
          break;
      }
    } catch (e) {
      state = state.copyWith(
        status: AppUpdateStatus.error,
        errorMessage: e is AppUpdateException ? e.message : 'Failed to start installer.',
      );
    }
  }

  void cancelDownload() {
    _cancelToken?.cancel('Cancelled by user');
    _cancelToken = null;
    state = state.copyWith(
      status: AppUpdateStatus.updateAvailable,
      downloadProgress: 0.0,
      downloadedBytes: 0,
      clearError: true,
    );
  }
}

final appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(AppUpdateNotifier.new);
