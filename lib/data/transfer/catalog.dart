import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;
import '../../core/constants/app_constants.dart';
import '../../domain/models/song.dart';
import '../../domain/models/playlist.dart';
import '../services/storage_service.dart';
import '../services/listening_history_service.dart';
import 'package.dart';

Box get prefs => Hive.box(AppConstants.settingsBox);
const appearance = [
  'is_dark_mode',
  'key_dark_palette',
  'key_light_palette',
  'app_font',
  'playlist_grid_view',
  'album_grid_view',
  'artist_grid_view',
  'mini_player_art_style',
  'now_playing_art_style',
];
const audioKeys = [
  'equalizer_preset',
  'equalizer_bands',
  'equalizer_enabled',
  'spatial_audio_enabled',
  'spatial_audio_strength',
  'spatial_audio_mode',
  'spatial_reverb_preset',
];
const defaults = {
  'playlists',
  'favorites',
  'history',
  'recents',
  'lyrics',
  'covers',
  'tags',
  'queue',
  'position',
  'modes',
};
String trackId(String path) => 'file_${path.hashCode}';
String libraryId() {
  final id = prefs.get('transfer.library') as String?;
  if (id != null) return id;
  final next = randomId();
  prefs.put('transfer.library', next);
  return next;
}

Future<Json> fingerprint(String path) async {
  final stat = await File(path).stat();
  final k = 'transfer.hash.${keyOf(path)}';
  final stamp =
      '${stat.size}/${stat.modified.microsecondsSinceEpoch}/${stat.changed.microsecondsSinceEpoch}';
  final cached = prefs.get(k);
  if (cached is Map && cached['stamp'] == stamp) return obj(cached);
  final info = await Isolate.run(() => inspectFile(path));
  info['stamp'] = stamp;
  await prefs.put(k, info);
  return info;
}

String revision(List<Song> songs) {
  final storage = StorageService();
  return keyOf([
    for (final s in songs) [s.id, s.isFavorite],
    storage.getFavorites().toList()..sort(),
    storage.getPlaylists().map((v) => v.toMap()).toList(),
    ListeningHistoryService().eventCount,
    for (final k in [...appearance, ...audioKeys]) prefs.get(k),
  ]);
}

