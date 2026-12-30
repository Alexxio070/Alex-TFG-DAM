// Dirección nueva del PC emparejado cuando cambia de IP en la red local.

import '../../data/repositories/agent_finder.dart';
import '../settings/settings_viewmodel.dart';

const _minInterval = Duration(seconds: 30);

// Cualquiera puede anunciarse: no se prueban más direcciones que estas en cada búsqueda.
const _maxCandidates = 8;

/// Busca en la red local el PC emparejado y guarda su dirección nueva, solo si allí responde el
/// certificado de la huella guardada.
class AgentLocator {
  AgentLocator(this._finder, this._settings, {this._now = DateTime.now});

  final AgentFinder _finder;
  final SettingsViewModel _settings;
  final DateTime Function() _now;
  DateTime? _lastSearch;

  /// Devuelve si ha cambiado la dirección. Solo busca en modo local, con un PC emparejado y si han
  /// pasado 30 segundos desde la última vez.
  Future<bool> relocate() async {
    if (_settings.connectionMode != ConnectionMode.local || !_settings.paired) return false;
    final now = _now();
    if (_lastSearch case final last? when now.difference(last) < _minInterval) return false;
    _lastSearch = now;

    final address = _settings.agentAddress;
    final fingerprint = _settings.fingerprint;
    final found = await _finder.search();
    for (final candidate in found.where((a) => a != address).take(_maxCandidates)) {
      if (!await _finder.isAgent(candidate, fingerprint)) continue;
      return _settings.moveAgent(from: address, fingerprint: fingerprint, to: candidate);
    }
    return false;
  }
}
