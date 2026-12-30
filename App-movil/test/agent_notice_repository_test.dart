// Tests de AgentNoticeRepository: el WebSocket de verdad contra un servidor local.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/agent_api.dart';
import 'package:sysmote/data/agent_notice_repository.dart';
import 'package:sysmote/data/models/notice.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';

class _LocalApi extends AgentApi {
  _LocalApi(this._port) : super(() => 't0k3n');

  final int _port;

  @override
  final client = HttpClient();
  @override
  Uri get baseUri => Uri(scheme: 'http', host: '127.0.0.1', port: _port);
  @override
  Duration get timeout => const Duration(seconds: 2);
}

void main() {
  late HttpServer server;
  late AgentNoticeRepository repo;
  late FutureOr<void> Function(HttpRequest request) handle;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) => handle(request));
    final api = _LocalApi(server.port);
    repo = AgentNoticeRepository(() => api);
  });

  tearDown(() => server.close(force: true));

  test('manda el token y desde qué aviso, y entrega los avisos', () async {
    late String seen;
    handle = (request) async {
      seen = '${request.uri} ${request.headers.value('authorization')}';
      final socket = await WebSocketTransformer.upgrade(request);
      socket.add(
        jsonEncode({
          'ultimo': 9,
          'notificaciones': [
            {
              'id': 9,
              'origen': 'manual',
              'titulo': 'pc',
              'mensaje': 'Hecho',
              'fecha': '2026-12-30T10:00:00+00:00',
              'leida': false,
            },
          ],
        }),
      );
      await socket.close();
    };

    final batch = await repo.watch(since: 8).single;

    expect(seen, '/ws/events?desde=8 Bearer t0k3n');
    expect(batch.lastId, 9);
    expect((batch.notices.single.id, batch.notices.single.title), (9, 'pc'));
    expect(batch.notices.single.message, 'Hecho');
  });

  test('la primera vez no pide avisos anteriores', () async {
    late Uri seen;
    handle = (request) async {
      seen = request.uri;
      await (await WebSocketTransformer.upgrade(request)).close();
    };

    await repo.watch().drain<void>();

    expect(seen.toString(), '/ws/events');
  });

  test('el cierre 4001 da la excepción de sesión y cualquier otro solo acaba', () async {
    Stream<NoticeBatch> closedWith(int code, String reason) {
      handle = (request) async => (await WebSocketTransformer.upgrade(request)).close(code, reason);
      return repo.watch();
    }

    await expectLater(closedWith(4001, 'desemparejado'), emitsError(isA<UnpairedException>()));
    await expectLater(
      closedWith(4001, 'sesion_caducada'),
      emitsError(isA<SessionExpiredException>()),
    );
    await expectLater(closedWith(1001, ''), emitsDone);
  });

  test('un 401 al conectar averigua el motivo', () async {
    handle = (request) async {
      request.response.statusCode = 401;
      if (request.uri.path == '/sesion') {
        request.response.write(jsonEncode({'error': 'sesion_caducada', 'mensaje': 'x'}));
      }
      await request.response.close();
    };

    await expectLater(repo.watch(), emitsError(isA<SessionExpiredException>()));
  });

  test('un mensaje ilegible o un agente apagado son fallos de conexión', () async {
    handle = (request) async => (await WebSocketTransformer.upgrade(request)).add('{"otro": 1}');
    await expectLater(repo.watch(), emitsError(isA<AgentUnavailableException>()));

    await server.close(force: true);
    await expectLater(repo.watch(), emitsError(isA<AgentUnavailableException>()));
  });

  test('el historial manda los filtros y lee los avisos', () async {
    final seen = <String>[];
    handle = (request) async {
      seen.add('${request.uri}');
      request.response.write(
        jsonEncode({
          'notificaciones': [
            {
              'id': 3,
              'origen': 'accion',
              'titulo': 'Compilar',
              'mensaje': 'Ha terminado bien',
              'fecha': '2026-12-30T10:00:00+00:00',
              'leida': true,
            },
          ],
        }),
      );
      await request.response.close();
    };

    final notice = (await repo.list()).single;
    await repo.list(origin: NoticeOrigin.macro, unreadOnly: true, query: 'a&b');

    expect((notice.id, notice.origin, notice.read), (3, NoticeOrigin.macro, true));
    expect(notice.date, DateTime.utc(2026, 12, 30, 10).toLocal());
    expect(seen.map(Uri.parse).map((uri) => uri.queryParameters), [
      <String, String>{},
      {'origen': 'accion', 'leida': 'false', 'q': 'a&b'},
    ]);
  });

  test('marcar, borrar y vaciar usan su ruta', () async {
    final seen = <String>[];
    handle = (request) async {
      seen.add('${request.method} ${request.uri.path} ${await utf8.decodeStream(request)}'.trim());
      await request.response.close();
    };

    await repo.setRead(3, read: true);
    await repo.delete(3);
    await repo.clear();

    expect(seen, [
      'PATCH /notificaciones/3 {"leida":true}',
      'DELETE /notificaciones/3',
      'DELETE /notificaciones',
    ]);
  });

  test('dejar de escuchar cierra la conexión', () async {
    final closed = Completer<void>();
    handle = (request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.add('{"ultimo": 0, "notificaciones": []}');
      socket.listen((_) {}, onDone: closed.complete);
    };
    final batches = StreamIterator(repo.watch());
    await batches.moveNext();

    unawaited(batches.cancel());

    await closed.future.timeout(const Duration(seconds: 2));
  });
}
