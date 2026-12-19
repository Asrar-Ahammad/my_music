/// A single playback event recorded when a song is played.
/// Persisted in the listening_history Hive box for Sound Capsule analytics.
class ListeningEvent {
  final String songId;
  final String songTitle;
  final String artist;
  final String album;
  final String? genre;
  final String? artPath;

  /// How long the user actually listened (may be less than [songDuration] on skip).
  final Duration listenedDuration;

  /// Total duration of the song.
  final Duration songDuration;

  /// When playback of this song began.
  final DateTime timestamp;

  final String? playlistId;
  final String? folderPath;

  // Alternating epoch start and elapsed milliseconds for each active interval.
  final List<int> intervals;
  final String? quality;
  const ListeningEvent({
    this.intervals = const [],
    this.quality,
    required this.songId,
    required this.songTitle,
    required this.artist,
    required this.album,
    this.genre,
    this.artPath,
    required this.listenedDuration,
    required this.songDuration,
    required this.timestamp,
    this.playlistId,
    this.folderPath,
  });

  bool get countsAsPlay => listenedDuration.inSeconds >= 30;

  Map<String, dynamic> toMap() => {
    'songId': songId,
    'intervals': intervals,
    'quality': quality,
    'songTitle': songTitle,
    'artist': artist,
    'album': album,
    'genre': genre,
    'artPath': artPath,
    'listenedMs': listenedDuration.inMilliseconds,
    'songDurationMs': songDuration.inMilliseconds,
    'timestamp': timestamp.millisecondsSinceEpoch,
    'playlistId': playlistId,
    'folderPath': folderPath,
  };

  factory ListeningEvent.fromMap(Map<dynamic, dynamic> map) {
    return ListeningEvent(
      intervals: List<int>.from(map['intervals'] as List? ?? const []),
      quality: map['quality'] as String?,
      songId: (map['songId'] as String?) ?? '',
      songTitle: (map['songTitle'] as String?) ?? 'Unknown',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      album: (map['album'] as String?) ?? 'Unknown Album',
      genre: map['genre'] as String?,
      artPath: map['artPath'] as String?,
      listenedDuration: Duration(
        milliseconds: (map['listenedMs'] as int?) ?? 0,
      ),
      songDuration: Duration(
        milliseconds: (map['songDurationMs'] as int?) ?? 0,
      ),
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      playlistId: map['playlistId'] as String?,
      folderPath: map['folderPath'] as String?,
    );
  }
}
