import 'package:flutter/material.dart';
import '../../../core/theme/retro_theme.dart';
import '../../../domain/models/sound_capsule_stats.dart';
import '../../widgets/retro_circle_avatar.dart';
import 'capsule_widgets.dart';

class TopArtistsScreen extends StatelessWidget {
  const TopArtistsScreen({super.key, required this.stats});
  final SoundCapsuleStats stats;
  @override
  Widget build(BuildContext context) {
    final artists = stats.topArtists;
    return RankingPage(
      title: 'TOP ARTISTS',
      period: stats.periodLabel,
      count: stats.uniqueArtists,
      unit: 'artist',
      children: [
        Text('Ranked by listening time', style: mono(context)),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              for (final a in artists) ...[
                if (a.rank > 1)
                  Divider(height: 1, color: context.retro.borderSubtle),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 12,
                  ),
                  child: Row(
                    children: [
                      Text(
                        a.rank.toString().padLeft(2, '0'),
                        style: pixel(context, 10),
                      ),
                      const SizedBox(width: 12),
                      RetroCircleAvatar(
                        artPath: a.artPath,
                        fallbackText: a.name,
                        size: a.rank == 1 ? 60 : 46,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: pixel(context, 10),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${shortTime(a.listenTime)} · ${plays(a.playCount)}',
                              style: mono(context),
                            ),
                            if (a.topFiveMonths > 0)
                              Text(
                                '${a.topFiveMonths} ${a.topFiveMonths == 1 ? "month" : "months"} in top 5',
                                style: mono(context),
                              ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value:
                                  a.listenTime.inMilliseconds /
                                  artists.first.listenTime.inMilliseconds,
                              backgroundColor: context.retro.borderSubtle,
                              minHeight: 5,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
