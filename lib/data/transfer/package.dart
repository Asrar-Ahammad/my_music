import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' hide Hmac;
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;

typedef Json = Map<String, dynamic>;
typedef Progress = void Function(String stage, int done, int total);
const blockSize = 4 * 1024 * 1024;
const maxIndex = 128 * 1024 * 1024;
String randomId([int count = 16]) {
  final rng = Random.secure();
  return List.generate(
    count,
    (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

String digest(List<int> bytes) => sha256.convert(bytes).toString();
String keyOf(Object? data) => digest(utf8.encode(jsonEncode(data)));
Json obj(dynamic data) => Map<String, dynamic>.from(data as Map);
List<Json> rows(dynamic list) => [
  for (final item in list as List? ?? []) obj(item),
];
String safeRelative(String path) {
  if (path.isEmpty ||
      path.length > 4096 ||
      path.contains(RegExp(r'[:\\\x00-\x1f]')) ||
      path
          .split('/')
          .any((s) => s.isEmpty || s == '.' || s == '..' || s.length > 255)) {
    throw const FormatException('Invalid relative path');
  }
  return path;
}

String sourcePath(String path) {
  final parts = p.split(path);
  final start = path.startsWith('/storage/emulated/0/')
      ? 4
      : path.startsWith('/storage/')
      ? 3
      : 1;
  return safeRelative(parts.skip(start).join('/'));
}

Future<File> safeTarget(String root, String relative) async {
  final base = await Directory(root).resolveSymbolicLinks();
  var current = base;
  for (final part in safeRelative(relative).split('/')) {
    current = p.join(current, part);
    if (await FileSystemEntity.isLink(current)) {
      throw const FormatException('Link outside storage mapping');
    }
  }
  return File(current);
}

Future<Json> inspectFile(String path) async {
  final file = File(path);
  final before = await file.stat();
  if (before.type != FileSystemEntityType.file || before.size <= 0) {
    throw FileSystemException('Unavailable file', path);
  }
  final chunks = <String>[];
  final handle = await file.open();
  final result = _Result();
  final sink = sha256.startChunkedConversion(result);
  try {
    for (int i = 0; i < before.size; i += blockSize) {
      final b = await handle.read(min(blockSize, before.size - i));
      if (b.isEmpty) throw StateError('Source file changed');
      chunks.add(digest(b));
      sink.add(b);
    }
  } finally {
    await handle.close();
  }
  sink.close();
  final after = await file.stat();
  if (after.modified != before.modified || after.size != before.size) {
    throw StateError('File changed during scan');
  }
  return {'size': before.size, 'sha': result.value, 'chunks': chunks};
}

class _Result implements Sink<Digest> {
  late String value;
  @override
  void add(Digest d) {
    value = d.toString();
  }

  @override
  void close() {}
}

Future<String> fileHash(File f) =>
    Isolate.run(() async => (await sha256.bind(f.openRead()).first).toString());

/// File and Wi-Fi transports expose identical, bounded content reads.
abstract class Source {
  Json get data;
  Future<Uint8List> read(String hash, int index);
  Future<void> close() async {}
}

class LiveSource extends Source {
  @override
  final Json data;
  final Map<String, String> paths;
  LiveSource(this.data, this.paths);
  @override
  Future<Uint8List> read(String hash, int index) async {
    final info = data['objects'][hash];
    final n = chunkLength(info, index);
    final handle = await File(paths[hash]!).open();
    try {
      await handle.setPosition(index * blockSize);
      final bytes = await handle.read(n);
      if (digest(bytes) != info['chunks'][index]) {
        throw StateError('Source changed, scan again');
      }
      return bytes;
    } finally {
      await handle.close();
    }
  }
}

int chunkLength(Map info, int index) {
  final size = info['size'] as int;
  if (index < 0 || index * blockSize >= size) {
    throw const FormatException('Invalid block');
  }
  return min(blockSize, size - index * blockSize);
}

void validate(Json data) {
  if (data['version'] != 1 ||
      !['library', 'playlist', 'data'].contains(data['kind'])) {
    throw const FormatException('Unsupported MyMusic format');
  }
  final hex = RegExp(r'^[0-9a-f]{64}$');
  final objects = obj(data['objects']);
  for (final entry in objects.entries) {
    final meta = entry.value;
    final n = meta['size'] as int;
    if (n <= 0 ||
        n > 1 << 42 ||
        !hex.hasMatch(entry.key) ||
        (meta['chunks'] as List).length != (n + blockSize - 1) ~/ blockSize ||
        !(meta['chunks'] as List).every(
          (v) => v is String && hex.hasMatch(v),
        )) {
      throw const FormatException('Invalid file index');
    }
  }
  final ids = <String>{};
  if ((data['tracks'] as List).length > 500000) {
    throw const FormatException('Too many songs');
  }
  for (final pl in rows(data['playlists'])) {
    if (pl['id'] is! String ||
        pl['name'] is! String ||
        pl['songIds'] is! List ||
        !(pl['songIds'] as List).every((v) => v is String)) {
      throw const FormatException('Invalid playlist');
    }
  }
  for (final item in rows(data['tracks'])) {
    if (item['id'] is! String || !ids.add(item['id'])) {
      throw const FormatException('Duplicate song identity');
    }
    if (objects.containsKey(item['hash']) &&
        objects[item['hash']]['size'] != item['size']) {
      throw const FormatException('File size mismatch');
    }
    safeRelative(item['path']);
    if (item['hash'] != null && !hex.hasMatch(item['hash'])) {
      throw const FormatException('Invalid song reference');
    }
  }
  for (final e in rows(data['history'])) {
    final duration = e['listenedMs'];
    final intervals = e['intervals'] ?? [];
    if (duration is! int ||
        duration < 0 ||
        duration > 31536000000 ||
        intervals is! List ||
        intervals.length.isOdd ||
        intervals.length > 200000) {
      throw const FormatException('Invalid listening duration');
    }
    var total = 0;
    for (int i = 0; i < intervals.length; i += 2) {
      DateTime.fromMillisecondsSinceEpoch(intervals[i]);
      final ms = intervals[i + 1] as int;
      if (ms < 0 || ms > duration) {
        throw const FormatException('Invalid listening interval');
      }
      total += ms;
    }
    if (intervals.isNotEmpty && total != duration) {
      throw const FormatException('Listening time mismatch');
    }
  }
  for (final item in rows(data['extras'])) {
    safeRelative(item['path']);
    if (!objects.containsKey(item['hash'])) {
      throw const FormatException('Missing payload');
    }
  }
}

Future<SecretKey> _key(String password, String salt) async {
  if (password.isEmpty) throw const FormatException('Password required');
  return Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKeyFromPassword(password: password, nonce: utf8.encode(salt));
}

Future<Uint8List> _seal(List<int> bytes, SecretKey? key, String label) async {
  if (key == null) return Uint8List.fromList(bytes);
  return (await AesGcm.with256bits().encrypt(
    bytes,
    secretKey: key,
    aad: utf8.encode(label),
  )).concatenation();
}

Future<Uint8List> _open(Uint8List bytes, SecretKey? key, String label) async {
  if (key == null) return bytes;
  try {
    return Uint8List.fromList(
      await AesGcm.with256bits().decrypt(
        SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16),
        secretKey: key,
        aad: utf8.encode(label),
      ),
    );
  } on SecretBoxAuthenticationError {
    throw const FormatException('Wrong password or damaged backup');
  }
}

Future<Uint8List> range(File file, int offset, int size) async {
  final h = await file.open();
  try {
    await h.setPosition(offset);
    final bytes = await h.read(size);
    if (bytes.length != size) throw const FormatException('Incomplete volume');
    return bytes;
  } finally {
    await h.close();
  }
}

/// The first volume starts with a bounded envelope. Every snapshot has a full
/// index. Inherited objects point directly to immutable earlier volumes.
class Package extends Source {
  final File file;
  final SecretKey? key;
  final String salt;
  @override
  final Json data;
  final Json locations;
  final int header;
  Package(
    this.file,
    this.key,
    this.salt,
    this.data,
    this.locations,
    this.header,
  );
  static Future<Json> envelope(File file) async {
    final prefix = ascii.decode(await range(file, 0, 16));
    if (!prefix.startsWith('MYMUSIC1')) {
      throw const FormatException('Invalid package');
    }
    final n = int.parse(prefix.substring(8), radix: 16);
    if (n < 1 || n > 1024) throw const FormatException('Invalid header');
    final env = obj(jsonDecode(utf8.decode(await range(file, 16, n))));
    env['start'] = 16 + n;
    return env;
  }

  static Future<Package> load(
    File file,
    String password, {
    bool incomplete = false,
  }) async {
    final env = await envelope(file);
    final salt = env['salt'] as String;
    final key = salt.isEmpty ? null : await _key(password, salt);
    final length = env['length'] as int;
    if (length < 1 || length > maxIndex) {
      throw const FormatException('Index too large');
    }
    final bytes = await range(file, env['start'], length);
    if (digest(bytes) != env['digest']) {
      throw const FormatException('Index damaged');
    }
    final raw = await _open(bytes, key, 'index');
    final index = await Isolate.run(() => obj(jsonDecode(utf8.decode(raw))));
    final data = obj(index['data']);
    validate(data);
    final pack = Package(
      file,
      key,
      salt,
      data,
      obj(index['locations']),
      env['start'] + length,
    );
    if (incomplete) return pack;
    final checks = <String, int>{};
    for (final id in (data['objects'] as Map).keys) {
      final meta = data['objects'][id];
      final loc = pack.locations[id];
      final chunks = meta['chunks'] as List;
      if (loc is! List || loc.length != chunks.length) {
        throw const FormatException('Missing blocks');
      }
      for (final (i, part) in loc.indexed) {
        if (part[1] is! int || part[1] < 0) {
          throw const FormatException('Invalid offset');
        }
        final name = pack._part(part[0]);
        final end =
            (part[1] as int) +
            chunkLength(meta, i) +
            (key == null ? 0 : 28) +
            (part[0] == '' ? pack.header : 0);
        checks[name] = max(checks[name] ?? 0, end);
      }
    }
    for (final e in checks.entries) {
      final f = File(e.key);
      if (await FileSystemEntity.isLink(e.key) ||
          !await f.exists() ||
          await f.length() < e.value) {
        throw FormatException(
          'Missing or incomplete part ${p.basename(e.key)}',
        );
      }
    }
    return pack;
  }

  String _part(String name) {
    if (name.isEmpty) return file.path;
    if (!RegExp(r'^MyMusic-[0-9a-f]+\.mymusic(\.\d+)?$').hasMatch(name)) {
      throw const FormatException('Invalid volume name');
    }
    return p.join(file.parent.path, name);
  }

  @override
  Future<Uint8List> read(String hash, int index) async {
    final loc = locations[hash][index];
    final bytes = await range(
      File(_part(loc[0])),
      loc[1] + (loc[0] == '' ? header : 0),
      chunkLength(data['objects'][hash], index) + (key == null ? 0 : 28),
    );
    return _open(bytes, key, '$hash/$index');
  }
}

Future<File> writeBackup(
  Source source,
  Directory dir, {
  required Progress progress,
  String password = '',
  Package? base,
  int volumeBytes = 2 * 1024 * 1024 * 1024,
  Future<void> Function(File file, String digest)? onStarted,
  Future<void> Function()? checkpoint,
}) async {
  final id = randomId();
  final name = 'MyMusic-$id.mymusic';
  final out = File(p.join(dir.path, name));
  if (await out.exists()) throw StateError('Backup already exists');
  if (base != null && base.file.parent.absolute.path != dir.absolute.path) {
    throw StateError('Keep snapshots in the same folder');
  }
  final salt = base?.salt ?? (password.isEmpty ? '' : randomId());
  final key = base != null
      ? base.key
      : salt.isEmpty
      ? null
      : await _key(password, salt);
  final locations = <String, dynamic>{};
  final objects = obj(source.data['objects']);
  int part = 0, offset = 0;
  for (final e in objects.entries) {
    final hash = e.key;
    final old = base?.locations[hash];
    if (old != null) {
      locations[hash] = [
        for (final row in old)
          row[0] == ''
              ? [p.basename(base!.file.path), row[1] + base.header]
              : row,
      ];
      continue;
    }
    final blocks = <List<dynamic>>[];
    for (int i = 0; i < e.value['chunks'].length; i++) {
      final n = chunkLength(e.value, i) + (key == null ? 0 : 28);
      if (offset + n >
              volumeBytes -
                  (part == 0 ? min(volumeBytes ~/ 4, maxIndex + 2048) : 0) &&
          offset > 0) {
        part++;
        offset = 0;
      }
      blocks.add([part == 0 ? '' : '$name.$part', offset]);
      offset += n;
    }
    locations[hash] = blocks;
  }
  final index = {'data': source.data, 'locations': locations};
  final raw = await Isolate.run(() => utf8.encode(jsonEncode(index)));
  final bytes = await _seal(raw, key, 'index');
  if (bytes.length > maxIndex) {
    throw StateError('Split this library into smaller selections');
  }
  final env = utf8.encode(
    jsonEncode({'length': bytes.length, 'salt': salt, 'digest': digest(bytes)}),
  );
  final header =
      (BytesBuilder(copy: false)
            ..add(
              Uint8List.fromList([
                ...ascii.encode(
                  'MYMUSIC1${env.length.toRadixString(16).padLeft(8, '0')}',
                ),
                ...env,
              ]),
            )
            ..add(bytes))
          .takeBytes();
  final temp = File('${out.path}.partial');
  await temp.create(exclusive: true);
  await temp.writeAsBytes(header, flush: true);
  await onStarted?.call(temp, digest(header));
  final pack = Package(temp, key, salt, source.data, locations, header.length);
  return completeBackup(
    pack,
    source,
    progress: progress,
    checkpoint: checkpoint,
    headerDigest: digest(header),
    resume: false,
  );
}

/// Only resume an index recorded in the local job journal. No passwords,
/// certificate keys or user media are stored in the journal.
Future<File> completeBackup(
  Package pack,
  Source source, {
  required Progress progress,
  required String headerDigest,
  Future<void> Function()? checkpoint,
  bool resume = true,
}) async {
  final temp = pack.file;
  if (!RegExp(
        r'^MyMusic-[0-9a-f]{32}\.mymusic\.partial$',
      ).hasMatch(p.basename(temp.path)) ||
      await FileSystemEntity.isLink(temp.path) ||
      digest(await range(temp, 0, pack.header)) != headerDigest) {
    throw const FormatException('Unrecognized backup checkpoint');
  }
  final out = File(p.withoutExtension(temp.path));
  if (await out.exists()) throw StateError('Backup already published');
  final name = p.basename(out.path);
  final key = pack.key;
  final objects = obj(pack.data['objects']);
  final locations = pack.locations;
  final volumes = <String, File>{'': temp};
  int done = 0;
  final total = objects.entries.fold<int>(
    0,
    (n, e) => n + (e.value['size'] as int),
  );
  for (final e in objects.entries) {
    for (int i = 0; i < e.value['chunks'].length; i++) {
      await checkpoint?.call();
      final loc = locations[e.key][i];
      final suffix = loc[0] as String;
      final offset = (loc[1] as int) + (suffix.isEmpty ? pack.header : 0);
      final length = chunkLength(e.value, i);
      final stored = length + (key == null ? 0 : 28);
      final inherited = suffix.isNotEmpty && !suffix.startsWith('$name.');
      if (inherited) {
        if (resume &&
            digest(await pack.read(e.key, i)) != e.value['chunks'][i]) {
          throw const FormatException('Earlier backup is damaged');
        }
        done += length;
        continue;
      }
      if (!volumes.containsKey(suffix)) {
        final file = File(pack._part(suffix));
        if (await FileSystemEntity.isLink(file.path)) {
          throw const FormatException('Unsafe part');
        }
        if (!resume || !await file.exists()) await file.create(exclusive: true);
        volumes[suffix] = file;
      }
      final file = volumes[suffix]!;
      bool ready = false;
      if (resume && await file.length() >= offset + stored) {
        try {
          ready = digest(await pack.read(e.key, i)) == e.value['chunks'][i];
        } on FormatException {
          ready = false;
        }
      }
      if (!ready) {
        if (!source.data['objects'].containsKey(e.key)) {
          throw StateError('Reconnect the original source files to resume');
        }
        final bytes = await source.read(e.key, i);
        if (digest(bytes) != e.value['chunks'][i]) {
          throw StateError('Source changed');
        }
        final chunk = await _seal(bytes, key, '${e.key}/$i');
        final h = await file.open(mode: FileMode.append);
        try {
          await h.truncate(offset);
          await h.writeFrom(chunk);
          await h.flush();
        } finally {
          await h.close();
        }
        if (digest(await range(file, offset, stored)) != digest(chunk)) {
          throw StateError('Backup verification failed');
        }
      }
      done += length;
      progress('Writing and verifying', done, total);
    }
  }
  if (digest(await range(temp, 0, pack.header)) != headerDigest) {
    throw StateError('Backup index verification failed');
  }
  if (await out.exists()) throw StateError('Name conflict');
  return temp.rename(out.path);
}
