import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:basic_utils/basic_utils.dart'
    show CryptoUtils, X509Utils, ECPrivateKey, ECPublicKey;
import 'package:crypto/crypto.dart';
import 'package.dart';
part 'manual.dart';

(String, String) _certificate() {
  final pair = CryptoUtils.generateEcKeyPair();
  final priv = pair.privateKey as ECPrivateKey;
  final csr = X509Utils.generateEccCsrPem(
    {'CN': 'MyMusic Local Transfer'},
    priv,
    pair.publicKey as ECPublicKey,
  );
  return (
    X509Utils.generateSelfSignedCertificate(priv, csr, 1),
    CryptoUtils.encodePrivateEcdsaKeyToPkcs8(priv),
  );
}

bool _local(String host, {bool loopback = false}) {
  final address = InternetAddress.tryParse(host);
  if (address == null || address.type != InternetAddressType.IPv4) return false;
  final bytes = address.rawAddress;
  return loopback && address.isLoopback ||
      bytes[0] == 10 ||
      bytes[0] == 192 && bytes[1] == 168 ||
      bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31;
}

Future<List<String>> addresses() async => [
  for (final nic in await NetworkInterface.list(type: InternetAddressType.IPv4))
    for (final a in nic.addresses)
      if (_local(a.address) &&
          !nic.name.startsWith('rmnet') &&
          !nic.name.startsWith('tun'))
        a.address,
];

class Sender {
  Sender._(
    this.source,
    this._server,
    this.code,
    this._token,
    this.confirm,
    this.progress,
  );
  final Source source;
  final HttpServer _server;
  final String code, _token;
  final Future<bool> Function(String) confirm;
  final Progress progress;
  _ManualServer? _manual;
  String? get manualCode => _manual?.closed == false ? _manual!.digits : null;
  bool finished = false;
  Future<void> Function()? checkpoint;
  final completed = Completer<void>();
  String? _peer;
  bool _approved = false, _busy = false;
  Future<bool>? _approval;
  Timer? _expiry;
  int _sent = 0;
  late final int total = obj(
    source.data['objects'],
  ).values.fold<int>(0, (n, v) => n + (v['size'] as int));
  static Future<Sender> start(
    Source source,
    String address,
    Future<bool> Function(String) confirm,
    Progress progress, {
    bool manual = false,
    void Function()? onManualClosed,
  }) async {
    final (cert, key) = await Isolate.run(_certificate);
    final ctx = SecurityContext()
      ..useCertificateChainBytes(utf8.encode(cert))
      ..usePrivateKeyBytes(utf8.encode(key));
    final server = await HttpServer.bindSecure(
      InternetAddress(address),
      0,
      ctx,
    );
    final token = randomId(24);
    final der = base64Decode(
      cert
          .split('\n')
          .where((s) => !s.startsWith('-'))
          .map((s) => s.trim())
          .join(),
    );
    final code = 'mymusic://$address:${server.port}/${digest(der)}/$token';
    final s = Sender._(source, server, code, token, confirm, progress);
    if (manual) {
      try {
        final socket = await RawDatagramSocket.bind(
          InternetAddress(address).isLoopback
              ? InternetAddress.loopbackIPv4
              : InternetAddress.anyIPv4,
          _port,
          reuseAddress: false,
        );
        s._manual = _ManualServer(socket, Uri.parse(code))
          ..onClosed = onManualClosed;
      } on SocketException {
        /* QR works even if discovery is unavailable. */
      }
    }
    server.listen((r) async {
      try {
        await s._handle(r);
      } on IOException {
        /* Disconnected peer. */
      }
    });
    s._arm();
    return s;
  }

  void _arm() {
    _expiry?.cancel();
    _expiry = Timer(const Duration(minutes: 10), () => close());
  }

  Future<void> close() async {
    _expiry?.cancel();
    _manual?.close();
    if (!completed.isCompleted) completed.complete();
    await _server.close(force: true);
  }

