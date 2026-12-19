import '../transfer/backup_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/retro_colors.dart';
import '../../../core/theme/retro_theme.dart';
import '../../../core/theme/retro_typography.dart';
import '../../../core/utils/permission_helper.dart';
import '../../../data/services/file_scanner_service.dart';
import '../../providers/equalizer_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/lyrics_settings_provider.dart';
import '../../providers/mini_player_settings_provider.dart';
import '../../providers/now_playing_settings_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/palette_provider.dart';
import '../../providers/font_provider.dart';
import '../../providers/spatial_audio_provider.dart';
import '../../providers/ai_settings_provider.dart';
import '../../providers/app_update_provider.dart';
import '../../providers/library_tagger_provider.dart';
import '../../widgets/app_update_dialog.dart';
import '../../widgets/retro_badge.dart';
import '../../widgets/retro_button.dart';
import '../../widgets/retro_card.dart';
import '../../widgets/retro_icon.dart';
import '../../widgets/retro_switch.dart';
import '../../widgets/retro_toast.dart';
import '../../widgets/scan_options_dialog.dart';
import '../onboarding/onboarding_screen.dart';
import '../spatial_audio/spatial_audio_screen.dart';

enum _Page {
  artwork('COVER ART', 'vinyl'),
  audio('SPATIAL AUDIO', 'headphone'),
  lyrics('SYNCED LYRICS', 'music'),
  library('MUSIC LIBRARY', 'folder'),
  tagging('AUDIO TAGGING', 'sparkles'),
  transfer('BACKUP & TRANSFER', 'share'),
  about('ABOUT & UPDATES', 'info');

  const _Page(this.label, this.icon);
  final String label;
  final String icon;
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final retro = context.retro;
    final dark = ref.watch(themeProvider);
    final mini = ref.watch(miniPlayerArtSettingsProvider).style.name;
    final player = ref.watch(nowPlayingArtSettingsProvider).style.name;
    final lyrics = ref.watch(lyricsSettingsProvider);
    final spatial = ref.watch(spatialAudioProvider);
    final ai = ref.watch(aiSettingsProvider);
    final tags = ref.watch(libraryTaggerProvider);
    final updates = ref.watch(appUpdateProvider);
    final count = ref.watch(libraryProvider.select((s) => s.allSongs.length));

