// Tests de AgentMacroRepository: lo que se pide al agente y cómo se interpreta su respuesta.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/core/theme/app_tokens.dart';
import 'package:sysmote/data/agent_api.dart';
import 'package:sysmote/data/agent_macro_repository.dart';
import 'package:sysmote/data/models/home_item.dart';
import 'package:sysmote/data/models/macro_run.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/data/repositories/auth_repository.dart';

class _LocalApi extends AgentApi {
  _LocalApi(this._port) : super(() => 't0k3n');

  final int _port;

  @override
  final client = HttpClient();

  @override
  Uri get baseUri => Uri.parse('http://127.0.0.1:$_port');

  @override
  Duration get timeout => const Duration(seconds: 2);
}

const _action = {
  'id': 1,
  'grupo_id': null,
  'nombre': 'Copia',
  'comando': 'backup',
  'icono': 'moon',
  'confirmar': true,
  'orden': 0,
};

const _run = {
  'id': 7,
  'accion_id': 1,
  'accion': 'Copia',
  'terminal_id': 'abc',
  'comando': 'backup',
  'inicio': '2026-12-23T20:00:00+00:00',
  'fin': '2026-12-23T20:00:05+00:00',
  'estado': 'error',
  'codigo_salida': 2,
};

void main() {
  late HttpServer server;
  late AgentMacroRepository repo;
  late Map<String, (int, Object?)> replies;
  late List<String> requests;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    replies = {};
    requests = [];
    server.listen((request) async {
      final route = '${request.method} ${request.uri}';
      requests.add('$route ${await utf8.decodeStream(request)}'.trim());
      final (status, body) = replies[route] ?? (204, null);
      request.response.statusCode = status;
      if (body != null) request.response.write(jsonEncode(body));
      await request.response.close();
    });
    final api = _LocalApi(server.port);
    repo = AgentMacroRepository(() => api);
  });

  tearDown(() => server.close(force: true));

  test('la cuadrícula mezcla carpetas y macros en el orden del agente', () async {
    replies['GET /grupos'] = (
      200,
      {
        'grupos': [
          {'id': 1, 'nombre': 'Web', 'color': 2, 'orden': 1},
        ],
      },
    );
    replies['GET /acciones'] = (
      200,
      {
        'acciones': [
          _action,
          {..._action, 'id': 3, 'nombre': 'B', 'grupo_id': 1, 'orden': 0},
          {..._action, 'id': 4, 'nombre': 'C', 'grupo_id': 1, 'orden': 1},
          {..._action, 'id': 2, 'nombre': 'Última', 'icono': 'nuevo', 'orden': 2},
        ],
      },
    );

    final [first as Macro, folder as Folder, last as Macro] = await repo.loadItems();

    expect((first.id, first.label, first.command), ('m1', 'Copia', 'backup'));
    expect((first.kind, first.confirm), (MacroKind.moon, true));
    expect((folder.id, folder.name, folder.color), ('f1', 'Web', kAccentColors[2]));
    expect(folder.children.map((m) => m.id), ['m3', 'm4']);
    expect((last.id, last.kind), ('m2', MacroKind.bolt));
  });

  test('crear, ordenar, borrar y ejecutar mandan lo que espera el agente', () async {
    replies['POST /acciones'] = (201, _action);
    replies['POST /acciones/1/ejecutar'] = (201, {'id': 7, 'terminal': 'abc', 'ventana': true});

    final macro = await repo.createMacro((
      label: 'Copia',
      command: 'backup',
      kind: MacroKind.moon,
      confirm: true,
    ));
    final folder = Folder(id: 'f5', name: 'x', color: kAccentColors[1], children: [macro]);
    await repo.saveLayout([folder, const Macro(id: 'm2', label: 'b', command: 'c')]);
    await repo.updateFolder('f5', name: 'Web', color: kAccentColors[1]);
    await repo.deleteFolder('f5', keepMacros: true);
    final started = await repo.run('m1', window: true, notify: true);
    await repo.clearRuns(macroId: 'm1');

    expect(started, (runId: 7, terminalId: 'abc'));
    expect(requests, [
      'POST /acciones {"nombre":"Copia","comando":"backup","icono":"moon","confirmar":true}',
      'PUT /orden {"elementos":[{"tipo":"grupo","id":5,"acciones":[1]},{"tipo":"accion","id":2}]}',
      'PUT /grupos/5 {"nombre":"Web","color":1}',
      'DELETE /grupos/5?modo=mover',
      'POST /acciones/1/ejecutar {"ventana":true,"notificar":true}',
      'DELETE /ejecuciones?accion=1',
    ]);
  });

  test('el historial y el detalle de una ejecución', () async {
    replies['GET /ejecuciones'] = (
      200,
      {
        'ejecuciones': [
          _run,
          {..._run, 'estado': 'en_curso', 'fin': null, 'codigo_salida': null},
        ],
      },
    );
    replies['GET /ejecuciones/7'] = (200, {..._run, 'salida': 'ñ'});

    final [failed, running] = await repo.runs();
    expect((failed.state, failed.exitCode, failed.output), (RunState.error, 2, null));
    expect(failed.end!.difference(failed.start), const Duration(seconds: 5));
    expect(failed.start.isUtc, isFalse);
    expect((running.state, running.end), (RunState.running, null));

    expect((await repo.loadRun(7)).output, 'ñ');
  });

  test('los errores llegan con su mensaje, y los de sesión con su excepción', () async {
    replies['DELETE /acciones/1'] = (
      404,
      {'error': 'accion_desconocida', 'mensaje': 'Ya no existe'},
    );
    await expectLater(
      repo.deleteMacro('m1'),
      throwsA(isA<AgentErrorException>().having((e) => e.message, 'message', 'Ya no existe')),
    );

    replies['GET /grupos'] = (401, {'error': 'no_autenticado', 'mensaje': 'x'});
    replies['GET /acciones'] = (401, {'error': 'no_autenticado', 'mensaje': 'x'});
    await expectLater(repo.loadItems(), throwsA(isA<NotAuthenticatedException>()));

    replies['GET /ejecuciones'] = (200, {'otra': 1});
    await expectLater(repo.runs(), throwsA(isA<AgentUnavailableException>()));
  });
}
