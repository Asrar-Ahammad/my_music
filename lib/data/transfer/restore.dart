import 'journal.dart';
import 'dart:io';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;
import '../../core/constants/app_constants.dart';
import '../../domain/models/listening_event.dart';
import '../../domain/models/song.dart';
import '../../domain/models/playlist.dart';
import '../services/storage_service.dart';
import '../services/file_scanner_service.dart';
import 'catalog.dart';
import 'package.dart';

enum Conflict { both, merge, replace, skip }

class CopyTask {
  final String hash, path, root;
  final int size;
  CopyTask(this.hash, this.path, this.root, this.size);
}

class RestorePlan {
  final Source source;
  final List<Song> library;
  final Map<String, String> mappings;
  final bool optimize;
  final Set<String> include;
  final Map<String, String> chosen;
  final tasks = <CopyTask>[];
  final matched = <String, String>{};
  final outputs = <String, String>{};
  final covers = <String, String>{};
  final conflicts = <String, Conflict>{};
  final warnings = <String>[];
  final candidates = <String, List<Song>>{};
  final failures = <String>[];
  final verified = <String>{};
  final storage = StorageService();
  late final tracks = rows(source.data['tracks']);
  late final lists = rows(source.data['playlists']);
  late final songs = {for (final s in library) s.id: s};
  late final baseline = keyOf(
    storage.getPlaylists().map((e) => e.toMap()).toList(),
  );
  late final job = keyOf([
    source.data['origin'],
    source.data['tracks'],
    mappings,
    optimize,
  ]);
  final requiredSpace = <String, int>{};
  int reused = 0, saved = 0, done = 0;
  Iterable<List<String>> get duplicateGroups {
    final groups = <String, List<String>>{};
    for (final t in tracks) {
      if (t['hash'] != null) (groups[t['hash']] ??= []).add(t['path']);
    }
    return groups.values.where((g) => g.length > 1);
  }