    Widget group(List<Widget> children) => RetroCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: retro.borderColor.withValues(alpha: .3),
              ),
            child,
          ],
        ],
      ),
    );

    Widget row(_Page page, String summary) => Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => page == _Page.transfer ? const BackupScreen() : _SettingsDetail(page))),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              RetroIcon(page.icon, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      page.label,
                      style: RetroTypography.pixelBadge(
                        color: theme.colorScheme.onSurface,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      summary,
                      style: RetroTypography.retroMono(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: .78,
                        ),
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              RetroIcon(
                'chevron_right',
                size: 16,
                color: theme.colorScheme.onSurface,
              ),
            ],
          ),
        ),
      ),
    );

    Widget mode(bool night) {
      final selected = dark == night;
      final accent = night ? theme.colorScheme.primary : retro.accentYellow;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected
                ? accent.withValues(alpha: .20)
                : Colors.transparent,
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: selected
                    ? accent
                    : retro.borderColor.withValues(alpha: .5),
                width: selected ? 2 : 1,
              ),
            ),
            child: InkWell(
              onTap: () => ref.read(themeProvider.notifier).setDarkMode(night),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      RetroIcon(
                        night ? 'moon' : 'sun',
                        size: 17,
                        color: theme.colorScheme.onSurface,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          night ? 'DARK ARCADE' : 'LIGHT RETRO',
                          textAlign: TextAlign.center,
                          style: RetroTypography.pixelBadge(
                            color: theme.colorScheme.onSurface,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'SETTINGS',
          style: RetroTypography.pixelHeader(
            color: theme.colorScheme.onSurface,
            fontSize: 14,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _buildSectionHeader(context, '00', 'APPEARANCE'),
          group([
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [mode(false), const SizedBox(width: 10), mode(true)],
              ),
            ),
            const _PalettePicker(),
            const _FontPicker(),
          ]),
          _buildSectionHeader(context, '01', 'PLAYBACK'),
          group([
            row(
              _Page.artwork,
              mini == player
                  ? '${mini[0].toUpperCase()}${mini.substring(1)} on both players'
                  : 'Mini • $mini   Now playing • $player',
            ),
            row(
              _Page.audio,
              spatial.isEnabled
                  ? 'On • ${spatial.currentPreset}'
                  : 'Off • Studio and system audio',
            ),
            row(
              _Page.lyrics,
              lyrics.onlineLyricsEnabled
                  ? 'Online and local lyrics'
                  : 'Local lyrics only',
            ),
          ]),
          _buildSectionHeader(context, '02', 'LIBRARY & SYSTEM'),
          group([
            row(
              _Page.library,
              '$count ${count == 1 ? "song" : "songs"} • Import and scan',
            ),
            row(
              _Page.tagging,
              tags.isScanning
                  ? 'Scanning ${tags.scannedCount} of ${tags.totalCount}'
                  : ai.isAiEnabled
                  ? '${tags.taggedSongs.length} songs tagged'
                  : 'Off • Mood and genre',
            ),
            row(_Page.transfer, 'Send, receive or restore your library'),
            row(
              _Page.about,
              updates.hasUpdate
                  ? 'Update available • v${updates.latestRelease!.version}'
                  : 'v${updates.currentVersion} • Tour and credits',
            ),
          ]),
          const SizedBox(height: 28),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Made with ',
                  style: RetroTypography.pixelBadge(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    fontSize: 10.5,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.0),
                  child: RetroIcon(
                    'heart_filled',
                    size: 15,
                    color: Color(0xFFE53935),
                  ),
                ),
                Text(
                  ' by Asrar',
                  style: RetroTypography.pixelBadge(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String number,
    String title,
  ) {
    final theme = Theme.of(context);
    final retro = context.retro;
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12, left: 2, right: 2),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
              border: Border.all(
                color: theme.colorScheme.primary.computeLuminance() > 0.4
                    ? retro.borderColor
                    : theme.colorScheme.primary,
                width: 1.5,
              ),
              borderRadius: BorderRadius.zero,
            ),
            child: Text(
              number,
              style: RetroTypography.pixelBadge(
                color: theme.colorScheme.onPrimary,
                fontSize: 8.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 3,
            child: Text(
              title,
              style: RetroTypography.pixelBadge(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
                fontSize: 10.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.5,
              color: retro.borderColor.withValues(alpha: 0.25),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsDetail extends ConsumerWidget {
  const _SettingsDetail(this.page);
  final _Page page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final retro = context.retro;
    final List<Widget> controls;
    switch (page) {
      case _Page.artwork:
        final miniPlayerSettings = ref.watch(miniPlayerArtSettingsProvider);
        final nowPlayingSettings = ref.watch(nowPlayingArtSettingsProvider);
        controls = [
          // MiniPlayer Cover Art Card
          _buildCoverArtCard(
            context: context,
            title: 'MINIPLAYER COVER ART',
            selectedStyle: miniPlayerSettings.style.name.toUpperCase(),
            isRotating: miniPlayerSettings.isRotating,
            onSelectBox: () {
              ref
                  .read(miniPlayerArtSettingsProvider.notifier)
                  .setStyle(MiniPlayerArtStyle.box);
              RetroToast.show(context, 'MINIPLAYER ART: BOX', icon: 'check');
            },
            onSelectVinyl: () {
              ref
                  .read(miniPlayerArtSettingsProvider.notifier)
                  .setStyle(MiniPlayerArtStyle.vinyl);
              RetroToast.show(context, 'MINIPLAYER ART: VINYL', icon: 'vinyl');
            },
            onSelectCassette: () {
              ref
                  .read(miniPlayerArtSettingsProvider.notifier)
                  .setStyle(MiniPlayerArtStyle.cassette);
              RetroToast.show(
                context,
                'MINIPLAYER ART: CASSETTE',
                icon: 'cassette',
              );
            },
            onToggleRotation: () {
              final next = !miniPlayerSettings.isRotating;
              ref
                  .read(miniPlayerArtSettingsProvider.notifier)
                  .setRotating(next);
              RetroToast.show(
                context,
                next ? 'ROTATION: ENABLED' : 'ROTATION: DISABLED',
                icon: next ? 'check' : 'close',
              );
            },
            vinylIcon: const RetroIcon('vinyl', size: 18),
            cassetteIcon: const RetroIcon('cassette', size: 18),
          ),

          const SizedBox(height: 14),

          // Now Playing Cover Art Card
          _buildCoverArtCard(
            context: context,
            title: 'NOW PLAYING COVER ART',
            selectedStyle: nowPlayingSettings.style.name.toUpperCase(),
            isRotating: nowPlayingSettings.isRotating,
            onSelectBox: () {
              ref
                  .read(nowPlayingArtSettingsProvider.notifier)
                  .setStyle(NowPlayingArtStyle.box);
              RetroToast.show(context, 'NOW PLAYING ART: BOX', icon: 'check');
            },
            onSelectVinyl: () {
              ref
                  .read(nowPlayingArtSettingsProvider.notifier)
                  .setStyle(NowPlayingArtStyle.vinyl);
              RetroToast.show(context, 'NOW PLAYING ART: VINYL', icon: 'vinyl');
            },
            onSelectCassette: () {
              ref
                  .read(nowPlayingArtSettingsProvider.notifier)
                  .setStyle(NowPlayingArtStyle.cassette);
              RetroToast.show(
                context,
                'NOW PLAYING ART: CASSETTE',
                icon: 'cassette',
              );
            },
            onToggleRotation: () {
              final next = !nowPlayingSettings.isRotating;
              ref
                  .read(nowPlayingArtSettingsProvider.notifier)
                  .setRotating(next);
              RetroToast.show(
                context,
                next ? 'ROTATION: ENABLED' : 'ROTATION: DISABLED',
                icon: next ? 'check' : 'close',
              );
            },
            vinylIcon: const RetroIcon('vinyl', size: 18),
            cassetteIcon: const RetroIcon('cassette', size: 18),
          ),
        ];
      case _Page.library:
        final settingsRepo = ref.watch(settingsRepositoryProvider);
        ref.watch(libraryProvider);
        final libraryNotifier = ref.read(libraryProvider.notifier);
        final scanFolders = settingsRepo.getScanFolders();
        controls = [
          RetroCard(
            padding: const EdgeInsets.all(16),
            title: 'FOLDERS',
            titleTrailing: RetroButton(
              isCompact: true,
              label: 'IMPORT MUSIC',
              icon: RetroIcon(
                'plus',
                size: 12,
                color: theme.colorScheme.onPrimary,
              ),
              backgroundColor: theme.colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              onPressed: () => ScanOptionsDialog.show(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Fetch All Audio Toggle Card
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: retro.cardColor,
                    border: Border.all(color: retro.borderColor, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const RetroIcon('disc', size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FETCH ALL AUDIO & MUSIC',
                              style: RetroTypography.pixelBadge(
                                color: theme.colorScheme.onSurface,
                                fontSize: 10.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Scan all standard device folders',
                              style: RetroTypography.retroMono(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.7,
                                ),
                                fontSize: 14.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      RetroSwitch(
                        label: 'Fetch all audio and music',
                        value: settingsRepo.isFetchAllAudio(),
                        activeTrackColor: retro.accentGreen,
                        onChanged: (val) async {
                          if (val) {
                            final confirmed = await _showConfirmFetchAllDialog(
                              context,
                            );
                            if (confirmed == true) {
                              await settingsRepo.setFetchAllAudio(true);
                              await libraryNotifier.loadLibrary();
                              if (context.mounted) {
                                RetroToast.show(
                                  context,
                                  'FETCH ALL AUDIO ENABLED',
                                  icon: 'check',
                                  iconColor: retro.accentGreen,
                                );
                              }
                            }
                          } else {
                            await settingsRepo.setFetchAllAudio(false);
                            await libraryNotifier.loadLibrary();
                            if (context.mounted) {
                              RetroToast.show(
                                context,
                                'FETCH ALL AUDIO DISABLED',
                                icon: 'close',
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (scanFolders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        const RetroIcon('folder', size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No custom folders yet. Use Import Music to add one.',
                            style: RetroTypography.retroMono(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                              fontSize: 14.0,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...scanFolders.map((folder) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: retro.cardColor,
                        border: Border.all(
                          color: retro.borderColor,
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.zero,
                      ),
                      child: Row(
                        children: [
                          const RetroIcon('folder', size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              folder,
                              style: RetroTypography.pixelBadge(
                                color: theme.colorScheme.onSurface,
                                fontSize: 9.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            iconSize: 18,
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(),
                            icon: const RetroIcon('trash', size: 18),
                            onPressed: () async {
                              await settingsRepo.removeScanFolder(folder);
                              await libraryNotifier.loadLibrary();
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: RetroButton(
                        isCompact: true,
                        label: 'RESCAN FOLDERS',
                        icon: RetroIcon(
                          'sort',
                          size: 13,
                          color: theme.colorScheme.onSecondary,
                        ),
                        backgroundColor: theme.colorScheme.secondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onPressed: () async {
                          await libraryNotifier.loadLibrary();
                          if (context.mounted) {
                            final count = ref
                                .read(libraryProvider)
                                .allSongs
                                .length;
                            RetroToast.show(
                              context,
                              'RESCANNED ${scanFolders.length} FOLDERS ($count TRACKS)',
                              icon: 'sort',
                              iconColor: theme.colorScheme.secondary,
                            );
                          }
                        },
                      ),
                    ),
                    if (scanFolders.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      RetroButton(
                        isCompact: true,
                        label: 'CLEAR ALL',
                        icon: const RetroIcon(
                          'trash',
                          size: 13,
                          color: Colors.white,
                        ),
                        backgroundColor: theme.colorScheme.error,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onPressed: () async {
                          await settingsRepo.clearAllScanFolders();
                          await libraryNotifier.loadLibrary();
                          if (context.mounted) {
                            RetroToast.show(
                              context,
                              'ALL SCAN FOLDERS CLEARED',
                              icon: 'trash',
                              iconColor: theme.colorScheme.error,
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ];
      case _Page.lyrics:
        final lyricsSettings = ref.watch(lyricsSettingsProvider);
        final lyricsSettingsNotifier = ref.read(
          lyricsSettingsProvider.notifier,
        );
        controls = [
          RetroCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RetroIcon(
                      'sparkles',
                      size: 18,
                      color: lyricsSettings.onlineLyricsEnabled
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ONLINE LYRICS',
                            style: RetroTypography.pixelBadge(
                              color: theme.colorScheme.onSurface,
                              fontSize: 10.0,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Find synced lyrics for your songs.',
                            style: RetroTypography.retroMono(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                              fontSize: 14.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    RetroButton(
                      isCompact: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      label: lyricsSettings.onlineLyricsEnabled ? 'ON' : 'OFF',
                      backgroundColor: lyricsSettings.onlineLyricsEnabled
                          ? theme.colorScheme.primary
                          : retro.cardColor,
                      textColor: lyricsSettings.onlineLyricsEnabled
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSurface,
                      onPressed: () {
                        final next = !lyricsSettings.onlineLyricsEnabled;
                        lyricsSettingsNotifier.setOnlineLyricsEnabled(next);
                        RetroToast.show(
                          context,
                          next
                              ? 'ONLINE LYRICS: ENABLED'
                              : 'ONLINE LYRICS: DISABLED',
                          icon: next ? 'check' : 'close',
                        );
                      },
                    ),
                  ],
                ),

                if (lyricsSettings.onlineLyricsEnabled) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: lyricsSettings.prioritizeSyllableLyrics
                          ? theme.colorScheme.primary.withValues(alpha: 0.08)
                          : retro.cardColor.withValues(alpha: 0.5),
                      border: Border.all(
                        color: retro.borderColor.withValues(alpha: 0.5),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        RetroIcon(
                          'music',
                          size: 16,
                          color: lyricsSettings.prioritizeSyllableLyrics
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SYLLABLE SYNC',
                                style: RetroTypography.pixelBadge(
                                  color: theme.colorScheme.onSurface,
                                  fontSize: 9.5,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Prefer word-by-word timing when available.',
                                style: RetroTypography.retroMono(
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.65,
                                  ),
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        RetroButton(
                          isCompact: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          label: lyricsSettings.prioritizeSyllableLyrics
                              ? 'YES'
                              : 'NO',
                          backgroundColor:
                              lyricsSettings.prioritizeSyllableLyrics
                              ? theme.colorScheme.secondary
                              : retro.cardColor,
                          textColor: lyricsSettings.prioritizeSyllableLyrics
                              ? theme.colorScheme.onSecondary
                              : theme.colorScheme.onSurface,
                          onPressed: () {
                            final next =
                                !lyricsSettings.prioritizeSyllableLyrics;
                            lyricsSettingsNotifier.setPrioritizeSyllableLyrics(
                              next,
                            );
                            RetroToast.show(
                              context,
                              next
                                  ? 'SYLLABLE LYRICS: PRIORITIZED'
                                  : 'STANDARD LINE LYRICS',
                              icon: 'check',
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),
                  Text(
                    'LYRIC PROVIDERS',
                    style: RetroTypography.pixelBadge(
                      color: theme.colorScheme.primary,
                      fontSize: 9.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Selected providers are tried in order.',
                    style: RetroTypography.retroMono(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        [
                          'LRCLIB',
                          'LyricsPlus',
                          'PaxSenix',
                          'BetterLyrics',
                          'SimpMusic',
                          'KuGou',
                          'Musixmatch',
                        ].map((source) {
                          final isSelected = lyricsSettings.enabledSources
                              .contains(source);
                          return GestureDetector(
                            onTap: () {
                              lyricsSettingsNotifier.toggleSource(
                                source,
                                !isSelected,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? theme.colorScheme.primary.withValues(
                                        alpha: 0.18,
                                      )
                                    : retro.cardColor,
                                border: Border.all(
                                  color: isSelected
                                      ? theme.colorScheme.primary
                                      : retro.borderColor,
                                  width: isSelected ? 1.5 : 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  RetroIcon(
                                    isSelected ? 'check' : 'plus',
                                    size: 11,
                                    color: isSelected
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurface,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    source,
                                    style: RetroTypography.pixelBadge(
                                      color: isSelected
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.onSurface,
                                      fontSize: 8.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          RetroCard(
            padding: const EdgeInsets.all(16),
            title: 'LOCAL LYRICS',
            titleTrailing: RetroBadge(
              text: lyricsSettings.localLrcFolderPath != null
                  ? 'CUSTOM'
                  : 'AUTO',
              backgroundColor: lyricsSettings.localLrcFolderPath != null
                  ? theme.colorScheme.secondary
                  : retro.cardColor,
              textColor: lyricsSettings.localLrcFolderPath != null
                  ? theme.colorScheme.onSecondary
                  : theme.colorScheme.onSurface,
              fontSize: 8.5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Local .lrc files are matched by song title and always take priority over online requests.',
                  style: RetroTypography.retroMono(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    fontSize: 14.0,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: retro.cardColor,
                    border: Border.all(color: retro.borderColor, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const RetroIcon('folder', size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          lyricsSettings.localLrcFolderPath ??
                              'Song folders + app storage',
                          style: RetroTypography.retroMono(
                            color: lyricsSettings.localLrcFolderPath != null
                                ? theme.colorScheme.onSurface
                                : theme.colorScheme.onSurface.withValues(
                                    alpha: 0.5,
                                  ),
                            fontSize: 15.5,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: RetroButton(
                        isCompact: true,
                        label: 'CHOOSE LRC FOLDER',
                        icon: RetroIcon(
                          'folder',
                          size: 13,
                          color: theme.colorScheme.onPrimary,
                        ),
                        backgroundColor: theme.colorScheme.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onPressed: () async {
                          try {
                            await PermissionHelper.requestStoragePermission();
                          } catch (_) {}

                          try {
                            final picked = await FilePickerPlatform.instance
                                .getDirectoryPath();
                            if (picked != null && picked.isNotEmpty) {
                              final normalized =
                                  FileScannerService.normalizeFolderPath(
                                    picked,
                                  );
                              await lyricsSettingsNotifier
                                  .setLocalLrcFolderPath(normalized);
                              if (context.mounted) {
                                RetroToast.show(
                                  context,
                                  'LRC DIRECTORY SET: ${normalized.split('/').last}',
                                  icon: 'folder',
                                  iconColor: theme.colorScheme.secondary,
                                );
                              }
                            }
                          } catch (e) {
                            if (context.mounted) {
                              RetroToast.show(
                                context,
                                'PICKER ERROR: $e',
                                icon: 'close',
                              );
                            }
                          }
                        },
                      ),
                    ),
                    if (lyricsSettings.localLrcFolderPath != null) ...[
                      const SizedBox(width: 10),
                      RetroButton(
                        isCompact: true,
                        label: 'RESET',
                        icon: const RetroIcon(
                          'trash',
                          size: 13,
                          color: Colors.white,
                        ),
                        backgroundColor: theme.colorScheme.error,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onPressed: () async {
                          await lyricsSettingsNotifier.setLocalLrcFolderPath(
                            null,
                          );
                          if (context.mounted) {
                            RetroToast.show(
                              context,
                              'RESET TO AUDIO FOLDER SCANNING',
                              icon: 'trash',
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ];
      case _Page.tagging:
        final aiSettings = ref.watch(aiSettingsProvider);
        final aiSettingsNotifier = ref.read(aiSettingsProvider.notifier);
        final taggerState = ref.watch(libraryTaggerProvider);
        final taggerNotifier = ref.read(libraryTaggerProvider.notifier);
        ref.watch(libraryProvider);
        controls = [
          _buildOnDeviceAiSection(
            context,
            ref,
            theme,
            retro,
            aiSettings,
            aiSettingsNotifier,
            taggerState,
            taggerNotifier,
          ),
        ];
      case _Page.audio:
        final spatialAudioState = ref.watch(spatialAudioProvider);
        final spatialAudioNotifier = ref.read(spatialAudioProvider.notifier);
        controls = [
          RetroCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: spatialAudioState.isEnabled
                            ? (retro.isDark
                                  ? retro.cardColor
                                  : theme.colorScheme.primary)
                            : retro.cardColor,
                        border: Border.all(
                          color: spatialAudioState.isEnabled
                              ? (retro.isDark
                                    ? retro.accentGreen
                                    : theme.colorScheme.primary)
                              : retro.borderColor,
                          width: 2.0,
                        ),
                      ),
                      child: Center(
                        child: RetroIcon(
                          'dolby_atmos',
                          size: 22,
                          color: spatialAudioState.isEnabled
                              ? (retro.isDark
                                    ? retro.accentGreen
                                    : theme.colorScheme.onPrimary)
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '3D VIRTUALIZER',
                            style: RetroTypography.pixelBadge(
                              color: theme.colorScheme.onSurface,
                              fontSize: 10,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            spatialAudioState.isEnabled
                                ? '${spatialAudioState.currentPreset} • ${(spatialAudioState.strength / 10).round()}%'
                                : 'Hardware 3D virtualization disabled',
                            style: RetroTypography.retroMono(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.7,
                              ),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    RetroSwitch(
                      label: '3D virtualizer',
                      value: spatialAudioState.isEnabled,
                      activeTrackColor: retro.accentGreen,
                      onChanged: (val) async {
                        await spatialAudioNotifier.toggleEnabled(val);
                        if (context.mounted) {
                          RetroToast.show(
                            context,
                            val
                                ? 'SPATIAL AUDIO ENABLED'
                                : 'SPATIAL AUDIO DISABLED',
                            icon: val ? 'check' : 'close',
                            iconColor: val
                                ? retro.accentGreen
                                : retro.accentYellow,
                          );
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RetroButton(
                      isCompact: true,
                      label: 'OPEN SPATIAL STUDIO',
                      backgroundColor: theme.colorScheme.primary,
                      textColor: theme.colorScheme.onPrimary,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SpatialAudioScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    RetroButton(
                      isCompact: true,
                      label: 'SYSTEM DOLBY DSP',
                      backgroundColor: retro.cardColor,
                      textColor: theme.colorScheme.onSurface,
                      onPressed: () async {
                        final ok = await spatialAudioNotifier
                            .openSystemSettings();
                        if (!ok && context.mounted) {
                          RetroToast.show(
                            context,
                            'SYSTEM AUDIO PANEL NOT FOUND',
                            icon: 'alert',
                            iconColor: retro.accentYellow,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          RetroCard(
            padding: const EdgeInsets.all(16),
            title: 'AUDIO ENGINE SPECS',
            titleTrailing: RetroBadge(
              text: 'HI-RES + ATMOS',
              backgroundColor: retro.accentGreen,
              textColor: Colors.black,
              fontSize: 8.5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSpecRow(
                  context,
                  'DECODER BACKEND',
                  'just_audio + Native FLAC/ALAC decoder',
                ),
                _buildSpecRow(
                  context,
                  'MAX RESOLUTION',
                  '24-Bit / 192 kHz lossless playback',
                ),
                _buildSpecRow(
                  context,
                  'DOLBY ATMOS & 3D',
                  spatialAudioState.isEnabled
                      ? 'Active (${spatialAudioState.currentPreset})'
                      : 'Supported (Disabled)',
                ),
                _buildSpecRow(
                  context,
                  'VIRTUALIZER ENGINE',
                  'Android Spatializer & Hardware 3D DSP',
                ),
                _buildSpecRow(
                  context,
                  'SUPPORTED CODECS',
                  'FLAC, ALAC, WAV (PCM), MP3, AAC, AC3, EAC3',
                ),
                _buildSpecRow(
                  context,
                  'GAPLESS PLAYBACK',
                  'Active (ConcatenatingAudioSource)',
                ),
                _buildSpecRow(
                  context,
                  'BACKGROUND SERVICE',
                  'audio_service enabled',
                ),
              ],
            ),
          ),
        ];
      case _Page.transfer:
        return const BackupScreen();
      case _Page.about:
        final updateState = ref.watch(appUpdateProvider);
        final updateNotifier = ref.read(appUpdateProvider.notifier);
        Widget action(
          String label,
          String icon,
          VoidCallback? onPressed, {
          bool highlight = false,
        }) {
          final ink = highlight ? Colors.black : theme.colorScheme.onSurface;
          return Expanded(
            child: RetroButton(
              isCompact: true,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
              backgroundColor: highlight ? retro.accentYellow : retro.cardColor,
              borderColor: retro.borderColor,
              onPressed: onPressed,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RetroIcon(icon, size: 15, color: ink),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: RetroTypography.pixelBadge(
                        color: ink,
                        fontSize: 8,
                      ).copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        controls = [
          RetroCard(
            padding: const EdgeInsets.all(16),
            title: updateState.hasUpdate ? 'NEW VERSION' : null,
            titleTrailing: updateState.hasUpdate
                ? RetroBadge(
                    text: 'UPDATE v${updateState.latestRelease!.version}',
                    backgroundColor: retro.accentYellow,
                    textColor: Colors.black,
                    fontSize: 7.5,
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      AppConstants.appName,
                      style: RetroTypography.pixelHeader(
                        color: theme.colorScheme.primary,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 10),
                    RetroBadge(
                      text: 'v${updateState.currentVersion}',
                      backgroundColor: retro.cardColor,
                      fontSize: 8.5,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppConstants.appTagline,
                  style: RetroTypography.retroMono(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: retro.cardColor.withValues(alpha: 0.5),
                    border: Border.all(
                      color: retro.borderColor.withValues(alpha: 0.4),
                      width: 1.0,
                    ),
                    borderRadius: BorderRadius.zero,
                  ),
                  child: Text(
                    'Pixelarticons (MIT) • Press Start 2P & VT323 (SIL OFL)\nPure 8-bit synthetic chiptune waveforms',
                    style: RetroTypography.retroMono(
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: 0.65,
                      ),
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      action(
                        updateState.isChecking
                            ? 'CHECKING...'
                            : updateState.hasUpdate
                            ? 'INSTALL v${updateState.latestRelease!.version}'
                            : 'CHECK FOR UPDATES',
                        updateState.isChecking ? 'refresh' : 'arrow_down',
                        updateState.isChecking
                            ? null
                            : () async {
                                if (updateState.hasUpdate) {
                                  AppUpdateDialog.show(context);
                                  return;
                                }
                                final hasUpdate = await updateNotifier
                                    .checkForUpdate();
                                if (!context.mounted) return;
                                if (hasUpdate) {
                                  AppUpdateDialog.show(context);
                                } else {
                                  final latestState = ref.read(
                                    appUpdateProvider,
                                  );
                                  if (latestState.status ==
                                          AppUpdateStatus.error &&
                                      latestState.errorMessage != null) {
                                    RetroToast.show(
                                      context,
                                      latestState.errorMessage!,
                                    );
                                  } else {
                                    RetroToast.show(
                                      context,
                                      'UP TO DATE (v${latestState.currentVersion})',
                                      icon: 'check',
                                      iconColor: retro.accentGreen,
                                    );
                                  }
                                }
                              },
                        highlight: updateState.hasUpdate,
                      ),
                      const SizedBox(width: 8),
                      action('VIEW FEATURE TOUR', 'info', () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const OnboardingScreen(isReplay: true),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ];
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          page.label,
          style: RetroTypography.pixelHeader(
            color: theme.colorScheme.onSurface,
            fontSize: 13,
          ),
        ),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: controls),
    );
  }

  Widget _buildCoverArtCard({
    required BuildContext context,
    required String title,
    required String selectedStyle,
    required bool isRotating,
    required VoidCallback onSelectBox,
    required VoidCallback onSelectVinyl,
    required VoidCallback onSelectCassette,
    required VoidCallback onToggleRotation,
    required Widget vinylIcon,
    required Widget cassetteIcon,
  }) {
    final theme = Theme.of(context);
    final retro = context.retro;

    final isCassette = selectedStyle == 'CASSETTE';
    final hasRotation = selectedStyle == 'VINYL' || isCassette;

    Widget choice(String name, Widget icon, VoidCallback select) {
      final selected = name == selectedStyle;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected
                ? theme.colorScheme.primary.withValues(alpha: .14)
                : retro.cardColor,
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: selected ? theme.colorScheme.primary : retro.borderColor,
                width: selected ? 2 : 1.5,
              ),
            ),
            child: InkWell(
              onTap: select,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 3,
                ),
                child: Column(
                  children: [
                    icon,
                    const SizedBox(height: 9),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        style: RetroTypography.pixelBadge(
                          color: theme.colorScheme.onSurface,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return RetroCard(
      padding: const EdgeInsets.all(12),
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              choice('BOX', const RetroIcon('music', size: 18), onSelectBox),
              const SizedBox(width: 8),
              choice('VINYL', vinylIcon, onSelectVinyl),
              const SizedBox(width: 8),
              choice('CASSETTE', cassetteIcon, onSelectCassette),
            ],
          ),
          if (hasRotation) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isRotating
                    ? theme.colorScheme.primary.withValues(alpha: 0.08)
                    : retro.cardColor.withValues(alpha: 0.5),
                border: Border.all(
                  color: retro.borderColor.withValues(alpha: 0.5),
                  width: 1.0,
                ),
                borderRadius: BorderRadius.zero,
              ),
              child: Row(
                children: [
                  RetroIcon(
                    'refresh',
                    size: 16,
                    color: isRotating
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isCassette
                          ? 'ANIMATE SPOOLS ON PLAYBACK'
                          : 'ROTATE VINYL ON PLAYBACK',
                      style: RetroTypography.pixelBadge(
                        color: theme.colorScheme.onSurface,
                        fontSize: 9.0,
                      ),
                    ),
                  ),
                  RetroButton(
                    isCompact: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    label: isRotating ? 'ENABLED' : 'DISABLED',
                    backgroundColor: isRotating
                        ? theme.colorScheme.primary
                        : retro.cardColor,
                    textColor: isRotating
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurface,
                    onPressed: onToggleRotation,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSpecRow(BuildContext context, String label, String value) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: RetroTypography.pixelBadge(
              color: colors.primary,
              fontSize: 9,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: RetroTypography.retroMono(
              color: colors.onSurface,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Future<bool?> _showConfirmFetchAllDialog(BuildContext context) {
    final theme = Theme.of(context);
    final retro = context.retro;

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: retro.cardColor,
        shape: Border.all(color: theme.colorScheme.primary, width: 2.5),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.2),
                border: Border.all(
                  color: theme.colorScheme.primary,
                  width: 1.5,
                ),
              ),
              child: RetroIcon(
                'info',
                size: 20,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'CONFIRM FULL SCAN',
                style: RetroTypography.pixelHeader(
                  color: theme.colorScheme.onSurface,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: retro.borderColor, width: 1.5),
              ),
              child: Text(
                'FETCH ALL AUDIO will scan all standard device folders (Music, Downloads, Audio, Podcasts).\n\nNotice: This may include non-music audio like voice recordings or notification sounds.\n\nDo you want to enable Fetch All Audio?',
                style: RetroTypography.retroMono(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.95),
                  fontSize: 16.5,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
        actions: [
          RetroButton(
            isCompact: true,
            label: 'CANCEL',
            backgroundColor: retro.cardColor,
            textColor: theme.colorScheme.onSurface,
            borderColor: retro.borderColor,
            onPressed: () => Navigator.of(dialogCtx).pop(false),
          ),
          RetroButton(
            isCompact: true,
            label: 'YES, FETCH ALL',
            icon: const RetroIcon('check', size: 14, color: Colors.black),
            backgroundColor: retro.accentGreen,
            textColor: Colors.black,
            borderColor: retro.borderColor,
            onPressed: () => Navigator.of(dialogCtx).pop(true),
          ),
        ],
      ),
    );
  }

  Widget _buildOnDeviceAiSection(
    BuildContext context,
    WidgetRef ref,
    ThemeData theme,
    RetroThemeTokens retro,
    AiSettingsState aiSettings,
    AiSettingsNotifier aiNotifier,
    LibraryTaggerState taggerState,
    LibraryTaggerNotifier taggerNotifier,
  ) {
    final libraryState = ref.read(libraryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Master Toggle Card
        RetroCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RetroIcon(
                    'sparkles',
                    size: 20,
                    color: aiSettings.isAiEnabled
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SMART TAGGING',
                          style: RetroTypography.pixelBadge(
                            color: theme.colorScheme.onSurface,
                            fontSize: 10.0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Identify mood, genre and energy on this device. Your music stays offline.',
                          style: RetroTypography.retroMono(
                            fontSize: 16,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RetroSwitch(
                    label: 'Smart tagging',
                    value: aiSettings.isAiEnabled,
                    activeThumbColor: theme.colorScheme.primary,
                    activeTrackColor: theme.colorScheme.primary.withValues(
                      alpha: 0.3,
                    ),
                    inactiveThumbColor: theme.colorScheme.onSurface.withValues(
                      alpha: 0.4,
                    ),
                    inactiveTrackColor: theme.colorScheme.onSurface.withValues(
                      alpha: 0.1,
                    ),
                    onChanged: (_) => aiNotifier.toggleAiEnabled(),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (aiSettings.isAiEnabled) ...[
          const SizedBox(height: 12),

          RetroCard(
            padding: const EdgeInsets.all(16),
            title: 'OFFLINE MOOD & GENRE TAGGER',
            titleTrailing: RetroBadge(
              text: taggerState.isScanning
                  ? 'SCANNING'
                  : taggerState.taggedSongs.isNotEmpty
                  ? '${taggerState.taggedSongs.length} TAGGED'
                  : 'READY',
              backgroundColor: taggerState.isScanning
                  ? theme.colorScheme.primary
                  : taggerState.taggedSongs.isNotEmpty
                  ? retro.accentGreen
                  : retro.cardColor,
              textColor: taggerState.isScanning
                  ? theme.colorScheme.onPrimary
                  : taggerState.taggedSongs.isNotEmpty
                  ? Colors.black
                  : theme.colorScheme.onSurface,
              fontSize: 8.5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analyses a 5-second audio window from each untagged track and assigns Mood, Genre, and Energy level tags. Runs offline in the background using pure on-device signal processing.',
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    height: 1.35,
                  ),
                ),
                if (taggerState.isScanning) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.zero,
                    child: LinearProgressIndicator(
                      value: taggerState.progress > 0
                          ? taggerState.progress
                          : null,
                      minHeight: 6,
                      backgroundColor: theme.colorScheme.onSurface.withValues(
                        alpha: 0.1,
                      ),
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ANALYSING ${taggerState.scannedCount} / ${taggerState.totalCount}'
                          '${taggerState.currentSongTitle != null ? " · ${taggerState.currentSongTitle!.toUpperCase()}" : ""}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: taggerNotifier.cancelScan,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 4,
                          ),
                          child: Text(
                            'CANCEL',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          width: double.infinity,
                          child: RetroButton(
                            label: 'SCAN LIBRARY',
                            icon: const RetroIcon('sparkles', size: 15),
                            onPressed: () =>
                                taggerNotifier.startScan(libraryState.allSongs),
                          ),
                        ),
                      ),
                      if (taggerState.taggedSongs.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        RetroButton(
                          isCompact: true,
                          label: 'CLEAR',
                          backgroundColor: Colors.red.withValues(alpha: 0.1),
                          borderColor: Colors.red.withValues(alpha: 0.5),
                          textColor: Colors.red,
                          icon: const RetroIcon(
                            'trash',
                            size: 14,
                            color: Colors.red,
                          ),
                          onPressed: () =>
                              _confirmClearAllTags(context, taggerNotifier),
                        ),
                      ],
                    ],
                  ),
                ],
                if (taggerState.taggedSongs.isNotEmpty &&
                    !taggerState.isScanning) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...taggerState.availableMoods
                          .take(4)
                          .map(
                            (m) => _buildTagChip(
                              m,
                              theme.colorScheme.primary,
                              theme,
                            ),
                          ),
                      ...taggerState.availableGenres
                          .take(4)
                          .map(
                            (g) => _buildTagChip(g, retro.accentGreen, theme),
                          ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          if (aiSettings.totalStorageBytes > 0) ...[
            const SizedBox(height: 12),

            // Storage Reclaim Card (if user previously had downloaded weights)
            RetroCard(
              padding: const EdgeInsets.all(16),
              title: 'RECLAIM STORAGE',
              titleTrailing: RetroBadge(
                text: aiSettings.formattedTotalStorage,
                backgroundColor: Colors.red.withValues(alpha: 0.15),
                textColor: Colors.red,
                fontSize: 8.5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Disk space occupied by leftover model files from legacy features. Tap to delete and reclaim space.',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      RetroButton(
                        isCompact: true,
                        backgroundColor: Colors.red.withValues(alpha: 0.15),
                        borderColor: Colors.red.withValues(alpha: 0.6),
                        textColor: Colors.red,
                        label: 'DELETE ALL',
                        icon: const RetroIcon(
                          'trash',
                          size: 14,
                          color: Colors.red,
                        ),
                        onPressed: () =>
                            _confirmDeleteAllModels(context, aiNotifier),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildTagChip(String label, Color color, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 9,
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Future<void> _confirmClearAllTags(
    BuildContext context,
    LibraryTaggerNotifier notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('CLEAR ALL AI TAGS?'),
        content: const Text(
          'This will remove all mood, genre and energy tags generated for your library. The library can be re-scanned at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('CLEAR', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) await notifier.clearAllTags();
  }

  Future<void> _confirmDeleteAllModels(
    BuildContext context,
    AiSettingsNotifier aiNotifier,
  ) async {
    final theme = Theme.of(context);
    final retro = context.retro;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: retro.cardColor,
        shape: Border.all(color: Colors.red.withValues(alpha: 0.8), width: 2.0),
        title: Text(
          'DELETE ALL AI MODELS?',
          style: RetroTypography.pixelHeader(
            color: theme.colorScheme.onSurface,
            fontSize: 12,
          ),
        ),
        content: const Text(
          'This will permanently delete all downloaded Hugging Face model weights from device storage and free up space.',
          style: TextStyle(fontSize: 12),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'DELETE ALL',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await aiNotifier.deleteAllModels();
      if (context.mounted) {
        RetroToast.show(context, 'All AI models deleted');
      }
    }
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.dropdownKey,
  });

  final String label;
  final String value;
  final List<DropdownMenuItem<String>> options;
  final ValueChanged<String> onChanged;
  final Key dropdownKey;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: RetroTypography.pixelBadge(
              color: colors.onSurface.withValues(alpha: .75),
              fontSize: 8.5,
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              key: dropdownKey,
              value: value,
              isExpanded: true,
              dropdownColor: context.retro.cardColor,
              icon: RetroIcon('chevron_down', size: 16, color: colors.primary),
              itemHeight: null,
              items: options,
              onChanged: (id) {
                if (id != null && id != value) onChanged(id);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PalettePicker extends ConsumerWidget {
  const _PalettePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(themeProvider);
    final state = ref.watch(paletteProvider);
    final palettes = dark
        ? RetroColors.darkPalettes
        : RetroColors.lightPalettes;
    final id = dark ? state.darkPaletteId : state.lightPaletteId;
    final active = palettes.firstWhere(
      (p) => p.id == id,
      orElse: () => palettes.first,
    );
    return _Picker(
      dropdownKey: const ValueKey('palette_dropdown'),
      label: dark ? 'DARK PALETTES' : 'LIGHT PALETTES',
      value: active.id,
      options: [
        for (final palette in palettes)
          DropdownMenuItem(
            value: palette.id,
            child: Row(
              children: [
                for (final color in palette.swatchColors)
                  Container(
                    width: 15,
                    height: 18,
                    margin: const EdgeInsets.only(right: 2),
                    decoration: BoxDecoration(
                      color: color,
                      border: Border.all(
                        color: context.retro.borderColor.withValues(alpha: .45),
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    palette.name,
                    style: RetroTypography.pixelBadge(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 9.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: (id) {
        final notifier = ref.read(paletteProvider.notifier);
        if (dark) {
          notifier.setDarkPalette(id);
        } else {
          notifier.setLightPalette(id);
        }
        final selected = palettes.firstWhere((p) => p.id == id);
        RetroToast.show(
          context,
          'APPLIED PALETTE: ${selected.name}',
          icon: 'sparkles',
        );
      },
    );
  }
}

class _FontPicker extends ConsumerWidget {
  const _FontPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(fontProvider);
    const fonts = RetroTypography.availableFonts;
    return _Picker(
      dropdownKey: const ValueKey('font_dropdown'),
      label: 'APP FONT',
      value: active,
      options: [
        for (final font in fonts)
          DropdownMenuItem(
            value: font.fontFamily,
            child: Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(
                    'Aa',
                    style: TextStyle(
                      fontFamily: font.fontFamily,
                      fontSize: RetroTypography.isModernSans(font.fontFamily)
                          ? 24
                          : 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    font.displayName,
                    style: TextStyle(
                      fontFamily: font.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: RetroTypography.isModernSans(font.fontFamily)
                          ? 16
                          : 10,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: (family) {
        ref.read(fontProvider.notifier).setFont(family);
        final font = fonts.firstWhere((f) => f.fontFamily == family);
        RetroToast.show(
          context,
          'APP FONT: ${font.displayName.toUpperCase()}',
          icon: 'check',
          iconColor: context.retro.accentGreen,
        );
      },
    );
  }
}
