import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_constants.dart';

/// Parsed metadata for a GitHub Release returned by the GitHub REST API.
class GitHubRelease {
  final String tagName;
  final String version;
  final String name;
  final String changelog;
  final DateTime? publishedAt;
  final String htmlUrl;
  final String? apkDownloadUrl;
  final String? apkFileName;
  final int? apkSizeBytes;

  const GitHubRelease({
    required this.tagName,
    required this.version,
    required this.name,
    required this.changelog,
    this.publishedAt,
    required this.htmlUrl,
    this.apkDownloadUrl,
    this.apkFileName,
    this.apkSizeBytes,
  });

  bool get hasApkAsset => apkDownloadUrl != null && apkDownloadUrl!.isNotEmpty;

  factory GitHubRelease.fromJson(Map<String, dynamic> json) {
    final tagName = (json['tag_name'] as String? ?? '').trim();
    final version = normalizeVersion(tagName);
    final rawName = (json['name'] as String? ?? '').trim();
    final name = rawName.isNotEmpty ? rawName : (tagName.isNotEmpty ? tagName : 'New Release');
    final body = (json['body'] as String? ?? '').trim();
    final publishedRaw = json['published_at'] as String?;
    final publishedAt = publishedRaw != null ? DateTime.tryParse(publishedRaw) : null;
    final htmlUrl = (json['html_url'] as String? ?? '').trim();

    // Pick the best APK asset if attached to the release.
    final assets = (json['assets'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .where((asset) {
          final fileName = (asset['name'] as String? ?? '').toLowerCase();
          return fileName.endsWith('.apk');
        })
        .toList();

    Map<String, dynamic>? chosenAsset;
    if (assets.isNotEmpty) {
      chosenAsset = assets.firstWhere(
        (a) => (a['name'] as String? ?? '').toLowerCase().contains('arm64'),
        orElse: () => assets.firstWhere(
          (a) => (a['name'] as String? ?? '').toLowerCase().contains('release'),
          orElse: () => assets.first,
        ),
      );
    }

    return GitHubRelease(
      tagName: tagName,
      version: version,
      name: name,
      changelog: body,
      publishedAt: publishedAt,
      htmlUrl: htmlUrl,
      apkDownloadUrl: chosenAsset?['browser_download_url'] as String?,
      apkFileName: chosenAsset?['name'] as String?,
      apkSizeBytes: (chosenAsset?['size'] as num?)?.toInt(),
    );
  }

  /// Strips leading `v`/`V` and build metadata (`+15`) from version strings.
  static String normalizeVersion(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('v') || cleaned.startsWith('V')) {
      cleaned = cleaned.substring(1);
    }
    final plusIdx = cleaned.indexOf('+');
    if (plusIdx != -1) {
      cleaned = cleaned.substring(0, plusIdx);
    }
    final dashIdx = cleaned.indexOf('-');
    if (dashIdx != -1) {
      cleaned = cleaned.substring(0, dashIdx);
    }
    return cleaned.trim();
  }
}

class UpdateCheckResult {
  final bool hasUpdate;
  final String currentVersion;
  final GitHubRelease latestRelease;

  const UpdateCheckResult({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestRelease,
  });
}

enum ApkInstallResult {
  launched,
  permissionRequired,
  unsupportedPlatform,
}

class AppUpdateException implements Exception {
  final String message;
  const AppUpdateException(this.message);

  @override
  String toString() => message;
}

/// Checks GitHub Releases, downloads APK assets with progress, and triggers
/// the native Android package installer via [MethodChannel].
class AppUpdateService {
  static const MethodChannel _channel = MethodChannel('com.retro.mymusic/app_updater');

  final Dio _dio;
  final String releaseUrl;

  AppUpdateService({
    Dio? dio,
    this.releaseUrl = AppConstants.githubLatestReleaseUrl,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 60),
                headers: const {
                  'Accept': 'application/vnd.github+json',
                },
              ),
            );

