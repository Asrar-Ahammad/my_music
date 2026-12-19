import '../../domain/models/listening_event.dart';
import '../../domain/models/song.dart';

/// Uses elapsed real time, independent of the seek position and playback speed.
class ListeningTracker {
  ListeningTracker(
    this.save, {
    Duration Function()? elapsed,
    DateTime Function()? now,
  }) : elapsed = elapsed ?? (Stopwatch()..start()).readElapsed,
       now = now ?? DateTime.now;
  final void Function(ListeningEvent) save;
  final Duration Function() elapsed;
  final DateTime Function() now;
  Song? _song;
  String? _playlist;
  final _intervals = <int>[];
  Duration? _started;
  int _completedMs = 0;
  int _savedMs = 0;

  void update(Song song, bool active, String? playlist) {
    if (_song?.id != song.id) finish();
    if (!active) {
      pause();
      return;
    }
    if (_started != null) return;
    _song = song;
    _playlist = playlist;
    _started = elapsed();
    _intervals.addAll([now().millisecondsSinceEpoch, 0]);
  }

  void checkpoint({bool closing = false}) {
    final start = _started;
    if (start == null) return;
    final ms = (elapsed() - start).inMilliseconds;
    final total = _completedMs + ms;
    if (closing) {
      _completedMs = total;
      _started = null;
    }
    if (ms == 0 && closing) {
      _intervals.length -= 2;
      return;
    }
    _intervals.last = ms;
    if (total < 30000 ||
        total == _savedMs ||
        (!closing && total - _savedMs < 30000)) {
      return;
    }
    _savedMs = total;
    final song = _song!;
    save(
      ListeningEvent(
        songId: song.id,
        songTitle: song.title,
        artist: song.artist,
        album: song.album,
        listenedDuration: Duration(milliseconds: total),
        songDuration: song.duration,
        timestamp: DateTime.fromMillisecondsSinceEpoch(_intervals.first),
        intervals: List.of(_intervals),
        playlistId: _playlist,
        folderPath: song.folderPath,
        artPath: song.artPath,
        quality: song.quality.qualityTier.name,
      ),
    );
  }

  void pause() => checkpoint(closing: true);
  void finish() {
    pause();
    _intervals.clear();
    _song = null;
    _completedMs = _savedMs = 0;
  }
}

extension on Stopwatch {
  Duration readElapsed() => elapsed;
}
