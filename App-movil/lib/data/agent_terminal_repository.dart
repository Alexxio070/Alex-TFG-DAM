// Parte común de los repositorios de terminal reales: rutas de `/terminales` y WebSocket del
// enganche, según doc/agente/terminal-sesiones-tmux.md.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'http/pinned_http_client.dart';
import 'repositories/agent_exceptions.dart';
import 'repositories/auth_repository.dart';
import 'repositories/terminal_repository.dart';

const _closedByAgent = 4000;
const _sessionLost = 4001;

// Sin respuesta en este tiempo, la conexión se da por perdida y la app se vuelve a enganchar.
const _pingInterval = Duration(seconds: 10);

/// Habla con las rutas de terminal del agente. Cada variante solo decide por dónde ([client]), a
/// qué dirección ([baseUri]) y cuánto esperar ([timeout]).
abstract class AgentTerminalRepository implements TerminalRepository {
  AgentTerminalRepository(this._token);

  final String? Function() _token;

  HttpClient get client;
  Uri get baseUri;
  Duration get timeout;

  Map<String, String> get _headers => {
    if (_token() case final token?) HttpHeaders.authorizationHeader: 'Bearer $token',
  };

  @override
  Future<String> create({required bool window}) async {
    final body = await _request('POST', '/terminales', body: {'ventana': window});
    return _parsed(() => (body as Map)['id'] as String);
  }

  @override
  Future<List<String>> list() async {
    final body = await _request('GET', '/terminales');
    return _parsed(
      () => [for (final terminal in (body as Map)['terminales'] as List) terminal['id'] as String],
    );
  }

  @override
  Future<void> close(String id) async {
    try {
      await _request('DELETE', '/terminales/$id');
    } on TerminalClosedException {
      return;
    }
  }

  @override
  Future<TerminalLink> attach(String id, {required int columns, required int rows}) async {
    final uri = baseUri.replace(
      scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws/terminal/$id',
    );
    final connecting = WebSocket.connect('$uri', headers: _headers, customClient: client);
    try {
      final socket = await _guarded(connecting);
      socket.pingInterval = _pingInterval;
      return _WebSocketTerminalLink(socket)..resize(columns, rows);
    } on AgentUnavailableException {
      // Si conecta cuando ya nadie lo espera, no debe quedarse enganchado.
      unawaited(connecting.then((socket) => socket.close(), onError: (_) {}));
      rethrow;
    } on WebSocketException catch (error) {
      switch (error.httpStatusCode) {
        case HttpStatus.notFound:
          throw TerminalClosedException();
        case HttpStatus.unauthorized:
          // El error del WebSocket no trae el cuerpo del 401; otra petición sí dice el motivo.
          await list();
      }
      throw AgentUnavailableException(kUnexpectedFormatMessage);
    }
  }

  Future<Object?> _request(String method, String path, {Map<String, Object?>? body}) async {
    final (status, text) = await _guarded(_send(method, path, body));
    final Object? json;
    try {
      json = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      throw AgentUnavailableException(kUnexpectedFormatMessage);
    }
    throwIfSessionError(status, json);
    if (status < 300) return json;
    final error = json is Map ? json : const {};
    switch (error['error']) {
      case 'terminal_desconocida':
        throw TerminalClosedException();
      case 'no_encontrado':
        throw AgentErrorException('Actualiza el agente del PC para usar la terminal');
    }
    throw AgentErrorException('${error['mensaje'] ?? 'El agente respondió con el código $status'}');
  }

  Future<(int, String)> _send(String method, String path, Map<String, Object?>? body) async {
    final request = await client.openUrl(method, baseUri.replace(path: path));
    _headers.forEach(request.headers.set);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    return (response.statusCode, await utf8.decodeStream(response));
  }

  Future<T> _guarded<T>(Future<T> operation) async {
    try {
      return await operation.timeout(timeout);
    } on AgentUnavailableException {
      rethrow;
    } on WebSocketException {
      rethrow;
    } on TimeoutException {
      throw AgentUnavailableException(
        'El agente no respondió a tiempo',
        cause: AgentUnavailableCause.timeout,
      );
    } on HandshakeException {
      throw AgentUnavailableException(
        kFingerprintMismatchMessage,
        cause: AgentUnavailableCause.fingerprint,
      );
    } catch (_) {
      throw AgentUnavailableException(
        'No se pudo conectar con el agente',
        cause: AgentUnavailableCause.unreachable,
      );
    }
  }

  T _parsed<T>(T Function() parse) {
    try {
      return parse();
    } on TypeError {
      throw AgentUnavailableException(kUnexpectedFormatMessage);
    }
  }
}

class _WebSocketTerminalLink implements TerminalLink {
  _WebSocketTerminalLink(this._socket);

  final WebSocket _socket;

  @override
  late final Stream<String> output = _output();

  Stream<String> _output() async* {
    // Un carácter puede llegar partido entre dos mensajes: el decodificador guarda el resto.
    yield* _socket.cast<List<int>>().transform(const Utf8Decoder(allowMalformed: true));
    if (_socket.closeCode == _closedByAgent) throw TerminalClosedException();
    if (_socket.closeCode == _sessionLost) throwIfSessionError(401, {'error': _socket.closeReason});
  }

  @override
  void send(String data) => _socket.add(utf8.encode(data));

  @override
  void resize(int columns, int rows) => _socket.add(
    // Los límites que admite el agente.
    jsonEncode({'columnas': columns.clamp(2, 500), 'filas': rows.clamp(2, 300)}),
  );

  @override
  void detach() => unawaited(_socket.close());
}