  int get bytes => tasks.fold(0, (n, t) => n + t.size);
  int get unavailable => tracks
      .where(
        (t) => !matched.containsKey(t['id']) && !outputs.containsKey(t['id']),
      )
      .length;
  RestorePlan(
    this.source,
    this.library,
    this.mappings, {
    this.optimize = false,
    this.include = defaults,
    this.chosen = const {},
  });
  Future<void> prepare(
    Progress progress, {
    Future<void> Function()? checkpoint,
  }) async {
    validate(source.data);
    final objects = obj(source.data['objects']);
    final bySize = <int, List<Song>>{};
    final sizes = tracks
        .where((e) => optimize || !objects.containsKey(e['hash']))
        .map((e) => e['size'])
        .whereType<int>()
        .toSet();
    final exact = <String, List<Song>>{};
    for (final s in library) {
      if (sizes.isEmpty) break;
      if (s.isAsset) continue;
      await checkpoint?.call();
      final stat = await File(s.uri).stat();
      if (sizes.contains(stat.size)) (bySize[stat.size] ??= []).add(s);
    }
    final claimed = <String>{};
    final unique = <String, String>{};
    final seen = <String>{};
    final reserved = <String>{};
    final resolved = <String, String>{};
    Future<String> destination(String rel, String hash) async {
      final keys =
          mappings.keys.where((k) => k == '' || rel.startsWith('$k/')).toList()
            ..sort((a, b) => b.length.compareTo(a.length));
      if (keys.isEmpty) throw StateError('Choose a destination');
      final prefix = keys.first;
      final root = mappings[prefix]!;
      var suffix = prefix == '' ? rel : rel.substring(prefix.length + 1);
      if (prefix.isEmpty && suffix.startsWith('${p.basename(root)}/')) {
        suffix = suffix.substring(p.basename(root).length + 1);
      }
      final path = await safeTarget(root, suffix);
      final actual = resolved[path.path];
      if (actual == hash) return path.path;
      var file = path;
      int i = 1;
      while (reserved.contains(file.path.toLowerCase()) ||
          await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.notFound) {
        if (await FileSystemEntity.type(file.path, followLinks: false) ==
                FileSystemEntityType.file &&
            await fileHash(file) == hash) {
          verified.add(file.path);
          reused++;
          return file.path;
        }
        file = File(
          '${p.withoutExtension(path.path)} (imported ${i++})${p.extension(path.path)}',
        );
      }
      if (i > 1) warnings.add('Renamed $rel to ${p.basename(file.path)}');
      reserved.add(file.path.toLowerCase());
      resolved[file.path] = hash;
      final size = objects[hash]['size'] as int;
      tasks.add(CopyTask(hash, file.path, root, size));
      requiredSpace[root] = (requiredSpace[root] ?? 0) + size;
      return file.path;
    }

    for (final (i, t) in tracks.indexed) {
      await checkpoint?.call();
      progress('Matching songs', i, tracks.length);
      final id = t['id'] as String;
      final hash = t['hash'] as String?;
      final path = t['path'] as String;
      if (t['asset'] != null && songs[t['asset']]?.isAsset == true) {
        matched[id] = t['asset'];
        continue;
      }
      if (chosen.containsKey(id) && songs.containsKey(chosen[id])) {
        matched[id] = chosen[id]!;
        continue;
      }
      if (hash == null) continue;
      if (!FileScannerService.supportedExtensions.contains(
        p.extension(path).toLowerCase(),
      )) {
        throw FormatException('Unsupported audio file $path');
      }
      if (objects.containsKey(hash) && seen.add(hash) == false) {
        saved += t['size'] as int;
      }
      if (optimize && unique.containsKey(hash)) {
        final first = unique[hash]!;
        if (matched.containsKey(first)) {
          matched[id] = matched[first]!;
        } else if (outputs.containsKey(first)) {
          outputs[id] = outputs[first]!;
        }
        continue;
      }
      unique[hash] = id;
      final carrying = objects.containsKey(hash);
      if (!carrying || optimize) {
        for (final s in bySize.remove(t['size']) ?? <Song>[]) {
          try {
            await checkpoint?.call();
            final info = await fingerprint(s.uri);
            (exact[info['sha']] ??= []).add(s);
          } on FileSystemException {
            warnings.add('Could not inspect ${s.title}');
          }
        }
        final options = exact[hash] ?? [];
        final same = options
            .where((s) => sourcePath(s.uri) == path || s.uri == t['local'])
            .toList();
        final pick = same.length == 1
            ? same.first
            : options.length == 1
            ? options.first
            : null;
        if (pick != null && (optimize || !claimed.contains(pick.id))) {
          matched[id] = pick.id;
          claimed.add(pick.id);
          reused++;
          continue;
        }
        if (options.isNotEmpty) candidates[id] = options;
        if (!carrying && source is LiveSource && t['local'] != null) {
          final local = t['local'] as String;
          outputs[id] = local;
          verified.add(local);
          continue;
        }
      }
      if (carrying) outputs[id] = await destination(path, hash);
    }
    final audioNames = {
      for (final t in tracks)
        if (outputs.containsKey(t['id']))
          p.withoutExtension(t['path']): p.basenameWithoutExtension(
            outputs[t['id']]!,
          ),
    };
    for (final e in rows(source.data['extras'])) {
      final rel = e['path'] as String;
      final ext = p.extension(rel).toLowerCase();
      if (!['.lrc', '.png', '.jpg', '.jpeg', '.webp'].contains(ext)) {
        throw const FormatException('Invalid attachment');
      }
      if (!include.contains(ext == '.lrc' ? 'lyrics' : 'covers')) continue;
      final renamed = audioNames[p.withoutExtension(rel)];
      final routed = ext == '.lrc' && renamed != null
          ? p.join(p.dirname(rel), '$renamed.lrc')
          : rel;
      covers[e['hash']] = await destination(p.normalize(routed), e['hash']);
    }
    final current = storage.getPlaylists();
    baseline;
    for (final pl in lists) {
      final old = existing(pl, current);
      if (old == null) continue;
      final stamp = 'transfer.list.${keyOf(pl['id'])}';
      if (prefs.get('$stamp.rev') == keyOf(pl) &&
          prefs.get('$stamp.local') == keyOf(old.toMap())) {
        continue;
      }
      final mapped = [
        for (final k in pl['songIds'])
          matched[k] ?? (outputs[k] == null ? k : trackId(outputs[k]!)),
      ];
      if (old.name == pl['name'] &&
          keyOf(old.songIds) == keyOf(mapped) &&
          pl['cover'] == null &&
          old.customArtPath == null &&
          keyOf(storage.getPlaylistPlaybackSettings(old.id)) ==
              keyOf(pl['settings'])) {
        continue;
      }
      conflicts[pl['id']] = Conflict.both;
    }
  }

