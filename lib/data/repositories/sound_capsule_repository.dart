import '../../domain/models/listening_event.dart';
import '../../domain/models/sound_capsule_stats.dart';
import '../services/artist_photo_service.dart';

typedef CapsuleQuery = (List<ListeningEvent>, DateTime, CapsulePeriod);
typedef CapsuleResult = (List<SoundCapsuleStats>, SoundCapsuleStats);

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _month(DateTime d) => DateTime(d.year, d.month);

/// Pure snapshot calculation. No Hive handles cross the isolate boundary.
CapsuleResult buildCapsules(CapsuleQuery query) {
  final (events, date, period) = query;
  final months = <DateTime, _Bucket>{};
  final monday = DateTime(date.year, date.month, date.day - date.weekday + 1);
  final week = period == CapsulePeriod.weekly ? _Bucket(monday, period) : null;
  final previous = <String, DateTime>{};
  final ordered =
      events.where((e) => e.countsAsPlay && e.songId.isNotEmpty).toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  for (final e in ordered) {
    final artist = ArtistPhotoService.extractPrimaryArtist(e.artist);
    final last = previous[e.songId];
    final returned = last != null && e.timestamp.difference(last).inDays >= 60;
    final spans = e.intervals.isEmpty
        ? [
            e.timestamp.millisecondsSinceEpoch,
            e.listenedDuration.inMilliseconds,
          ]
        : e.intervals;
    for (var i = 0; i + 1 < spans.length; i += 2) {
      var cursor = DateTime.fromMillisecondsSinceEpoch(spans[i]);
      final end = cursor.add(Duration(milliseconds: spans[i + 1]));
      previous[e.songId] = end;
      while (cursor.isBefore(end)) {
        // Advance by elapsed time to handle skipped and repeated local hours.
        final boundary = cursor.add(
          Duration(
            milliseconds:
                3600000 -
                (cursor.minute * 60000 +
                    cursor.second * 1000 +
                    cursor.millisecond),
          ),
        );
        final next = boundary.isBefore(end) ? boundary : end;
        final ms = next.difference(cursor).inMilliseconds;
        final month = _month(cursor);
        final bucket = months.putIfAbsent(
          month,
          () => _Bucket(month, CapsulePeriod.monthly),
        );
        bucket.add(
          e,
          artist,
          cursor,
          ms,
          returned && i == 0 && cursor == e.timestamp,
        );
        if (week != null &&
            !cursor.isBefore(monday) &&
            cursor.isBefore(week.end)) {
          week.add(
            e,
            artist,
            cursor,
            ms,
            returned && i == 0 && cursor == e.timestamp,
          );
        }
        cursor = next;
      }
    }
  }
  final appearances = <String, int>{};
  final keys = months.keys.toList()..sort();
  final capsules = [
    for (final key in keys) months[key]!.finish(appearances),
  ].reversed.toList();
  final selected =
      week?.finish({}) ??
      capsules.where((c) => c.periodStart == _month(date)).firstOrNull ??
      _Bucket(_month(date), period).finish({});
  return (capsules, selected);
}

class _Total {
  int ms = 0, plays = 0;
  ListeningEvent? last;
  void add(ListeningEvent event, int duration) {
    ms += duration;
    if (!identical(event, last)) plays++;
    last = event;
  }
}

class _Item extends _Total {
  _Item(this.id, this.name, this.art, this.subtitle);
  final String id, name;
  final String? art, subtitle;
  final days = <DateTime>{};
}

class _Ranking {
  final items = <String, _Item>{};
  void add(
    String id,
    String name,
    ListeningEvent e,
    int ms,
    DateTime day, {
    String? subtitle,
  }) {
    final item = items.putIfAbsent(
      id,
      () => _Item(id, name, e.artPath, subtitle),
    );
    item.add(e, ms);
    item.days.add(day);
  }

  List<RankedItem> rank({
    bool byPlays = false,
    int limit = 10,
    Map<String, int>? appearances,
    Set<String>? only,
  }) {
    final list =
        items.values.where((a) => only == null || only.contains(a.id)).toList()
          ..sort((a, b) {
            final time = b.ms.compareTo(a.ms);
            final count = b.plays.compareTo(a.plays);
            if (byPlays && count != 0) return count;
            if (time != 0) return time;
            return count != 0 ? count : a.id.compareTo(b.id);
          });
    return list.take(limit).indexed.map((entry) {
      final (i, item) = entry;
      final months = appearances != null && i < 5
          ? appearances.update(item.id, (v) => v + 1, ifAbsent: () => 1)
          : 0;
      return RankedItem(
        id: item.id,
        name: item.name,
        artPath: item.art,
        subtitle: item.subtitle,
        playCount: item.plays,
        listenTime: Duration(milliseconds: item.ms),
        rank: i + 1,
        topFiveMonths: months,
      );
    }).toList();
  }

