import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/retro_theme.dart';
import '../../core/theme/retro_typography.dart';
import '../providers/app_update_provider.dart';
import 'retro_badge.dart';
import 'retro_button.dart';
import 'retro_icon.dart';

/// Retro-styled modal dialog displaying a new GitHub Release, its changelog,
/// live APK download progress, and direct in-app install controls.
class AppUpdateDialog extends ConsumerWidget {
  const AppUpdateDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const AppUpdateDialog(),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  String _formatChangelog(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '• Performance improvements and bug fixes.';
    }
    return trimmed
        .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\*\*(.*?)\*\*'), r'$1')
        .replaceAll(RegExp(r'^[-*]\s+', multiLine: true), '• ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(appUpdateProvider);
    final updateNotifier = ref.read(appUpdateProvider.notifier);
    final release = updateState.latestRelease;
    final theme = Theme.of(context);
    final retro = context.retro;

    final isDownloading = updateState.isDownloading;
    final isReadyToInstall = updateState.status == AppUpdateStatus.readyToInstall;
    final needsPermission = updateState.status == AppUpdateStatus.permissionRequired;
    final isError = updateState.status == AppUpdateStatus.error;

    return PopScope(
      canPop: !isDownloading,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border.all(color: retro.borderColor, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                offset: const Offset(4, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: retro.cardColor,
                  border: Border(
                    bottom: BorderSide(color: retro.borderColor, width: 2.0),
                  ),
                ),
                child: Row(
                  children: [
                    RetroIcon(
                      'arrow_down',
                      size: 18,
                      color: retro.accentYellow,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'UPDATE AVAILABLE',
                        style: RetroTypography.pixelHeader(
                          color: theme.colorScheme.onSurface,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    if (!isDownloading)
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: RetroIcon(
                            'close',
                            size: 16,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Version comparison badges
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        RetroBadge(
                          text: 'v${updateState.currentVersion}',
                          backgroundColor: retro.cardColor,
                          textColor: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                          fontSize: 8.5,
                        ),
                        Text(
                          '→',
                          style: RetroTypography.pixelHeader(
                            color: theme.colorScheme.primary,
                            fontSize: 10,
                          ),
                        ),
                        RetroBadge(
                          text: 'v${release?.version ?? ''}',
                          backgroundColor: retro.accentYellow,
                          textColor: Colors.black,
                          fontSize: 8.5,
                        ),
                        if (release?.apkSizeBytes != null && release!.apkSizeBytes! > 0)
                          RetroBadge(
                            text: _formatBytes(release.apkSizeBytes!),
                            backgroundColor: retro.cardColor,
                            textColor: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                            fontSize: 7.5,
                          ),
                      ],
                    ),

                    if (release != null && release.name.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        release.name,
                        style: RetroTypography.pixelBadge(
                          color: theme.colorScheme.primary,
                          fontSize: 9.5,
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),
                    Text(
                      "WHAT'S NEW",
                      style: RetroTypography.pixelBadge(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                        fontSize: 8.0,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Scrollable release notes box
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 200),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: retro.cardColor.withValues(alpha: 0.55),
                        border: Border.all(
                          color: retro.borderColor.withValues(alpha: 0.65),
                          width: 1.5,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          _formatChangelog(release?.changelog ?? ''),
                          style: RetroTypography.retroMono(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.9),
                            fontSize: 14.0,
                            height: 1.38,
                          ),
                        ),
                      ),
                    ),

                    // Download progress bar
                    if (isDownloading) ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'DOWNLOADING...',
                            style: RetroTypography.pixelBadge(
                              color: retro.accentYellow,
                              fontSize: 8.0,
                            ),
                          ),
                          Text(
                            updateState.totalBytes > 0
                                ? '${(updateState.downloadProgress * 100).toStringAsFixed(0)}%  (${_formatBytes(updateState.downloadedBytes)} / ${_formatBytes(updateState.totalBytes)})'
                                : _formatBytes(updateState.downloadedBytes),
                            style: RetroTypography.retroMono(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 12,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: retro.cardColor,
                          border: Border.all(color: retro.borderColor, width: 1.5),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: updateState.downloadProgress.clamp(0.0, 1.0),
                          child: Container(color: retro.accentYellow),
                        ),
                      ),
                    ],

                    // Status notices
                    if (needsPermission) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: retro.accentYellow.withValues(alpha: 0.14),
                          border: Border.all(color: retro.accentYellow, width: 1.5),
                        ),
                        child: Text(
                          'Allow "Install unknown apps" for MyMusic in Settings, then tap INSTALL NOW.',
                          style: RetroTypography.retroMono(
                            color: theme.colorScheme.onSurface,
                            fontSize: 13.0,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],

                    if (isError && updateState.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.error.withValues(alpha: 0.14),
                          border: Border.all(color: theme.colorScheme.error, width: 1.5),
                        ),
                        child: Text(
                          updateState.errorMessage!,
                          style: RetroTypography.retroMono(
                            color: theme.colorScheme.onSurface,
                            fontSize: 13.0,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],

                    if (release != null && !release.hasApkAsset) ...[
                      const SizedBox(height: 12),
                      Text(
                        'No APK asset is attached to this release yet.',
                        style: RetroTypography.retroMono(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                          fontSize: 13.0,
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          child: RetroButton(
                            isCompact: true,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            label: isDownloading ? 'CANCEL' : 'LATER',
                            backgroundColor: retro.cardColor,
                            textColor: theme.colorScheme.onSurface,
                            borderColor: retro.borderColor,
                            onPressed: () {
                              if (isDownloading) {
                                updateNotifier.cancelDownload();
                              } else {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: RetroButton(
                            isCompact: true,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            icon: RetroIcon(
                              isReadyToInstall || needsPermission ? 'check' : 'arrow_down',
                              size: 14,
                              color: Colors.black,
                            ),
                            label: isDownloading
                                ? 'DOWNLOADING...'
                                : (isReadyToInstall || needsPermission)
                                    ? 'INSTALL NOW'
                                    : isError
                                        ? 'RETRY'
                                        : 'DOWNLOAD & INSTALL',
                            backgroundColor: isDownloading
                                ? retro.accentYellow.withValues(alpha: 0.5)
                                : retro.accentYellow,
                            textColor: Colors.black,
                            borderColor: retro.borderColor,
                            onPressed: isDownloading || release == null || !release.hasApkAsset
                                ? null
                                : () {
                                    if (isReadyToInstall || needsPermission) {
                                      updateNotifier.installDownloadedApk();
                                    } else {
                                      updateNotifier.downloadAndInstall();
                                    }
                                  },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
