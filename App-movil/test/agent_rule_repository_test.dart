// Tests de AgentRuleRepository contra un servidor local.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/agent_api.dart';
import 'package:sysmote/data/agent_rule_repository.dart';
import 'package:sysmote/data/models/alert_rule.dart';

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

const _json = {
  'nombre': 'Disco lleno',
  'metrica': 'disco',
  'particion': '/home',
  'operador': 'mayor',
  'umbral': 92.5,
  'duracion_seg': 120,
  'cooldown_seg': 600,
  'activa': false,
};

void main() {
  late HttpServer server;
  late AgentRuleRepository repo;
  late List<(String, Object?)> seen;

  setUp(() async {
    seen = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      seen.add(('${request.method} ${request.uri}', body.isEmpty ? null : jsonDecode(body)));
      if (request.method == 'GET') {
        request.response.write(
          jsonEncode({
            'reglas': [
              {'id': 4, ..._json},
            ],
          }),
        );
      }
      await request.response.close();
    });
    final api = _LocalApi(server.port);
    repo = AgentRuleRepository(() => api);
  });

  tearDown(() => server.close(force: true));

  test('lee las reglas', () async {
    final rule = (await repo.list()).single;

    expect((rule.id, rule.name, rule.metric), (4, 'Disco lleno', RuleMetric.disk));
    expect((rule.partition, rule.above, rule.threshold), ('/home', true, 92.5));
    expect(rule.duration, const Duration(minutes: 2));
    expect(rule.cooldown, const Duration(minutes: 10));
    expect(rule.active, isFalse);
  });

  test('crea, edita y borra con los datos que espera el agente', () async {
    const created = AlertRule(
      name: 'Frío',
      metric: RuleMetric.temperature,
      above: false,
      threshold: 5,
      duration: Duration.zero,
      cooldown: Duration(minutes: 1),
    );
    await repo.save(created);
    await repo.save((await repo.list()).single);
    await repo.delete(4);

    expect(seen[0].$1, 'POST /reglas');
    expect(seen[0].$2, {
      'nombre': 'Frío',
      'metrica': 'temperatura',
      'particion': null,
      'operador': 'menor',
      'umbral': 5,
      'duracion_seg': 0,
      'cooldown_seg': 60,
      'activa': true,
    });
    expect(seen[2].$1, 'PUT /reglas/4');
    expect(seen[2].$2, _json);
    expect(seen[3].$1, 'DELETE /reglas/4');
  });
}