  Future<void> _handle(HttpRequest r) async {
    final res = r.response;
    final peer = r.headers.value('X-Receiver') ?? '';
    final path = r.uri.pathSegments;
    if (r.method == 'POST' &&
        path.length == 2 &&
        path.first == 'manual' &&
        _manual != null &&
        _peer == null) {
      await _manual!.handle(r, _token);
      return;
    }
    if (r.method != 'GET' ||
        r.headers.value('authorization') != 'Bearer $_token' ||
        !RegExp(r'^[0-9a-f]{32}$').hasMatch(peer) ||
        (_peer != null && _peer != peer) ||
        (_busy &&
            !(path.length == 1 && path.first == 'pair' && _peer == peer))) {
      res.statusCode = 403;
      await res.close();
      return;
    }
    final pairing = path.length == 1 && path.first == 'pair';
    if (!pairing) _busy = true;
    try {
      if (pairing) {
        _manual?.close();
        _peer = peer;
        _approved = await (_approval ??= confirm(pairNumber(_token, peer)));
        if (!_approved) {
          res.statusCode = 403;
          await res.close();
          await close();
          return;
        }
      }
      if (!_approved || _peer != peer) {
        res.statusCode = 403;
        return;
      }
      _arm();
      if (path.length == 1 && path.first == 'pair') {
        res.write('OK');
      } else if (path.length == 1 && path.first == 'manifest') {
        res.add(utf8.encode(jsonEncode(source.data)));
      } else if (path.length == 3 &&
          path.first == 'block' &&
          source.data['objects'].containsKey(path[1])) {
        await checkpoint?.call();
        final bytes = await source.read(path[1], int.parse(path[2]));
        res.add(bytes);
        _sent += bytes.length;
        progress('Sending', _sent, total);
      } else if (path.length == 1 && path.first == 'finish') {
        finished = true;
        res.write('OK');
        await res.close();
        await close();
      } else {
        res.statusCode = 404;
      }
    } catch (_) {
      try {
        res.statusCode = 409;
      } catch (_) {}
    } finally {
      if (!pairing) _busy = false;
      try {
        await res.close();
      } catch (_) {}
    }
  }
}

String pairNumber(String token, String peer) =>
    (int.parse(keyOf([token, peer]).substring(0, 8), radix: 16) % 1000000)
        .toString()
        .padLeft(6, '0');

class _Rejected extends HttpException {
  _Rejected(int status) : super('Pairing or transfer rejected ($status)');
}

class Receiver extends Source {
  final HttpClient client;
  final Uri uri;
  final String token, peer;
  @override
  late final Json data;
  Receiver._(this.client, this.uri, this.token, this.peer);
  static Future<Receiver> connect(
    String code,
    Future<bool> Function(String) confirm, {
    bool loopback = false,
  }) async {
    final input = code.trim();
    final u = Uri.parse(
      _digitsPattern.hasMatch(input)
          ? await _manualCode(input, loopback)
          : input,
    );
    if (u.scheme != 'mymusic' ||
        !u.hasPort ||
        u.port < 1024 ||
        !_local(u.host, loopback: loopback) ||
        u.pathSegments.length != 2 ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(u.pathSegments[0]) ||
        !RegExp(r'^[0-9a-f]{48}$').hasMatch(u.pathSegments[1])) {
      throw const FormatException('Invalid local pairing code');
    }
    final pin = u.pathSegments[0];
    final token = u.pathSegments[1];
    final client = _pinned(u, pin);
    final receiver = Receiver._(
      client,
      Uri(scheme: 'https', host: u.host, port: u.port),
      token,
      randomId(),
    );
    try {
      Future<bool>? approval;
      await receiver._fetch(
        '/pair',
        32,
        onConnected: () {
          approval ??= confirm(pairNumber(token, receiver.peer));
        },
      );
      if (!await approval!) throw StateError('Pairing cancelled');
      final bytes = await receiver._fetch('/manifest', maxIndex);
      receiver.data = obj(jsonDecode(utf8.decode(bytes)));
      validate(receiver.data);
      return receiver;
    } catch (_) {
      client.close(force: true);
      rethrow;
    }
  }

  // Reuse the pinned client and receiver identity across transient disconnects.
  Future<Uint8List> _fetch(
    String path,
    int max, {
    void Function()? onConnected,
  }) async {
    for (int attempt = 0; ; attempt++) {
      try {
        return await _request(path, max, onConnected);
      } catch (error) {
        if (attempt >= 3 ||
            path == '/finish' ||
            !(error is SocketException ||
                error is TimeoutException ||
                error is HttpException && error is! _Rejected)) {
          rethrow;
        }
        await Future<void>.delayed(Duration(seconds: 1 << attempt));
      }
    }
  }

  Future<Uint8List> _request(
    String path,
    int max,
    void Function()? onConnected,
  ) async {
    final req = await client.getUrl(uri.replace(path: path));
    onConnected?.call();
    req.followRedirects = false;
    req.headers.set('Authorization', 'Bearer $token');
    req.headers.set('X-Receiver', peer);
    final res = await req.close().timeout(const Duration(minutes: 2));
    if (res.statusCode != 200) {
      await res.drain<void>();
      throw _Rejected(res.statusCode);
    }
    final result = BytesBuilder(copy: false);
    await for (final b in res.timeout(const Duration(seconds: 30))) {
      if (result.length + b.length > max) {
        throw const FormatException('Oversized response');
      }
      result.add(b);
    }
    return result.takeBytes();
  }

  @override
  Future<Uint8List> read(String hash, int index) =>
      _fetch('/block/$hash/$index', blockSize);

  Future<void> finish() async {
    try {
      await _fetch('/finish', 32);
    } finally {
      await close();
    }
  }

  @override
  Future<void> close() async {
    client.close(force: true);
  }
}
