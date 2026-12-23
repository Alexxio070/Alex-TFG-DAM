// Terminales del agente: rutas de `/terminales` y WebSocket del enganche, según
// doc/terminal/02-implementacion.md.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'agent_api.dart';
import 'repositories/agent_exceptions.dart';
import 'repositories/auth_repository.dart';
import 'repositories/terminal_repository.dart';

const _closedByAgent = 4000;
const _sessionLost = 4001;

// Sin respuesta en este tiempo, la conexión se da por perdida y la app se vuelve a enganchar.
const _pingInterval = Duration(seconds: 10);

/// Habla con las rutas de terminal del agente. La conexión se elige en cada llamada: al cambiarla
/// en Ajustes, los enganches abiertos siguen por donde estaban.
class AgentTerminalRepository implements TerminalRepository {
  AgentTerminalRepository(this._api);

  final AgentApi Function() _api;

  @override
  Future<String> create({required bool window}) async {
    final body = await _api().request('POST', '/terminales', body: {'ventana': window});
    return parseReply(() => (body as Map)['id'] as String);
  }

  @override
  Future<List<String>> list() async {
    final body = await _api().request('GET', '/terminales');
    return parseReply(
      () => [for (final terminal in (body as Map)['terminales'] as List) terminal['id'] as String],
    );
  }

  @override
  Future<void> close(String id) async {
    try {
      await _api().request('DELETE', '/terminales/$id');
    } on AgentErrorException catch (error) {
      if (error.code != 'terminal_desconocida') rethrow;
    }
  }

  @override
  Future<TerminalLink> attach(String id, {required int columns, required int rows}) async {
    final api = _api();
    final uri = api.baseUri.replace(
      scheme: api.baseUri.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws/terminal/$id',
    );
    final connecting = WebSocket.connect('$uri', headers: api.headers, customClient: api.client);
    try {
      final socket = await api.guarded(connecting);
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