  Playlist? existing(Json pl, List<Playlist> current) {
    final imported = prefs.get('transfer.list.${keyOf(pl['id'])}');
    return current
            .where(
              (e) =>
                  !e.isSystem &&
                  (e.id == imported || keyOf([libraryId(), e.id]) == pl['id']),
            )
            .firstOrNull ??
        current
            .where(
              (e) =>
                  !e.isSystem &&
                  e.name.toLowerCase() == pl['name'].toString().toLowerCase(),
            )
            .firstOrNull;
  }

  Future<void> transfer(
    Progress progress,
    Future<void> Function() checkpoint,
  ) async {
    failures.clear();
    done = 0;
    final total = bytes;
    final objects = obj(source.data['objects']);
    final local = <String, File>{};
    for (final task in tasks) {
      final out = File(task.path);
      final temp = File(
        p.join(out.parent.path, '.mymusic-${keyOf([job, task.path])}.partial'),
      );
      final before = done;
      try {
        await checkpoint();
        if (!await Directory(task.root).exists()) {
          throw FileSystemException('Reconnect storage', task.root);
        }
        await out.parent.create(recursive: true);
        if (await out.parent.resolveSymbolicLinks() != out.parent.path ||
            await FileSystemEntity.isLink(temp.path)) {
          throw const FormatException('Storage mapping changed');
        }
        if (await out.exists()) {
          if (await fileHash(out) != task.hash) {
            throw StateError('Destination changed');
          }
        } else {
          final meta = objects[task.hash];
          int offset = 0;
          if (!await temp.exists()) await temp.create(exclusive: true);
          final size = await temp.length();
          for (int i = 0; i < meta['chunks'].length; i++) {
            await checkpoint();
            final n = chunkLength(meta, i);
            final want = meta['chunks'][i];
            if (offset + n > size ||
                digest(await range(temp, offset, n)) != want) {
              final data = local[task.hash] == null
                  ? await source.read(task.hash, i)
                  : await range(local[task.hash]!, offset, n);
              if (data.length != n || digest(data) != want) {
                throw const FormatException('Block verification failed');
              }
              if (await FileSystemEntity.isLink(temp.path)) {
                throw const FormatException('Unsafe temporary path');
              }
              final handle = await temp.open(mode: FileMode.append);
              try {
                await handle.truncate(offset);
                await handle.writeFrom(data);
                await handle.flush();
              } finally {
                await handle.close();
              }
            }
            offset += n;
            progress(
              'Copying ${p.basename(task.path)}',
              before + offset,
              total,
            );
          }
          if (await temp.length() > task.size) {
            final handle = await temp.open(mode: FileMode.append);
            try {
              await handle.truncate(task.size);
            } finally {
              await handle.close();
            }
          }
          if (await fileHash(temp) != task.hash) {
            throw const FormatException('File verification failed');
          }
          if (await out.exists()) throw StateError('Destination changed');
          await temp.rename(out.path);
        }
        verified.add(task.path);
        local[task.hash] = out;
        done = before + task.size;
        progress('Verified ${verified.length} files', done, total);
      } on FileSystemException catch (e) {
        failures.add('${p.basename(task.path)} · ${e.message}');
        if (!await Directory(task.root).exists() ||
            e.osError?.errorCode == 28) {
          break;
        }
      } on FormatException catch (e) {
        failures.add('${p.basename(task.path)} · ${e.message}');
      }
    }
  }

