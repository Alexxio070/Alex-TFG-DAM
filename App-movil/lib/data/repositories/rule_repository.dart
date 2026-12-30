// Interfaz de las reglas de alerta del agente.

import '../models/alert_rule.dart';

abstract class RuleRepository {
  Future<List<AlertRule>> list();

  /// Crea la regla o, si ya tiene id, sustituye sus datos.
  Future<void> save(AlertRule rule);
  Future<void> delete(int id);
}
