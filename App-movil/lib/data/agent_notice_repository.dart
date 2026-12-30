// Avisos del agente: el WebSocket de eventos y el historial, según doc/agente/notificaciones.md.

import 'dart:convert';
import 'dart:io';

import 'agent_api.dart';
import 'models/notice.dart';
import 'repositories/agent_exceptions.dart';
import 'repositories/notice_repository.dart';

// Más espaciado que en la terminal, para gastar menos batería.
const _pingInterval = Duration(seconds: 30);

const _origins = {
  'manual': NoticeOrigin.manual,
  'regla': NoticeOrigin.rule,
  'accion': NoticeOrigin.macro,
};

/// Escucha `/ws/events` y usa las rutas de `/notificaciones` por la conexión elegida en Ajustes.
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
      () => NoticeBatch(lastId: (json as Map)['ultimo'] as int, notices: _notices(json)),
    );
  }

  @override
  Future<List<Notice>> list({
    NoticeOrigin? origin,
    bool unreadOnly = false,
    String query = '',
  }) async {
    final body = await _api().request(
      'GET',
      '/notificaciones',
      query: {
        if (origin != null)
          'origen': _origins.entries.firstWhere((entry) => entry.value == origin).key,
        if (unreadOnly) 'leida': 'false',
        if (query.isNotEmpty) 'q': query,
      },
    );
    return parseReply(() => _notices(body as Map));
  }

  @override
  Future<void> setRead(int id, {required bool read}) =>
      _api().request('PATCH', '/notificaciones/$id', body: {'leida': read});

  @override
  Future<void> delete(int id) => _api().request('DELETE', '/notificaciones/$id');

  @override
  Future<void> clear() => _api().request('DELETE', '/notificaciones');
}

List<Notice> _notices(Map<Object?, Object?> json) => [
  for (final notice in json['notificaciones'] as List)
    Notice(
      id: notice['id'] as int,
      origin: _origins[notice['origen']]!,
      title: notice['titulo'] as String,
      message: notice['mensaje'] as String,
      date: DateTime.parse(notice['fecha'] as String).toLocal(),
      read: notice['leida'] as bool,
    ),
];
