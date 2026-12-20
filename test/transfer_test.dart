import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/data/transfer/catalog.dart';
import 'package:my_music/data/transfer/package.dart';
import 'package:my_music/data/transfer/restore.dart';
import 'package:my_music/data/transfer/wifi.dart';
import 'package:my_music/data/services/storage_service.dart';
import 'package:my_music/domain/models/playlist.dart';
import 'package:my_music/domain/models/song.dart';
import 'package:my_music/domain/models/audio_quality.dart';
import 'temporary_storage.dart';

class RealNetwork extends HttpOverrides {}

class AbortedConnection extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _AbortingClient(super.createHttpClient(context), this);
}

class _AbortingClient implements HttpClient {
  _AbortingClient(this.inner, this.network);
  final HttpClient inner;
  final AbortedConnection network;
  final seen = <String>{};

  @override
  Future<HttpClientRequest> getUrl(Uri uri) async {
    network.attempts++;
    if (seen.add(uri.path) && uri.path != '/finish') {
      throw const SocketException(
        'Software caused connection abort',
        osError: OSError('Connection aborted', 103),
      );
    }
    return inner.getUrl(uri);
  }

  @override
  set findProxy(String Function(Uri)? f) => inner.findProxy = f;
  @override
  set connectionTimeout(Duration? d) => inner.connectionTimeout = d;
  @override
  set badCertificateCallback(bool Function(X509Certificate, String, int)? f) =>
      inner.badCertificateCallback = f;
  @override
  void close({bool force = false}) => inner.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void progress(String _, int i, int j) {}
void main() {
  useTemporaryStorage();
  late Directory dir;
  late LiveSource source;
  late Song song;
  final db = StorageService();
  final playlist = Playlist(
    id: 'p',
    name: 'Local',
    songIds: ['a', 'a'],
    createdAt: DateTime(2025),
  );
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('transfer');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File(
      '${dir.path}/a.flac',
    ).writeAsBytes(Uint8List(blockSize + 32)..[0] = 123);
    song = Song(
      id: 'a',
      uri: file.path,
      title: 'Song',
      artist: 'Band',
      duration: const Duration(minutes: 3),
      album: 'Album',
      quality: const AudioQuality(format: 'FLAC'),
    );
    source = await catalog([song], progress: progress, playlist: playlist);
  });
  test(
    'encrypted native volumes, incremental reuse and verified restore',
    () async {
      final f = await writeBackup(
        source,
        dir,
        password: 'testing',
        progress: progress,
        volumeBytes: blockSize,
      );
      expect(await File('${f.path}.1').exists(), isTrue);
      await expectLater(Package.load(f, 'wrong'), throwsFormatException);
      final base = await Package.load(f, 'testing');
      final next = await writeBackup(
        source,
        dir,
        base: base,
        progress: progress,
      );
      expect(await next.length(), lessThan(5000));
      final pack = await Package.load(next, 'testing');
      final plan = RestorePlan(pack, [], {'': dir.path});
      await plan.prepare(progress);
      var blocks = 0;
      await expectLater(
        plan.transfer(progress, () async {
          if (++blocks == 3) throw StateError('pause');
        }),
        throwsStateError,
      );
      await plan.transfer(progress, () async {});
      expect(plan.failures, isEmpty);
      expect(
        await fileHash(File(plan.outputs.values.single)),
        await fileHash(File(song.uri)),
      );
      await File('${f.path}.1').delete();
      await expectLater(Package.load(next, 'testing'), throwsFormatException);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
  test('receiver recovers from Android socket abort before pairing', () async {
    final network = AbortedConnection();
    await HttpOverrides.runWithHttpOverrides(() async {
      int confirmations = 0;
      final sender = await Sender.start(
        source,
        '127.0.0.1',
        (_) async => true,
        progress,
      );
      try {
        final receiver = await Receiver.connect(sender.code, (_) async {
          expect(network.attempts, greaterThan(1));
          confirmations++;
          return true;
        }, loopback: true);
        expect(confirmations, 1);
        expect(network.attempts, 4);
        expect(receiver.data, equals(source.data));
        await receiver.finish();
      } finally {
        await sender.close();
      }
    }, network);
  });
  test('manual code expires with the ten-minute pairing session', () async {
    final deadlines = <void Function()>[];
    await HttpOverrides.runWithHttpOverrides(() async {
      final sender = await runZoned(
        () => Sender.start(
          source,
          '127.0.0.1',
          (_) async => true,
          progress,
          manual: true,
        ),
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            if (duration == const Duration(minutes: 10)) {
              deadlines.add(callback);
            }
            return parent.createTimer(zone, duration, callback);
          },
        ),
      );
      addTearDown(sender.close);
      expect(sender.manualCode, matches(RegExp(r'^[0-9]{6}$')));
      expect(deadlines, isNotEmpty);
      for (final fire in deadlines) {
        fire();
      }
      await sender.completed.future;
      expect(sender.manualCode, isNull);
    }, RealNetwork());
  });
  test('malformed pairing codes are rejected before discovery', () async {
    for (final code in [
      '12345',
      '1234567',
      '0000AB',
      'mymusic://example.org',
    ]) {
      await expectLater(
        Receiver.connect(code, (_) async => true),
        throwsFormatException,
      );
    }
  });
  test('offline pinned TLS and both confirmations', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      String? sender, receiver;
      final s = await Sender.start(source, '127.0.0.1', (n) async {
        sender = n;
        return true;
      }, progress);
      try {
        final r = await Receiver.connect(s.code, (n) async {
          receiver = n;
          return true;
        }, loopback: true);
        expect(sender, receiver);
        expect(
          digest(await r.read(source.paths.keys.single, 0)),
          digest(await source.read(source.paths.keys.single, 0)),
        );
        await r.finish();
      } finally {
        await s.close();
      }
    }, RealNetwork());
  });
  test('playlist missing positions, repeated import and M3U8', () async {
    await db.savePlaylists([]);
    final data = await catalog(
      [song],
      progress: progress,
      playlist: playlist,
      audio: false,
    );
    final plan = RestorePlan(data, [], {});
    await plan.prepare(progress);
    await plan.commit();
    expect(db.getPlaylists().single.songIds.length, 2);
    for (int i = 0; i < 2; i++) {
      final retry = RestorePlan(data, [song], {});
      await retry.prepare(progress);
      await retry.commit();
      expect(db.getPlaylists().single.songIds, ['a', 'a']);
    }
    final m = await exportM3u(playlist, [song], dir);
    final decoded = await importM3u(m, dir);
    expect(decoded.data['playlists'][0]['songIds'].length, 2);
    await m.writeAsString('../escape.flac');
    await expectLater(importM3u(m, dir), throwsFormatException);
  });
  test(
    'backup resumes from authenticated partial index without rewriting completed data',
    () async {
      late File partial;
      late String signature;
      var n = 0;
      await expectLater(
        writeBackup(
          source,
          dir,
          progress: progress,
          onStarted: (file, d) async {
            partial = file;
            signature = d;
          },
          checkpoint: () async {
            if (++n == 2) throw StateError('stop');
          },
        ),
        throwsStateError,
      );
      final index = await Package.load(partial, '', incomplete: true);
      final out = await completeBackup(
        index,
        source,
        progress: progress,
        headerDigest: signature,
      );
      final data = await Package.load(out, '');
      expect((await data.read(source.paths.keys.single, 1)).length, 32);
    },
  );
  test(
    'identical audio in separate folders keeps two destinations unless optimized',
    () async {
      final copy = await File(song.uri).copy('${dir.path}/b.flac');
      final result = await catalog([
        song,
        song.copyWith(id: 'b', uri: copy.path),
      ], progress: progress);
      expect(result.paths.length, 1);
      for (final optimize in [false, true]) {
        final plan = RestorePlan(result, [], {
          '': dir.path,
        }, optimize: optimize);
        await plan.prepare(progress);
        expect(plan.tasks.length, optimize ? 1 : 2);
        expect(plan.outputs.values.toSet().length, optimize ? 1 : 2);
      }
    },
  );
  test(
    'playlist merge keeps existing sequence and appends only new tracks',
    () async {
      await db.savePlaylists([
        Playlist(
          id: 'existing',
          name: 'Local',
          songIds: ['b', 'b'],
          createdAt: DateTime(2024),
        ),
      ]);
      final fresh = Playlist(
        id: 'new',
        name: 'Local',
        songIds: ['a', 'a'],
        createdAt: DateTime(2026),
      );
      final data = await catalog(
        [song],
        progress: progress,
        playlist: fresh,
        audio: false,
      );
      final plan = RestorePlan(data, [song], {});
      await plan.prepare(progress);
      expect(plan.conflicts.values.single, Conflict.both);
      plan.conflicts[plan.conflicts.keys.single] = Conflict.merge;
      await plan.commit();
      expect(db.getPlaylists().single.songIds, ['b', 'b', 'a']);
    },
  );
  test(
    'refuses traversal, unsupported versions and remote playlists',
    () async {
      expect(() => safeRelative('Music/../escape'), throwsFormatException);
      expect(
        () => validate({...source.data, 'version': 2}),
        throwsFormatException,
      );
      final m = File('${dir.path}/unsafe.m3u8');
      await m.writeAsString('https://example.com/song.flac');
      await expectLater(importM3u(m, dir), throwsFormatException);
    },
  );
  test(
    'library snapshot remaps favorites and restores a paused playback checkpoint',
    () async {
      await db.saveFavorites({'a'});
      await db.savePlaybackState(
        currentSong: song,
        position: const Duration(seconds: 42),
        queue: [song, song],
        originalQueue: [song, song],
        currentIndex: 1,
        isShuffle: true,
        loopMode: 'all',
      );
      final data = await catalog([song], progress: progress, audio: false);
      final moved = song.copyWith(id: 'newId');
      final plan = RestorePlan(data, [moved], {});
      await plan.prepare(progress);
      await plan.commit();
      expect(db.getFavorites(), contains('newId'));
      final state = db.getSavedPlaybackState()!;
      expect(state['song']['id'], 'newId');
      expect(state['positionMs'], 42000);
      expect(state['currentIndex'], 1);
      expect(state['queue'].length, 2);
    },
  );
  test(
    'large playlist retains 12,500 missing positions and stable ordering',
    () async {
      final ids = List.generate(12500, (i) => 'gone_$i');
      final list = playlist.copyWith(
        id: 'large',
        name: 'Offline tracks',
        songIds: ids,
      );
      final data = await catalog(
        [],
        playlist: list,
        audio: false,
        progress: progress,
      );
      final plan = RestorePlan(data, [], {});
      await plan.prepare(progress);
      expect(plan.unavailable, ids.length);
      expect(
        plan.lists.single['songIds'],
        plan.tracks.map((e) => e['id']).toList(),
      );
    },
  );
  test(
    'renamed collision does not overwrite existing music or lose LRC pair',
    () async {
      final input = File(song.uri);
      final lyrics = File('${dir.path}/a.lrc');
      await lyrics.writeAsString('[00:01.0]text');
      final data = await catalog(
        [song],
        playlist: playlist,
        progress: progress,
      );
      final root = await Directory('${dir.path}/mapped').create();
      final existing = await File(
        '${root.path}/a.flac',
      ).writeAsString('original');
      final plan = RestorePlan(data, [], {
        (sourcePath(input.path).split('/')..removeLast()).join('/'): root.path,
      });
      await plan.prepare(progress);
      await plan.transfer(progress, () async {});
      expect(plan.failures, isEmpty);
      expect(await existing.readAsString(), 'original');
      expect(await File('${root.path}/a (imported 1).lrc').exists(), true);
    },
  );
  test(
    'selected playlists share one audio payload and exclude history',
    () async {
      final source = await catalog(
        [song],
        progress: progress,
        selection: [
          playlist,
          playlist.copyWith(id: 'other'),
        ],
      );
      expect(source.paths.length, 1);
      expect(source.data['playlists'].length, 2);
      expect(source.data.containsKey('history'), false);
    },
  );
}
