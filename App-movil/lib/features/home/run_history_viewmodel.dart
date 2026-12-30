// ViewModel del historial de ejecuciones.

import 'package:flutter/foundation.dart';

import '../../data/models/macro_run.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/macro_repository.dart';
import '../auth/auth_viewmodel.dart';

/// Carga y borra las ejecuciones de una macro ([macroId]) o de todas.
class RunHistoryViewModel extends ChangeNotifier {
  RunHistoryViewModel(this._repository, this._auth, {this.macroId}) {
    load();
  }

  final MacroRepository _repository;
  final AuthViewModel _auth;
  final String? macroId;

  List<MacroRun>? _runs;
  String? _error;
  bool _disposed = false;

  /// `null` hasta que se reciben.
  List<MacroRun>? get runs => _runs;
  String? get error => _error;

  Future<void> load() => _try(() async {});

  /// Borra todas las ejecuciones que se muestran.
  Future<void> clear() => _try(() => _repository.clearRuns(macroId: macroId));

  Future<void> delete(int id) => _try(() => _repository.deleteRun(id));

  /// Pide una ejecución con su salida.
  Future<MacroRun> loadRun(int id) => _repository.loadRun(id);

  // Hace el cambio y vuelve a pedir la lista.
  Future<void> _try(Future<void> Function() change) async {
    try {
      await change();
      _runs = await _repository.runs(macroId: macroId);
      _error = null;
    } catch (error) {
      if (_auth.handleSessionError(error)) return;
      _error = agentErrorText(error);
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