Future<LiveSource> catalog(
  List<Song> library, {
  required Progress progress,
  Playlist? playlist,
  List<Playlist>? selection,
  bool audio = true,
  Set<String> include = defaults,
  Future<void> Function()? checkpoint,
}) async {
  final storage = StorageService();
  final origin = libraryId();
  final byId = {
    for (final s in library) s.id: s,
    for (final s in library) s.uri: s,
  };
  final scoped = playlist != null || selection != null;
  final lists =
      selection ??
      (playlist == null
          ? (include.contains('playlists')
                ? storage.getPlaylists().where((v) => !v.isSystem).toList()
                : <Playlist>[])
          : [playlist]);
  final pending = obj(prefs.get('transfer.pending', defaultValue: {}));
  final refs = {for (final pl in lists) ...pl.songIds};
  final selected = !scoped
      ? library
      : refs.map((id) => byId[id]).whereType<Song>().toSet().toList();
  final missing = <String>[];
  final objects = <String, Json>{}, paths = <String, String>{};
  final tracks = <Json>[], extras = <Json>[], playlists = <Json>[];
  final saved = storage.getSavedPlaybackState();
  final favorites = storage.getFavorites();
  final recent = storage.getRecentlyPlayed();
  final tags = include.contains('tags') && !scoped
      ? storage.getAllAiSongTags()
      : <String, Map<String, dynamic>>{};
  final history = !scoped && include.contains('history')
      ? ListeningHistoryService().getAllEvents()
      : null;
  String portable(String id) =>
      pending[id]?['id'] ?? keyOf([origin, byId[id]?.id ?? id]);
  for (final ref in refs.where((id) => !byId.containsKey(id))) {
    final prior = pending[ref];
    final title = prior?['title'] ?? p.basename(ref);
    tracks.add(
      prior != null
          ? obj(prior)
          : {
              'id': portable(ref),
              'title': title,
              'path': 'Unavailable/${portable(ref)}',
            },
    );
    missing.add(title);
  }
  Future<Json> inspect(String path, bool carry) async {
    final info = await fingerprint(path);
    final hash = info['sha'] as String;
    if (carry) {
      objects[hash] = {'size': info['size'], 'chunks': info['chunks']};
      paths[hash] = path;
    }
    return info;
  }

  Future<String?> extra(String? path, String dest) async {
    if (path == null || !await File(path).exists()) return null;
    final hash = (await inspect(path, true))['sha'] as String;
    extras.add({'hash': hash, 'path': safeRelative(dest)});
    return hash;
  }

  final lyrics = storage.getLocalLrcFolderPath();
  final volumes = selected
      .where((s) => s.uri.startsWith('/storage/') && !s.isAsset)
      .map((s) => p.split(s.uri)[2])
      .toSet();
  String relative(Song s) {
    final path = sourcePath(s.uri);
    if (volumes.length < 2 || !s.uri.startsWith('/storage/')) return path;
    final volume = p.split(s.uri)[2];
    return '${volume == 'emulated' ? 'Internal' : volume}/$path';
  }

  for (final (i, s) in selected.indexed) {
    await checkpoint?.call();
    progress('Indexing songs', i, selected.length);
    final t = <String, dynamic>{
      'id': portable(s.id),
      'title': s.title,
      'artist': s.artist,
      'album': s.album,
      'duration': s.duration.inMilliseconds,
      'path': s.isAsset ? 'Bundled/${s.id}' : relative(s),
    };
    tracks.add(t);
    if (s.isAsset) {
      t['asset'] = s.id;
      continue;
    }
    try {
      final info = await inspect(s.uri, audio);
      t.addAll({'hash': info['sha'], 'size': info['size']});
      if (include.contains('lyrics')) {
        final side = p.setExtension(s.uri, '.lrc');
        final path = await File(side).exists()
            ? side
            : lyrics == null
            ? null
            : p.join(lyrics, p.basename(side));
        if (path != null) await extra(path, p.setExtension(t['path'], '.lrc'));
      }
    } on FileSystemException {
      missing.add(s.title);
    }
  }
  for (final pl in lists) {
    final art = pl.customArtPath;
    final cover = include.contains('covers') && art != null
        ? await extra(
            art,
            'MyMusic/Covers/${keyOf([origin, pl.id, art])}${p.extension(art).toLowerCase()}',
          )
        : null;
    playlists.add({
      'id': keyOf([origin, pl.id]),
      'name': pl.name,
      'createdAt': pl.createdAt.toIso8601String(),
      'songIds': pl.songIds.map(portable).toList(),
      'cover': cover,
      'settings': storage.getPlaylistPlaybackSettings(pl.id),
    });
  }

  List<String> queue(String k) => [
    for (final s in rows(saved?[k])) portable(s['id']),
  ];
  final data = <String, dynamic>{
    'version': 1,
    'app': AppConstants.appVersion,
    'origin': origin,
    'kind': scoped
        ? 'playlist'
        : audio
        ? 'library'
        : 'data',
    'created': DateTime.now().millisecondsSinceEpoch,
    'tracks': tracks,
    'objects': objects,
    'extras': extras,
    'playlists': playlists,
    'missing': missing,
    if (!scoped) ...{
      if (include.contains('favorites'))
        'favorites': favorites.map(portable).toList(),
      if (history != null)
        'history': [
          for (final e in history)
            {
              ...e.toMap(),
              'artPath': null,
              'folderPath': null,
              'songId': portable(e.songId),
              'playlistId': e.playlistId == null
                  ? null
                  : keyOf([origin, e.playlistId]),
              'event': keyOf([
                origin,
                e.songId,
                e.timestamp.millisecondsSinceEpoch,
              ]),
            },
        ],
      if (include.contains('recents'))
        'recent': [
          for (final r in recent)
            if (r['type'] != 'folder')
              {
                ...r,
                'artUri': null,
                if (r['type'] == 'playlist') 'id': keyOf([origin, r['id']]),
              },
        ],
      if (include.contains('tags'))
        'tags': [
          for (final t in tags.entries) {...t.value, 'songId': portable(t.key)},
        ],
      'preferences': {
        for (final k in [
          if (include.contains('appearance')) ...appearance,
          if (include.contains('preset')) 'equalizer_preset',
          if (include.contains('bands')) ...[
            'equalizer_bands',
            'equalizer_enabled',
          ],
          if (include.contains('spatial')) ...audioKeys.skip(3),
        ])
          if (prefs.containsKey(k)) k: prefs.get(k),
      },
      if (saved != null && include.contains('queue'))
        'session': {
          'queue': queue('queue'),
          'originalQueue': queue('originalQueue'),
          'index': saved['currentIndex'],
          'position': include.contains('position') ? saved['positionMs'] : 0,
          'shuffle': include.contains('modes') && saved['isShuffle'] == true,
          'loop': include.contains('modes') ? saved['loopMode'] : 'off',
          'playlist': keyOf([origin, saved['playlistId']]),
        },
    },
  };
  validate(data);
  return LiveSource(data, paths);
}

