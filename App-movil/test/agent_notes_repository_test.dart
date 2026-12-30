// Tests de AgentNotesRepository contra un servidor local.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/agent_api.dart';
import 'package:sysmote/data/agent_notes_repository.dart';
import 'package:sysmote/data/models/note.dart';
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
  late AgentNotesRepository repo;
  late List<(String, Object?)> seen;
  late Object reply;

  setUp(() async {
    seen = [];
    reply = {
      'notas': [
        {
          'id': 4,
          'tipo': 'texto',
          'contenido': 'Ñandú\n👍',
          'origen': 'pc',
          'creado_en': '2026-12-30T18:00:00+00:00',
          'actualizado_en': '2026-12-30T19:00:00+00:00',
        },
      ],
    };
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      seen.add(('${request.method} ${request.uri}', body.isEmpty ? null : jsonDecode(body)));
      request.response.headers.contentType = ContentType.json;
      if (request.method == 'GET') request.response.write(jsonEncode(reply));
      await request.response.close();
    });
    final api = _LocalApi(server.port);
    repo = AgentNotesRepository(() => api);
  });

  tearDown(() => server.close(force: true));

  test('lee las notas, con la fecha en hora local', () async {
    final note = (await repo.list()).single;

    expect((note.id, note.content, note.origin), (4, 'Ñandú\n👍', NoteOrigin.pc));
    expect(note.createdAt, DateTime.utc(2026, 12, 30, 18).toLocal());
    expect(note.updatedAt, DateTime.utc(2026, 12, 30, 19).toLocal());
  });

  test('busca, crea, edita y borra con lo que espera el agente', () async {
    await repo.list();
    await repo.list(query: 'a&b ñ');
    await repo.create('Ñandú 👍');
    await repo.update(4, 'otra');
    await repo.delete(4);

    expect(seen[0].$1, startsWith('GET /notas'));
    expect(Uri.parse(seen[1].$1.split(' ').last).queryParameters, {'q': 'a&b ñ'});
    expect(seen[2].$1, 'POST /notas');
    expect(seen[2].$2, {'contenido': 'Ñandú 👍'});
    expect(seen[3].$1, 'PUT /notas/4');
    expect(seen[3].$2, {'contenido': 'otra'});
    expect(seen[4].$1, 'DELETE /notas/4');
  });

  test('una respuesta con otro formato no se toma por una lista vacía', () {
    reply = {'notas': null};

    expect(repo.list(), throwsA(isA<AgentUnavailableException>()));
  });
}
