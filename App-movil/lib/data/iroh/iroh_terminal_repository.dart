// Terminales del agente por un túnel iroh, sobre la conexión compartida.

import 'dart:io';

import '../agent_terminal_repository.dart';
import 'iroh_connection.dart';

/// Habla con las terminales del agente por iroh: el mismo cliente HTTP y WebSocket que por la red
/// local, con un *stream* de iroh en lugar de cada conexión TCP.
class IrohTerminalRepository extends AgentTerminalRepository {
  IrohTerminalRepository(IrohConnection connection, super.token)
    : client = HttpClient()
        ..idleTimeout = Duration.zero
        ..connectionFactory = ((_, _, _) async =>
            ConnectionTask.fromSocket(connection.openSocket(), () {}));

  @override
  final HttpClient client;

  @override
  Uri get baseUri => Uri.parse('http://sysmote');

  // Hasta 5 s para conectar y 3 s para responder, como el resto de peticiones por iroh.
  @override
  Duration get timeout => const Duration(seconds: 8);
}