Future<File> exportM3u(
  Playlist playlist,
  List<Song> songs,
  Directory dir,
) async {
  final lookup = {
    for (final s in songs) s.id: s,
    for (final s in songs) s.uri: s,
  };
  final output = StringBuffer('#EXTM3U\n');
  for (final id in playlist.songIds) {
    final song = lookup[id];
    if (song == null || song.isAsset) {
      throw StateError('Missing or built-in tracks require MyMusic format');
    }
    final name = '${song.artist} - ${song.title}'.replaceAll(
      RegExp(r'[\r\n]'),
      ' ',
    );
    final path = p.isWithin(dir.path, song.uri)
        ? p.relative(song.uri, from: dir.path)
        : sourcePath(song.uri);
    output.writeln('#EXTINF:${song.duration.inSeconds},$name');
    output.writeln('./${safeRelative(path)}');
  }
  final file = File(
    p.join(
      dir.path,
      '${playlist.name.replaceAll(RegExp(r'[^a-zA-Z0-9 _-]'), '_').takeName()}-${randomId(4)}.m3u8',
    ),
  );
  await file.create(exclusive: true);
  return file.writeAsString(output.toString(), flush: true);
}

extension on String {
  String takeName() => length > 70 ? substring(0, 70) : this;
}

Future<LiveSource> importM3u(File file, Directory root) async {
  if (await file.length() > 16 * 1024 * 1024) {
    throw const FormatException('Playlist too large');
  }
  final text = await file.readAsString();
  final tracks = <String, Json>{}, ids = <String>[];
  for (final line in const LineSplitter().convert(text)) {
    final s = line.trim().replaceAll('\\', '/');
    if (s.toUpperCase().startsWith('#EXT-X-')) {
      throw const FormatException('Streaming lists are not supported');
    }
    if (s.isEmpty || s.startsWith('#')) continue;
    if (s.contains(':') || s.startsWith('//')) {
      throw const FormatException('Only local music paths are allowed');
    }
    final rel = s.startsWith('/')
        ? sourcePath(s)
        : safeRelative(s.replaceFirst(RegExp(r'^\./'), ''));
    final f = await safeTarget(root.path, rel);
    final id = keyOf(rel);
    ids.add(id);
    if (tracks.containsKey(id)) continue;
    final meta = await f.exists() ? await fingerprint(f.path) : null;
    tracks[id] = {
      'id': id,
      'title': p.basename(rel),
      'path': rel,
      'hash': meta?['sha'],
      'size': meta?['size'],
      'local': f.path,
    };
  }
  if (ids.isEmpty) throw const FormatException('No local songs');
  return LiveSource({
    'kind': 'playlist',
    'version': 1,
    'objects': {},
    'tracks': tracks.values.toList(),
    'playlists': [
      {
        'id': keyOf(text),
        'name': p.basenameWithoutExtension(file.path),
        'songIds': ids,
      },
    ],
  }, {});
}
