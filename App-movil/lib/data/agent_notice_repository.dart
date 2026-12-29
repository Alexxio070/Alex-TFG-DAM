// Avisos del agente por su WebSocket de eventos, según doc/agente/notificaciones.md.

import 'dart:convert';
import 'dart:io';

import 'agent_api.dart';
import 'models/notice.dart';
import 'repositories/agent_exceptions.dart';
import 'repositories/notice_repository.dart';

// Más espaciado que en la terminal, para gastar menos batería.
const _pingInterval = Duration(seconds: 30);

/// Escucha `/ws/events` por la conexión elegida en Ajustes en el momento de conectar.
class AgentNoticeRepository implements NoticeRepository {
  AgentNoticeRepository(this._api);

  final AgentApi Function() _api;

  @override
  Stream<NoticeBatch> watch({int? since}) async* {
    final api = _api();
    final WebSocket socket;
    try {
      socket = await api.openWebSocket(
        '/ws/events',
        query: since == null ? null : {'desde': '$since'},
      );
    } on WebSocketException catch (error) {
      if (error.httpStatusCode == HttpStatus.unauthorized) {
        // El error del WebSocket no trae el cuerpo del 401; otra petición sí dice el motivo.
        await api.request('GET', '/sesion');
      }
      throw AgentUnavailableException(kUnexpectedFormatMessage);
    }
    socket.pingInterval = _pingInterval;
    try {
      await for (final message in socket) {
        yield _parse(message as String);
      }
      if (socket.closeCode == kSessionLostCode) {
        throwIfSessionError(HttpStatus.unauthorized, {'error': socket.closeReason});
      }
    } finally {
      socket.close().ignore();
    }
  }

  NoticeBatch _parse(String message) {
    final json = jsonDecode(message);
    return parseReply(
      () => NoticeBatch(
        lastId: (json as Map)['ultimo'] as int,
        notices: [
          for (final notice in json['notificaciones'] as List)
            Notice(
              id: notice['id'] as int,
              title: notice['titulo'] as String,
              message: notice['mensaje'] as String,
            ),
        ],
      ),
    );
  }
}
