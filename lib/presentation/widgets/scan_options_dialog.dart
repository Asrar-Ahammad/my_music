import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/retro_theme.dart';
import '../../core/theme/retro_typography.dart';
import '../../core/theme/material_theme.dart';
import '../../core/utils/permission_helper.dart';
import '../../data/services/file_scanner_service.dart';
import '../providers/equalizer_provider.dart';
import '../providers/library_provider.dart';
import 'retro_badge.dart';
import 'retro_button.dart';
import 'retro_icon.dart';
import 'retro_toast.dart';

class ScanOptionsDialog extends ConsumerStatefulWidget {
  const ScanOptionsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => const ScanOptionsDialog(),
    );
  }

  @override
  ConsumerState<ScanOptionsDialog> createState() => _ScanOptionsDialogState();
}

class _ScanOptionsDialogState extends ConsumerState<ScanOptionsDialog> {
  String _status = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMd3 = Theme.of(context).extension<MaterialThemeTokens>() != null;
    final retro = context.retro;
    final libraryNotifier = ref.read(libraryProvider.notifier);
    final settingsRepo = ref.read(settingsRepositoryProvider);

    return AlertDialog(
      backgroundColor: isMd3 ? context.md3.surfaceContainerHigh : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: isMd3 ? BorderRadius.circular(28) : BorderRadius.zero,
      ),
      title: Row(
        children: [
          RetroIcon('folder', size: 24, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isMd3 ? 'Import Local Music' : 'IMPORT LOCAL MUSIC',
              style: isMd3
                  ? theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    )
                  : RetroTypography.pixelHeader(
                      color: theme.colorScheme.onSurface,
                      fontSize: 12,
                    ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                // Option 1: Select Specific Music Folder
                _buildOptionButton(
                  title: isMd3 ? 'Select Music Folder' : 'SELECT MUSIC FOLDER',
                  subtitle: 'Choose a specific folder from device storage',
                  badge: 'RECOMMENDED',
                  badgeColor: isMd3 ? theme.colorScheme.primaryContainer : retro.accentGreen,
                  badgeTextColor: isMd3 ? theme.colorScheme.onPrimaryContainer : Colors.black,
                  icon: 'folder',
                  iconBg: isMd3 ? theme.colorScheme.primaryContainer : retro.accentGreen,
                  iconColor: isMd3 ? theme.colorScheme.primary : Colors.black,
                  onPressed: () async {
                    try {
                      await PermissionHelper.requestStoragePermission();
                    } catch (_) {}

                    try {
                      final picked = await FilePickerPlatform.instance.getDirectoryPath();
                      if (picked != null && picked.isNotEmpty) {
                        final normalized = FileScannerService.normalizeFolderPath(picked);
                        await settingsRepo.addScanFolder(normalized);
                        await libraryNotifier.loadLibrary();
                        final total = ref.read(libraryProvider).allSongs.length;
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          RetroToast.show(
                            context,
                            'ADDED: ${normalized.split('/').last} ($total TOTAL TRACKS)',
                            icon: 'folder',
                            iconColor: theme.colorScheme.secondary,
                          );
                        }
                      }
                    } catch (e) {
                      setState(() => _status = 'Folder picker note: $e');
                    }
                  },
                ),
                const SizedBox(height: 8),

                // Option 2: Quick Rescan Existing Library
                _buildOptionButton(
                  title: isMd3 ? 'Quick Rescan' : 'QUICK RESCAN',
                  subtitle: 'Reload music from known folders & cache',
                  badge: null,
                  icon: 'refresh',
                  iconBg: isMd3 ? theme.colorScheme.surfaceContainerHighest : retro.cardColor,
                  iconColor: isMd3 ? theme.colorScheme.primary : theme.colorScheme.primary,
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await libraryNotifier.rescanLibrary();
                    if (context.mounted) {
                      final total = ref.read(libraryProvider).allSongs.length;
                      RetroToast.show(
                        context,
                        'RESCAN COMPLETE: $total TRACKS LOADED',
                        icon: 'refresh',
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),

                // Option 3: Full Deep Device Storage Scan
                _buildOptionButton(
                  title: isMd3 ? 'Deep Storage Scan' : 'DEEP STORAGE SCAN',
                  subtitle: 'Search all shared storage for audio files',
                  badge: 'SLOW',
                  badgeColor: isMd3 ? theme.colorScheme.errorContainer : retro.accentYellow,
                  badgeTextColor: isMd3 ? theme.colorScheme.onErrorContainer : Colors.black,
                  icon: 'search',
                  iconBg: isMd3 ? theme.colorScheme.surfaceContainerHighest : retro.cardColor,
                  iconColor: isMd3 ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onSurface,
                  onPressed: () async {
                    Navigator.of(context).pop();
                    RetroToast.show(
                      context,
                      'STARTING DEEP SCAN...',
                      icon: 'search',
                    );
                    try {
                      await libraryNotifier.rescanLibrary();
                      if (context.mounted) {
                        final total = ref.read(libraryProvider).allSongs.length;
                        RetroToast.show(
                          context,
                          'SCAN FINISHED: $total TRACKS IN LIBRARY',
                          icon: 'check',
                          iconColor: theme.colorScheme.secondary,
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        RetroToast.show(
                          context,
                          'SCAN ERROR: $e',
                          icon: 'close',
                          iconColor: theme.colorScheme.error,
                        );
                      }
                    }
                  },
                ),

                if (_status.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isMd3 ? theme.colorScheme.errorContainer : retro.cardColor,
                      border: isMd3
                          ? null
                          : Border.all(
                              color: retro.borderColor,
                              width: 1.5,
                            ),
                      borderRadius: isMd3 ? BorderRadius.circular(8) : BorderRadius.zero,
                    ),
                    child: Text(
                      _status,
                      style: isMd3
                          ? theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer)
                          : RetroTypography.retroMono(color: theme.colorScheme.onSurface, fontSize: 13),
                    ),
                  ),
                ],
            ],
          ),
        ),
      ),
      actions: [
        RetroButton(
          isCompact: true,
          label: isMd3 ? 'Cancel' : 'CANCEL',
          md3Text: isMd3,
          backgroundColor: retro.cardColor,
          textColor: theme.colorScheme.onSurface,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  Widget _buildOptionButton({
    required String title,
    required String subtitle,
    String? badge,
    Color? badgeColor,
    Color? badgeTextColor,
    required String icon,
    required Color iconBg,
    required Color iconColor,
    required VoidCallback onPressed,
  }) {
    final theme = Theme.of(context);
    final isMd3 = Theme.of(context).extension<MaterialThemeTokens>() != null;
    final retro = context.retro;

    if (isMd3) {
      final md3 = context.md3;
      return Material(
        color: md3.surfaceContainer,
        borderRadius: md3.radiusMedium,
        child: InkWell(
          onTap: onPressed,
          borderRadius: md3.radiusMedium,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: RetroIcon(icon, size: 20, color: iconColor),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 6),
                            RetroBadge(
                              text: badge,
                              backgroundColor: badgeColor ?? theme.colorScheme.primaryContainer,
                              textColor: badgeTextColor ?? theme.colorScheme.onPrimaryContainer,
                              fontSize: 10,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: retro.cardColor,
          border: Border.all(
            color: retro.borderColor,
            width: 2.5,
          ),
          borderRadius: BorderRadius.zero,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                border: Border.all(
                  color: retro.borderColor,
                  width: 2.0,
                ),
                borderRadius: BorderRadius.zero,
              ),
              child: Center(
                child: RetroIcon(icon, size: 20, color: iconColor),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: RetroTypography.pixelBadge(
                            color: theme.colorScheme.onSurface,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 5),
                        RetroBadge(
                          text: badge,
                          backgroundColor: badgeColor ?? retro.accentGreen,
                          textColor: badgeTextColor ?? Colors.black,
                          fontSize: 6.5,
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: RetroTypography.retroMono(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      fontSize: 12.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            RetroIcon(
              'skip_next',
              size: 16,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }
}
