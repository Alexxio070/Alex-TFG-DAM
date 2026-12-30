// Reglas de alerta del agente, según doc/agente/notificaciones.md.

import 'agent_api.dart';
import 'models/alert_rule.dart';
import 'repositories/rule_repository.dart';

const _metrics = {
  'cpu': RuleMetric.cpu,
  'ram': RuleMetric.ram,
  'temperatura': RuleMetric.temperature,
  'disco': RuleMetric.disk,
};

/// Usa las rutas de `/reglas` por la conexión elegida en Ajustes.
class AgentRuleRepository implements RuleRepository {
  AgentRuleRepository(this._api);

  final AgentApi Function() _api;

  @override
  Future<List<AlertRule>> list() async {
    final body = await _api().request('GET', '/reglas');
    return parseReply(() => [for (final rule in (body as Map)['reglas'] as List) _rule(rule)]);
  }

  @override
  Future<void> save(AlertRule rule) => rule.id == null
      ? _api().request('POST', '/reglas', body: _body(rule))
      : _api().request('PUT', '/reglas/${rule.id}', body: _body(rule));

  @override
  Future<void> delete(int id) => _api().request('DELETE', '/reglas/$id');

  AlertRule _rule(Map<Object?, Object?> json) => AlertRule(
    id: json['id'] as int,
    name: json['nombre'] as String,
    metric: _metrics[json['metrica']]!,
    partition: json['particion'] as String?,
    above: json['operador'] == 'mayor',
    threshold: (json['umbral'] as num).toDouble(),
    duration: Duration(seconds: json['duracion_seg'] as int),
    cooldown: Duration(seconds: json['cooldown_seg'] as int),
    active: json['activa'] as bool,
  );

  Map<String, Object?> _body(AlertRule rule) => {
    'nombre': rule.name,
    'metrica': _metrics.entries.firstWhere((entry) => entry.value == rule.metric).key,
    'particion': rule.partition,
    'operador': rule.above ? 'mayor' : 'menor',
    'umbral': rule.threshold,
    'duracion_seg': rule.duration.inSeconds,
    'cooldown_seg': rule.cooldown.inSeconds,
    'activa': rule.active,
  };
}
