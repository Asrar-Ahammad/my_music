part of 'wifi.dart';

const _pairChannel = MethodChannel('mymusic/pairing');
const _port = 41823;
const _window = Duration(minutes: 10);
final _pinPattern = RegExp(r'^[0-9a-f]{64}$');
final _noncePattern = RegExp(r'^[0-9a-f]{32}$');
final _digitsPattern = RegExp(r'^[0-9]{6}$');

class _Exchange {
  final String nonce;
  final String pin;
  final String digits;
  final bool sender;
  int round = 1;
  _Exchange(this.nonce, this.pin, this.digits, this.sender);
  Future<String> produce() async =>
      (await _pairChannel.invokeMethod<String>('produce', {
        'nonce': nonce,
        'round': round,
        if (round == 1) ...{'digits': digits, 'sender': sender, 'pin': pin},
      }))!;
  Future<void> accept(String message) async {
    await _pairChannel.invokeMethod<void>('accept', {
      'nonce': nonce,
      'round': round,
      'message': message,
    });
    round++;
  }

  Future<void> close() =>
      _pairChannel.invokeMethod<void>('close', {'nonce': nonce});
}

Future<String> _message(Stream<List<int>> stream) async {
  final buffer = BytesBuilder();
  await for (final chunk in stream.timeout(const Duration(seconds: 8))) {
    if (buffer.length + chunk.length > 5000) throw const FormatException();
    buffer.add(chunk);
  }
  return ascii.decode(buffer.takeBytes());
}

// Discovery reveals only the ephemeral HTTPS endpoint. No code, verifier,
// library details or QR bearer token is advertised on the LAN.
class _ManualServer {
  final RawDatagramSocket socket;
  final Uri uri;
  final String digits = Random.secure()
      .nextInt(1000000)
      .toString()
      .padLeft(6, '0');
  _Exchange? exchange;
  int attempts = 0;
  bool busy = false, closed = false;
  Timer? expiry;
  void Function()? onClosed;
  _ManualServer(this.socket, this.uri) {
    expiry = Timer(_window, close);
    socket.listen((event) {
      if (event != RawSocketEvent.read || closed) return;
      final d = socket.receive();
      if (d == null ||
          d.data.length != 36 ||
          !_local(d.address.address, loopback: uri.host == '127.0.0.1')) {
        return;
      }
      final probe = ascii.decode(d.data, allowInvalid: true);
      if (!probe.startsWith('MM1:') ||
          !_noncePattern.hasMatch(probe.substring(4))) {
        return;
      }
      try {
        socket.send(
          ascii.encode(
            '$probe:${uri.host}:${uri.port}:${uri.pathSegments.first}',
          ),
          d.address,
          d.port,
        );
      } on SocketException {
        /* The next discovery probe can retry. */
      }
    }, onError: (_) => close());
  }
  void close() {
    if (closed) return;
    closed = true;
    expiry?.cancel();
    socket.close();
    onClosed?.call();
    final current = exchange;
    exchange = null;
    if (current != null) unawaited(current.close());
  }

  Future<void> handle(HttpRequest r, String token) async {
    final res = r.response;
    final nonce = r.headers.value('X-Receiver') ?? '';
    final round = int.tryParse(r.uri.pathSegments.last);
    if (closed ||
        busy ||
        !_noncePattern.hasMatch(nonce) ||
        round == null ||
        round < 1 ||
        round > 3) {
      res.statusCode = 403;
      await res.close();
      return;
    }
    busy = true;
    try {
      final incoming = await _message(r).timeout(const Duration(seconds: 10));
      if (closed) throw StateError('Expired');
      if (round == 1) {
        if (attempts >= 5) throw StateError('Limit');
        attempts++;
        await exchange?.close();
        exchange = _Exchange(nonce, uri.pathSegments.first, digits, true);
      }
      final current = exchange!;
      if (current.nonce != nonce || current.round != round) {
        throw const FormatException();
      }
      final response = await current.produce();
      await current.accept(incoming);
      if (closed) throw StateError('Expired');
      // The existing QR credential is sent over pinned TLS only after
      // explicit J-PAKE key confirmation for this certificate and peer.
      res.write(round == 3 ? '$response:$token' : response);
      if (round == 3) close();
    } catch (_) {
      res.statusCode = 403;
      await exchange?.close();
      exchange = null;
      if (attempts >= 5) close();
    } finally {
      busy = false;
      await res.close();
    }
  }
}

