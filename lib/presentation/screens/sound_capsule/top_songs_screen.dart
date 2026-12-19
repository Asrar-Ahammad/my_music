import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/retro_theme.dart';
import 'capsule_widgets.dart';
import '../../../data/services/artist_photo_service.dart';
import '../../../domain/models/audio_quality.dart';
import '../../../domain/models/song.dart';
import '../../../domain/models/sound_capsule_stats.dart';
import '../../providers/library_provider.dart';

import '../../widgets/retro_song_tile.dart';

/// Screen displayed when tapping the "Top song" card in Sound Capsule.
/// Shows ranked top songs with the app's default song card (RetroSongTile),
/// play counts, and listening hours.
class TopSongsScreen extends ConsumerWidget {
  final SoundCapsuleStats stats;

  const TopSongsScreen({super.key, required this.stats});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final retro = context.retro;
    final songs = stats.topSongs;
    final librarySongs = ref.watch(libraryProvider).allSongs;
    final songMap = {for (final s in librarySongs) s.id: s};

    // Queue of Song objects for playback
    final List<Song> queue = songs.map((rankedItem) {
      return songMap[rankedItem.id] ??
          Song(
            id: rankedItem.id,
            title: rankedItem.name,
            artist: rankedItem.subtitle ?? 'Unknown',
            album: 'Unknown',
            duration: rankedItem.listenTime,
            uri: '',
            artPath: rankedItem.artPath,
            quality: const AudioQuality(format: 'MP3'),
          );
    }).toList();

    final playable = queue
        .where((song) => songMap.containsKey(song.id))
        .toList();
    return RankingPage(
      title: 'TOP SONGS',
      period: stats.periodLabel,
      count: stats.uniqueTracksPlayed,
      unit: 'song',
      children: [
        Text('Ranked by plays', style: mono(context)),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              for (int i = 0; i < songs.length; i++) ...[
                if (i > 0) Divider(height: 1, color: retro.borderSubtle),
                RetroSongTile(
                  key: ValueKey(queue[i].id),
                  song: queue[i],
                  index: i,
                  queue: playable,
                  showMenu: false,
                  onTap: songMap.containsKey(queue[i].id)
                      ? null
                      : () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Song no longer in your library'),
                          ),
                        ),
                  subtitle:
                      '${plays(songs[i].playCount)} · ${ArtistPhotoService.extractPrimaryArtist(queue[i].artist)}',
                ),
              ],
            ],
          ),
        ),
        const SectionTitle('LISTENING HOURS'),
        Panel(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Peak hour · ${hourLabel(stats.peakHour)}',
                  style: pixel(context, 10),
                ),
                const SizedBox(height: 18),
                ListeningBars(
                  stats.hourlyMilliseconds,
                  color: Theme.of(context).colorScheme.primary,
                  label: 'Listening time by hour',
                  start: 'Midnight',
                  end: '11 PM',
                ),
                const Divider(),
                if (songs.isNotEmpty) ...[
                  Text(
                    'Most plays · ${plays(songs.first.playCount)}',
                    style: mono(context),
                  ),
                  Text(songs.first.name, style: pixel(context, 10)),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (context) {
                      final longest = songs.reduce(
                        (a, b) => a.listenTime >= b.listenTime ? a : b,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Most time in top 10 · ${shortTime(longest.listenTime)}',
                            style: mono(context),
                          ),
                          Text(longest.name, style: pixel(context, 10)),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
