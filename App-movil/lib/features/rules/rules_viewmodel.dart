// ViewModel de las reglas de alerta: lista, cambios y particiones que se pueden vigilar.

import 'package:flutter/foundation.dart';

import '../../data/models/alert_rule.dart';
import '../../data/models/metrics.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/metrics_repository.dart';
import '../../data/repositories/rule_repository.dart';
import '../auth/auth_viewmodel.dart';

/// Carga las reglas guardadas en el PC y vuelve a pedirlas tras cada cambio.
class RulesViewModel extends ChangeNotifier {
  RulesViewModel(this._repository, this._metrics, this._auth) {
    load();
  }

  final RuleRepository _repository;
  final MetricsRepository _metrics;
  final AuthViewModel _auth;

  List<AlertRule>? _rules;
  String? _error;
  bool _disposed = false;

  /// `null` hasta que se reciben.
  List<AlertRule>? get rules => _rules;
  String? get error => _error;

  Future<void> load() async {
    try {
      _rules = await _repository.list();
      _error = null;
    } catch (error) {
      if (_auth.handleSessionError(error)) return;
      _error = agentErrorText(error);
    }
    if (!_disposed) notifyListeners();
  }

  /// Activa o desactiva [rule].
  Future<void> setActive(AlertRule rule, bool active) async {
    try {
      await save(rule.withActive(active));
    } catch (error) {
      _error = agentErrorText(error);
      if (!_disposed) notifyListeners();
    }
  }

  /// Crea o edita [rule]. Lanza el error si el agente no la acepta.
  Future<void> save(AlertRule rule) => _change(() => _repository.save(rule));

  /// Borra la regla [id]. Lanza el error si no se puede.
  Future<void> delete(int id) => _change(() => _repository.delete(id));

  Future<List<Partition>> loadPartitions() async => (await _metrics.loadInfo()).partitions;

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (error) {
      _auth.handleSessionError(error);
      rethrow;
    }
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