  ArtistStreak? streak() {
    ArtistStreak? best;
    for (final item in items.values) {
      DateTime? previous;
      var length = 0;
      late DateTime first;
      for (final d in item.days.toList()..sort()) {
        if (previous == null ||
            d != DateTime(previous.year, previous.month, previous.day + 1)) {
          first = d;
          length = 0;
        }
        previous = d;
        length++;
        if (length > (best?.days ?? 1)) {
          best = ArtistStreak(
            artistName: item.name,
            artPath: item.art,
            days: length,
            startDate: first,
            endDate: d,
          );
        }
      }
    }
    return best;
  }
}

class _Bucket {
  _Bucket(this.start, this.period)
    : end = period == CapsulePeriod.monthly
          ? DateTime(start.year, start.month + 1)
          : DateTime(start.year, start.month, start.day + 7);
  final DateTime start, end;
  final CapsulePeriod period;
  final total = _Total();
  final daily = <DateTime, _Total>{};
  final hours = List.filled(24, 0), weekdays = List.filled(7, 0);
  final songs = _Ranking(),
      artists = _Ranking(),
      albums = _Ranking(),
      genres = _Ranking();
  final returns = <String>{};
  final quality = <String, Duration>{};

  void add(ListeningEvent e, String artist, DateTime t, int ms, bool returned) {
    final day = _day(t);
    total.add(e, ms);
    daily.putIfAbsent(day, _Total.new).add(e, ms);
    hours[t.hour] += ms;
    weekdays[t.weekday - 1] += ms;
    songs.add(e.songId, e.songTitle, e, ms, day, subtitle: e.artist);
    artists.add(artist.toLowerCase(), artist, e, ms, day);
    final album = e.album.trim();
    if (album.isNotEmpty) {
      albums.add(album.toLowerCase(), album, e, ms, day, subtitle: artist);
    }
    final genre = e.genre?.trim();
    if (genre != null && genre.isNotEmpty) {
      genres.add(genre.toLowerCase(), genre, e, ms, day);
    }
    if (returned) returns.add(e.songId);
    final tier = e.quality;
    if (tier != null) {
      quality[tier] =
          (quality[tier] ?? Duration.zero) + Duration(milliseconds: ms);
    }
  }

  int peak(List<int> data) =>
      data.indexOf(data.reduce((a, b) => a > b ? a : b));

  SoundCapsuleStats finish(Map<String, int> appearances) {
    final days = <DailyListeningStats>[];
    for (
      var d = start;
      d.isBefore(end);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      final row = daily[d];
      days.add(
        DailyListeningStats(
          date: d,
          totalTime: Duration(milliseconds: row?.ms ?? 0),
          trackCount: row?.plays ?? 0,
        ),
      );
    }
    final topGenres = genres.rank(limit: 5);
    return SoundCapsuleStats(
      periodStart: start,
      periodEnd: end.subtract(const Duration(microseconds: 1)),
      period: period,
      totalListeningTime: Duration(milliseconds: total.ms),
      totalTracksPlayed: total.plays,
      uniqueTracksPlayed: songs.items.length,
      uniqueArtists: artists.items.length,
      uniqueAlbums: albums.items.length,
      daysActive: daily.length,
      topArtists: artists.rank(appearances: appearances),
      topSongs: songs.rank(byPlays: true),
      topAlbums: albums.rank(),
      topGenres: topGenres,
      longestStreak: artists.streak(),
      unlikelyCombos: [
        if (topGenres.length >= 2)
          UnlikelyCombo(
            genreA: topGenres.first.name,
            genreB: topGenres.last.name,
          ),
      ],
      throwbacks: songs.rank(only: returns, limit: 5, byPlays: true),
      mostActiveDay: daily.isEmpty ? null : DayOfWeek.values[peak(weekdays)],
      peakHour: peak(hours),
      hourlyMilliseconds: hours,
      dailyStats: days,
      qualityBreakdown: quality,
    );
  }
}