  /// Returns true when [remote] is strictly newer than [current] using semver comparison.
  static bool isNewerVersion(String remote, String current) {
    final remoteParts = _parseVersionParts(GitHubRelease.normalizeVersion(remote));
    final currentParts = _parseVersionParts(GitHubRelease.normalizeVersion(current));
    if (remoteParts.isEmpty) return false;

    final maxLen = remoteParts.length > currentParts.length
        ? remoteParts.length
        : currentParts.length;

    for (int i = 0; i < maxLen; i++) {
      final r = i < remoteParts.length ? remoteParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    return false;
  }

  static List<int> _parseVersionParts(String version) {
    if (version.isEmpty) return const [];
    return version
        .split('.')
        .map((segment) => int.tryParse(segment.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  /// Fetches the installed app's version name on Android, falling back to [AppConstants.appVersion].
  Future<String> getCurrentVersion() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final version = await _channel.invokeMethod<String>('getAppVersion');
        if (version != null && version.trim().isNotEmpty) {
          return GitHubRelease.normalizeVersion(version);
        }
      } catch (_) {
        // Fallback to compile-time constant.
      }
    }
    return GitHubRelease.normalizeVersion(AppConstants.appVersion);
  }

  /// Queries GitHub's latest release endpoint and compares with the installed version.
  Future<UpdateCheckResult> checkForUpdate() async {
    final currentVersion = await getCurrentVersion();

    try {
      final response = await _dio.get<Map<String, dynamic>>(releaseUrl);
      final data = response.data;
      if (data == null) {
        throw const AppUpdateException('Empty response from GitHub.');
      }
      final release = GitHubRelease.fromJson(data);
      final hasUpdate = isNewerVersion(release.version, currentVersion);
      return UpdateCheckResult(
        hasUpdate: hasUpdate,
        currentVersion: currentVersion,
        latestRelease: release,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        throw const AppUpdateException('No published releases found on GitHub.');
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw const AppUpdateException('Connection timed out. Please try again.');
      }
      if (e.type == DioExceptionType.connectionError) {
        throw const AppUpdateException('No internet connection.');
      }
      throw AppUpdateException(e.message ?? 'Failed to check for updates.');
    }
  }

  /// Downloads the release APK into the app cache directory exposed by FileProvider.
  Future<String> downloadApk(
    GitHubRelease release, {
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    final url = release.apkDownloadUrl;
    if (url == null || url.isEmpty) {
      throw const AppUpdateException('This release does not include an APK file.');
    }

    final tempDir = await getTemporaryDirectory();
    final updatesDir = Directory(p.join(tempDir.path, 'updates'));
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    // Remove older cached APK files to keep storage clean.
    try {
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          await entity.delete();
        }
      }
    } catch (_) {}

    final safeName = (release.apkFileName ?? 'my_music_${release.version}.apk')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final savePath = p.join(updatesDir.path, safeName);

    await _dio.download(
      url,
      savePath,
      cancelToken: cancelToken,
      options: Options(
        receiveTimeout: const Duration(minutes: 10),
        followRedirects: true,
        headers: const {'Accept': 'application/octet-stream'},
      ),
      onReceiveProgress: (received, total) {
        onProgress(received, total > 0 ? total : (release.apkSizeBytes ?? 0));
      },
    );

    return savePath;
  }

  /// Returns true if Android allows this app to launch the package installer.
  Future<bool> canInstallPackages() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system "Install unknown apps" settings page for this app.
  Future<void> openInstallPermissionSettings() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('openInstallPermissionSettings');
    } catch (_) {}
  }

  /// Checks permission and launches the Android APK installer for [filePath].
  Future<ApkInstallResult> installApk(String filePath) async {
    if (kIsWeb || !Platform.isAndroid) {
      return ApkInstallResult.unsupportedPlatform;
    }

    final allowed = await canInstallPackages();
    if (!allowed) {
      await openInstallPermissionSettings();
      return ApkInstallResult.permissionRequired;
    }

    try {
      await _channel.invokeMethod<bool>('installApk', {'path': filePath});
      return ApkInstallResult.launched;
    } on PlatformException catch (e) {
      throw AppUpdateException(e.message ?? 'Could not launch APK installer.');
    }
  }
}