  Future<int> commit({
    bool spatialSupported = false,
    bool deferQueue = false,
  }) async {
    final data = source.data;
    final ids = <String, String>{...matched};
    final pending = <String, dynamic>{};
    for (final t in tracks) {
      final k = t['id'] as String;
      final path = outputs[k];
      if (path != null && verified.contains(path)) ids[k] = trackId(path);
      if (!ids.containsKey(k)) {
        pending['missing:${keyOf(k)}'] = {...t}..remove('local');
      }
    }
    String resolve(String k) => ids[k] ?? 'missing:${keyOf(k)}';
    final added = await FileScannerService().scanFiles(
      outputs.values.where(verified.contains).toSet().toList(),
    );
    final lookup = {...songs, for (final s in added) s.id: s};
    final current = storage.getPlaylists();
    if (keyOf(current.map((e) => e.toMap()).toList()) != baseline) {
      throw StateError('Playlists changed. Review again before restoring.');
    }
    final changes = <String, Json>{};
    final settings = changes[AppConstants.settingsBox] = <String, dynamic>{};
    final playlistBox = changes[AppConstants.playlistsBox] =
        <String, dynamic>{};
    final playlistIds = <String, String>{};
    final prior = obj(prefs.get('transfer.pending', defaultValue: {}));
    final patches = <String, String>{
      for (final entry in ids.entries)
        'missing:${keyOf(entry.key)}': entry.value,
    };
    for (final k in patches.keys) {
      prior.remove(k);
    }
    settings['transfer.pending'] = {...prior, ...pending};
    final protected = Set<String>.from(
      prefs.get('transfer.protected', defaultValue: []),
    );
    protected.addAll(ids.values);
    settings['transfer.protected'] = protected.toList();
    if (include.contains('playlists')) {
      for (final pl in lists) {
        final key = pl['id'] as String;
        final name = pl['name'] as String;
        final items = List<String>.from(pl['songIds']).map(resolve).toList();
        final old = existing(pl, current);
        final art = covers[pl['cover']];
        final stamp = 'transfer.list.${keyOf(key)}';
        final imported = settings[stamp] ?? prefs.get(stamp);
        final action = conflicts[key] ?? Conflict.both;
        final priorList = current.where((e) => e.id == imported).firstOrNull;
        final signature = keyOf(pl);
        if (priorList != null &&
            prefs.get('$stamp.rev') == signature &&
            prefs.get('$stamp.local') == keyOf(priorList.toMap())) {
          playlistIds[key] = priorList.id;
          continue;
        }
        if (old != null &&
            (action == Conflict.skip ||
                old.name == name &&
                    keyOf(old.songIds) == keyOf(items) &&
                    art == null &&
                    old.customArtPath == null &&
                    keyOf(storage.getPlaylistPlaybackSettings(old.id)) ==
                        keyOf(pl['settings']))) {
          playlistIds[key] = old.id;
          continue;
        }
        final separate = old == null || action == Conflict.both;
        final id = separate ? 'pl_${randomId()}' : old.id;
        playlistIds[key] = id;
        final merge = old != null && action == Conflict.merge;
        final used = old?.songIds.toSet() ?? <String>{};
        var label = name;
        if (separate && old != null) {
          var i = 1;
          while (current.any((e) => e.name == label)) {
            label = '$name (Imported ${i++})';
          }
        }
        final value = merge
            ? old.copyWith(songIds: [...old.songIds, ...items.where(used.add)])
            : Playlist(
                id: id,
                name: label,
                songIds: items,
                createdAt:
                    DateTime.tryParse(pl['createdAt'] ?? '') ?? DateTime.now(),
                customArtPath: art != null && verified.contains(art)
                    ? art
                    : null,
              );
        if (separate) {
          current.add(value);
        } else {
          current[current.indexWhere((e) => e.id == id)] = value;
        }
        settings[stamp] = id;
        settings['$stamp.rev'] = signature;
        settings['$stamp.local'] = keyOf(value.toMap());
        if (!merge && pl['settings'] != null) {
          final mode = pl['settings']['loopMode'];
          playlistBox['playback_settings_$id'] = {
            'isShuffle': pl['settings']['isShuffle'] == true,
            'loopMode': ['one', 'off', 'all'].contains(mode) ? mode : 'off',
          };
        }
      }
    }
    String patch(String id) => patches[id] ?? id;
    final serialized = current
        .map((l) => l.copyWith(songIds: l.songIds.map(patch).toList()).toMap())
        .toList();
    playlistBox['all_playlists'] = serialized;
    playlistBox['all_playlists_backup'] = serialized;
    changes[AppConstants.scanFoldersBox] = {
      'custom_files': {
        ...storage.getCustomFilePaths(),
        ...outputs.values.where(verified.contains),
      }.toList(),
    };
    changes[AppConstants.favoritesBox] = {
      'favorite_ids': {
        ...storage.getFavorites().map(patch),
        if (include.contains('favorites'))
          for (final k in data['favorites'] ?? []) resolve(k),
      }.toList(),
    };
    if (include.contains('history') && data['history'] != null) {
      final history = Hive.box(AppConstants.listeningHistoryBox);
      final events = changes[AppConstants.listeningHistoryBox] =
          <String, dynamic>{};
      final cutoff = DateTime.now()
          .subtract(
            const Duration(
              days: AppConstants.defaultHistoryRetentionMonths * 30,
            ),
          )
          .millisecondsSinceEpoch;
      for (final raw in rows(data['history'])) {
        final id = resolve(raw['songId']);
        final song = lookup[id];
        final event = ListeningEvent.fromMap({
          ...raw,
          'songId': id,
          'artPath': song?.artPath,
          'folderPath': song?.folderPath,
          'playlistId': playlistIds[raw['playlistId']],
        });
        final ts = event.timestamp.millisecondsSinceEpoch;
        if (ts < cutoff || !event.countsAsPlay) continue;
        final key = 'import_${keyOf(raw['event'] ?? raw)}';
        if (!history.containsKey('${ts}_$id')) events[key] = event.toMap();
      }
    }
    if (patches.isNotEmpty &&
        Hive.isBoxOpen(AppConstants.listeningHistoryBox)) {
      final history = Hive.box(AppConstants.listeningHistoryBox);
      for (final k in history.keys.whereType<String>().where(
        (k) => k.startsWith('import_'),
      )) {
        final raw = history.get(k);
        if (raw is Map && patches.containsKey(raw['songId'])) {
          final id = patches[raw['songId']];
          (changes[AppConstants.listeningHistoryBox] ??= {})[k] = {
            ...raw,
            'songId': id,
            'artPath': lookup[id]?.artPath,
            'folderPath': lookup[id]?.folderPath,
          };
        }
      }
    }
    if (patches.isNotEmpty && Hive.isBoxOpen(AppConstants.aiSongTagsBox)) {
      final tags = Hive.box(AppConstants.aiSongTagsBox);
      for (final key in patches.keys) {
        final tag = tags.get(key);
        if (tag is Map) {
          (changes[AppConstants.aiSongTagsBox] ??= {})[patches[key]!] = {
            ...tag,
            'songId': patches[key],
          };
        }
      }
    }
    if (include.contains('tags') &&
        data['tags'] != null &&
        Hive.isBoxOpen(AppConstants.aiSongTagsBox)) {
      final tags = changes[AppConstants.aiSongTagsBox] ??= <String, dynamic>{};
      for (final tag in rows(data['tags'])) {
        final id = resolve(tag['songId']);
        tags[id] = {...tag, 'songId': id};
      }
    }
    if (include.contains('recents') && data['recent'] != null) {
      final all = [
        ...storage.getRecentlyPlayed(),
        for (final r in rows(data['recent']))
          if (['playlist', 'album', 'artist'].contains(r['type']))
            {...r, 'id': playlistIds[r['id']] ?? r['id'], 'artUri': null},
      ];
      all.sort((a, b) => (b['playedAt'] as int).compareTo(a['playedAt']));
      final unique = <String>{};
      settings['recently_played_items'] = all
          .where((r) => unique.add('${r['type']}/${r['id']}'))
          .take(20)
          .toList();
    }
    final pref = obj(data['preferences'] ?? {});
    if (include.contains('appearance')) {
      for (final k in appearance) {
        final v = pref[k];
        if ((k == 'is_dark_mode' || k.endsWith('_grid_view'))
            ? v is bool
            : v is String) {
          settings[k] = v;
        }
      }
    }
    if (include.contains('preset') && pref['equalizer_preset'] != null) {
      final preset = pref['equalizer_preset'];
      if ([
        'Normal',
        'Flat',
        '8-Bit Chiptune',
        'Bass Boost',
        'Retro Arcade',
        'Vocal / Lead',
        'Custom',
      ].contains(preset)) {
        settings['equalizer_preset'] = preset;
      } else {
        warnings.add('Unsupported EQ preset');
      }
    }
    if (include.contains('bands') && pref['equalizer_bands'] != null) {
      final v = List<num>.from(pref['equalizer_bands']);
      if (v.length == 5 && v.every((n) => n.abs() <= 10)) {
        settings['equalizer_bands'] = v.map((n) => n.toDouble()).toList();
        settings['equalizer_enabled'] = pref['equalizer_enabled'] == true;
      } else {
        warnings.add('Unsupported EQ bands');
      }
    }
    if (include.contains('spatial') && pref['spatial_audio_enabled'] != null) {
      if (spatialSupported) {
        settings['spatial_audio_enabled'] =
            pref['spatial_audio_enabled'] == true;
        final strength = pref['spatial_audio_strength'];
        if (strength is int) {
          settings['spatial_audio_strength'] = strength.clamp(0, 1000);
        }
        for (final k in ['spatial_audio_mode', 'spatial_reverb_preset']) {
          if (pref[k] is String) settings[k] = pref[k];
        }
      } else {
        warnings.add('Spatial audio unsupported');
      }
    }
    final session = data['session'];
    if (include.contains('queue') && session != null) {
      final queue = List<String>.from(session['queue']).map(resolve).toList();
      final index = session['index'] as int;
      final active = index < 0 || index >= queue.length
          ? null
          : lookup[queue[index]];
      if (active != null) {
        final position = include.contains('position')
            ? (session['position'] as int? ?? 0).clamp(
                0,
                active.duration.inMilliseconds,
              )
            : 0;
        final modes = include.contains('modes');
        final state = {
          'song': active.toMap(),
          'positionMs': position,
          'queue': [
            for (final id in queue)
              if (lookup[id] != null) lookup[id]!.toMap(),
          ],
          'originalQueue': [
            for (final k in session['originalQueue'])
              if (lookup[resolve(k)] != null) lookup[resolve(k)]!.toMap(),
          ],
          'currentIndex': queue.take(index).where(lookup.containsKey).length,
          'isShuffle': modes && session['shuffle'] == true,
          'loopMode': modes && ['all', 'one'].contains(session['loop'])
              ? session['loop']
              : 'off',
          'playlistId': playlistIds[session['playlist']],
        };
        settings['transfer.queue'] = state;
        if (!deferQueue) {
          settings['saved_playback_state'] = state;
          settings['playback_position'] = {'positionMs': position};
        }
      } else {
        warnings.add(
          'Current track unavailable. Restore the queue after reconnecting files.',
        );
      }
    }
    await TransferJournal.commit(changes);
    return pending.length;
  }
}
