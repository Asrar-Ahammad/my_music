import 'package:flutter/material.dart';
import '../../../core/theme/retro_colors.dart';
import '../../../core/theme/retro_typography.dart';
import '../../../data/services/share_capture_service.dart';
import '../../../domain/models/sound_capsule_stats.dart';
import '../../widgets/retro_album_art.dart';
import 'capsule_widgets.dart';

class SoundCapsuleShareCard extends StatelessWidget {
  const SoundCapsuleShareCard({
    super.key,
    required this.stats,
    required this.palette,
    this.aspectRatio = ShareAspectRatio.story,
  });
  final SoundCapsuleStats stats;
  final RetroPaletteData palette;
  final ShareAspectRatio aspectRatio;
  Widget title(String text, double size) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: RetroTypography.pixelHeader(
      fontSize: size,
      height: 1.35,
      color: palette.textPrimary,
    ),
  );
  Widget caption(String text) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: RetroTypography.retroMono(fontSize: 19, color: palette.textPrimary),
  );
  Widget list(String heading, List<RankedItem> items, int count) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Container(width: 7, height: 16, color: palette.primary),
          const SizedBox(width: 9),
          title(heading, 12),
        ],
      ),
      const SizedBox(height: 9),
      for (final item in items.take(count))
        SizedBox(
          height: 34,
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: caption(item.rank.toString().padLeft(2, '0')),
              ),
              Expanded(child: title(item.name, 11)),
            ],
          ),
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final story = aspectRatio == ShareAspectRatio.story;
    final wide = aspectRatio == ShareAspectRatio.wide;
    final track = stats.topSongs.firstOrNull;
    final streak = stats.longestStreak;
    final hero = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              caption('TIME LISTENED'),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: title(stats.formattedTotalTime, story ? 29 : 32),
              ),
              const SizedBox(height: 8),
              caption(
                '${stats.daysActive} active ${stats.daysActive == 1 ? "day" : "days"} · ${plays(stats.totalTracksPlayed)}',
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: story ? 116 : 142,
          child: Tape(palette.primary, palette.yellow),
        ),
      ],
    );
    final highlight = Container(
      color: palette.card,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (track != null) ...[
            RetroAlbumArt(
              artPath: track.artPath,
              title: track.name,
              artist: track.subtitle,
              width: 58,
              height: 58,
              borderColor: palette.border,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                caption('MOST PLAYED'),
                title(track?.name ?? '—', 12),
                caption(track?.subtitle ?? ''),
              ],
            ),
          ),
        ],
      ),
    );
    final ranks = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: list('TOP ARTISTS', stats.topArtists, 5)),
        const SizedBox(width: 20),
        Expanded(child: list('TOP SONGS', stats.topSongs, 5)),
      ],
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: aspectRatio.canonicalWidth,
        height: aspectRatio.canonicalHeight,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: palette.bg,
          border: Border.all(color: palette.border, width: 4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: title(
                      stats.periodLabel.toUpperCase(),
                      story ? 16 : 19,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                title('MyMusic', 12),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 7,
              child: Row(
                children: [
                  for (final c in [
                    palette.primary,
                    palette.yellow,
                    palette.green,
                  ])
                    Expanded(
                      child: ColoredBox(
                        color: c,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [hero, highlight],
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(flex: 6, child: ranks),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        hero,
                        highlight,
                        if (story) ...[
                          list('TOP ARTISTS', stats.topArtists, 5),
                          list('TOP SONGS', stats.topSongs, 5),
                        ] else
                          ranks,
                        if (story)
                          caption(
                            streak == null
                                ? 'Peak listening hour · ${hourLabel(stats.peakHour)}'
                                : '${streak.days}-day streak · ${streak.artistName}',
                          ),
                      ],
                    ),
            ),
            Divider(color: palette.border, thickness: 2),
            Row(
              children: [
                title('SOUND CAPSULE', 10),
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: caption(
                        '${stats.uniqueArtists} ${stats.uniqueArtists == 1 ? 'artist' : 'artists'} · ${stats.uniqueTracksPlayed} ${stats.uniqueTracksPlayed == 1 ? 'song' : 'songs'}',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
