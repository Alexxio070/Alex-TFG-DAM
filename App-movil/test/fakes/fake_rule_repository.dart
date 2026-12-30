// Reglas de alerta en memoria para los tests.

import 'package:sysmote/data/models/alert_rule.dart';
import 'package:sysmote/data/repositories/rule_repository.dart';

class FakeRuleRepository implements RuleRepository {
  FakeRuleRepository([this.rules = const []]);

  List<AlertRule> rules;

  /// Si no es `null`, todas las peticiones fallan con ese error.
  Object? error;

  void _check() {
    if (error case final error?) throw error;
  }

  @override
  Future<List<AlertRule>> list() async {
    _check();
    return rules;
  }

  @override
  Future<void> save(AlertRule rule) async {
    _check();
    rules = rule.id == null
        ? [...rules, rule]
        : [for (final other in rules) other.id == rule.id ? rule : other];
  }

  @override
  Future<void> delete(int id) async {
    _check();
    rules = [
      for (final rule in rules)
        if (rule.id != id) rule,
    ];
  }
}
