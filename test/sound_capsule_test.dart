import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/data/repositories/sound_capsule_repository.dart';
import 'package:my_music/data/services/listening_history_service.dart';
import 'package:my_music/data/services/listening_tracker.dart';
import 'package:my_music/domain/models/audio_quality.dart';
import 'package:my_music/domain/models/listening_event.dart';
import 'package:my_music/domain/models/song.dart';
import 'package:my_music/domain/models/sound_capsule_stats.dart';
import 'temporary_storage.dart';

const song = Song(
  id: 'a',
  title: 'A',
  artist: 'Band',
  album: 'Album',
  duration: Duration(hours: 1),
  uri: 'a',
  quality: AudioQuality(format: 'FLAC'),
);
ListeningEvent play(
  DateTime date,
  int seconds, {
  String id = 'a',
  String artist = 'Band',
}) => ListeningEvent(
  songId: id,
  songTitle: id,
  artist: artist,
  album: 'Album',
  timestamp: date,
  songDuration: song.duration,
  listenedDuration: Duration(seconds: seconds),
);

void main() {
  useTemporaryStorage();
  final start = DateTime(2026, 1, 31, 23, 59, 40);
  test(
    'paused restore, seeks and repeated notifications add no extra time',
    () async {
      var seconds = 0;
      final saves = <ListeningEvent>[];
      final tracker = ListeningTracker(
        saves.add,
        elapsed: () => Duration(seconds: seconds),
        now: () => start.add(Duration(seconds: seconds)),
      );
      tracker.update(song, false, null);
      seconds = 5;
      tracker.update(song, true, null);
      seconds = 15;
      tracker.update(song, true, null);
      seconds = 20;
      tracker.pause();
      expect(saves, isEmpty);
      seconds = 100;
      tracker.update(song, true, null);
      seconds = 115;
      tracker.checkpoint();
      seconds = 120;
      tracker.finish();
      expect(saves.map((e) => e.listenedDuration.inSeconds), [30, 35]);
      final history = ListeningHistoryService();
      for (final e in saves) {
        await history.recordPlay(e);
      }
      expect(history.eventCount, 1);
      final (months, week) = await compute(buildCapsules, (
        history.getAllEvents(),
        start,
        CapsulePeriod.weekly,
      ));
      expect(months.map((m) => m.totalListeningTime.inSeconds), [20, 15]);
      expect(week.totalTracksPlayed, 1);
      expect(week.daysActive, 2);
      expect(week.longestStreak?.days, 2);
      expect(week.hourlyMilliseconds[23], 15000);
      expect(week.hourlyMilliseconds[0], 20000);
      tracker.update(song, true, null);
      seconds = 150;
      tracker.finish();
      expect(saves.last.listenedDuration.inSeconds, 30);
      expect(saves.last.timestamp, isNot(saves.first.timestamp));
    },
  );

  test(
    'legacy records split at midnight with no double counting or 30 minute cap',
    () {
      final raw = play(start, 2400).toMap()
        ..remove('intervals')
        ..remove('quality');
      final (months, jan) = buildCapsules((
        [ListeningEvent.fromMap(raw)],
        start,
        CapsulePeriod.monthly,
      ));
      expect(jan.totalListeningTime.inSeconds, 20);
      expect(months.first.totalListeningTime.inSeconds, 2380);
      expect(months.first.topArtists.single.topFiveMonths, 2);
      expect(jan.topArtists.single.topFiveMonths, 1);
      expect(jan.dailyStats.length, 31);
    },
  );
  test(
    'songs rank by qualifying plays and artists by time, ties resolve by id',
    () {
      final d = DateTime(2026, 1, 1);
      final events = [
        play(d, 29, id: 'skip'),
        play(d, 30, id: 'b'),
        play(d, 30, id: 'a'),
        play(d, 121, id: 'c', artist: 'Another'),
        play(d, 30, id: 'd'),
        play(d, 30, id: 'd'),
      ];
      final stats = buildCapsules((
        events.reversed.toList(),
        d,
        CapsulePeriod.monthly,
      )).$2;
      expect(stats.topSongs.map((e) => e.id), ['d', 'c', 'a', 'b']);
      expect(stats.topArtists.first.name, 'Another');
      expect(stats.totalTracksPlayed, 5);
      expect(stats.throwbacks, isEmpty);
    },
  );
  test('rediscovery needs a previous listen and a long absence', () {
    final march = DateTime(2026, 3, 15);
    final stats = buildCapsules((
      [play(march, 50), play(DateTime(2026), 30), play(march, 35, id: 'new')],
      march,
      CapsulePeriod.monthly,
    )).$2;
    expect(stats.throwbacks.single.id, 'a');
    expect(stats.longestStreak, isNull);
  });
}