Future<Set<Uri>> _discover(bool loopback) async {
  final socket = await RawDatagramSocket.bind(
    loopback ? InternetAddress.loopbackIPv4 : InternetAddress.anyIPv4,
    0,
  );
  try {
    final targets = <String>{loopback ? '127.0.0.1' : '255.255.255.255'};
    if (!loopback) {
      socket.broadcastEnabled = true;
      try {
        targets.addAll(
          await _pairChannel.invokeListMethod<String>('broadcasts') ?? [],
        );
      } on PlatformException {
        /* Limited broadcast is still available. */
      }
    }
    final probe = 'MM1:${randomId()}';
    final found = <Uri>{};
    socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      final d = socket.receive();
      if (d == null ||
          d.port != _port ||
          d.data.length > 150 ||
          found.length >= 5) {
        return;
      }
      final fields = ascii.decode(d.data, allowInvalid: true).split(':');
      if (fields.length != 5 ||
          '${fields[0]}:${fields[1]}' != probe ||
          !_local(fields[2], loopback: loopback) ||
          fields[2] != d.address.address ||
          !_pinPattern.hasMatch(fields[4])) {
        return;
      }
      final port = int.tryParse(fields[3]);
      if (port == null || port < 1024 || port > 65535) return;
      found.add(
        Uri(
          scheme: 'https',
          host: fields[2],
          port: port,
          path: '/${fields[4]}',
        ),
      );
    }, onError: (_) {});
    for (int i = 0; i < 4; i++) {
      for (final target in targets) {
        try {
          socket.send(ascii.encode(probe), InternetAddress(target), _port);
        } on SocketException {
          continue;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (found.isNotEmpty) break;
    }
    return found;
  } finally {
    socket.close();
  }
}

HttpClient _pinned(Uri u, String pin) =>
    HttpClient(context: SecurityContext(withTrustedRoots: false))
      ..findProxy = ((_) => 'DIRECT')
      ..connectionTimeout = const Duration(seconds: 10)
      ..badCertificateCallback = (cert, host, port) =>
          host == u.host &&
          port == u.port &&
          sha256.convert(cert.der).toString() == pin;

Future<String> _manualCode(String digits, bool loopback) async {
  if (!_digitsPattern.hasMatch(digits)) {
    throw const FormatException('Enter six digits');
  }
  final endpoints = await _discover(loopback);
  if (endpoints.isEmpty) {
    throw StateError(
      'No sender found. Check the Wi-Fi network or scan the QR code.',
    );
  }
  for (final endpoint in endpoints) {
    final client = _pinned(endpoint, endpoint.pathSegments.first)
      ..connectionTimeout = const Duration(seconds: 4);
    final exchange = _Exchange(
      randomId(),
      endpoint.pathSegments.first,
      digits,
      false,
    );
    try {
      for (int round = 1; round <= 3; round++) {
        final req = await client.postUrl(
          endpoint.replace(path: '/manual/$round'),
        );
        req.followRedirects = false;
        req.headers.set('X-Receiver', exchange.nonce);
        req.write(await exchange.produce());
        final res = await req.close().timeout(const Duration(seconds: 10));
        if (res.statusCode != 200) break;
        final fields = (await _message(
          res,
        ).timeout(const Duration(seconds: 10))).split(':');
        await exchange.accept(fields.first);
        if (round == 3 &&
            fields.length == 2 &&
            RegExp(r'^[0-9a-f]{48}$').hasMatch(fields.last)) {
          return 'mymusic://${endpoint.authority}${endpoint.path}/${fields.last}';
        }
      }
    } on IOException {
      continue;
    } on PlatformException {
      continue;
    } on FormatException {
      continue;
    } on TimeoutException {
      continue;
    } finally {
      client.close(force: true);
      await exchange.close();
    }
  }
  throw StateError(
    'Could not verify the code. Check all six digits or scan a fresh QR code.',
  );
}
