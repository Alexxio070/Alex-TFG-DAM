// ViewModel de Ajustes: valores actuales y guardado en el móvil.

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../data/models/pairing_data.dart';
import '../../data/models/settings.dart';
import '../../data/repositories/settings_repository.dart';

export '../../data/models/settings.dart';

/// Carga los ajustes guardados al arrancar y guarda cada cambio. Lo comparten todas las pantallas.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel(this._repository) {
    _load();
  }

  final SettingsRepository _repository;

  bool _ready = false;
  bool _dark = false;
  Color _accent = kAccentColors.first;
  TempUnit _tempUnit = TempUnit.celsius;
  StorageUnit _storageUnit = StorageUnit.gb;
  int _termFont = 13;
  bool _termWindow = false;
  bool _notifyOnFinish = false;
  bool _receiveNotices = false;
  int? _lastNoticeId;
  ConnectionMode _connectionMode = ConnectionMode.local;
  String _agentAddress = kDefaultAgentAddress;
  String _fingerprint = '';
  String _irohId = '';
  bool _paired = false;

  bool get ready => _ready;
  bool get dark => _dark;
  Color get accent => _accent;
  TempUnit get tempUnit => _tempUnit;
  StorageUnit get storageUnit => _storageUnit;
  int get termFont => _termFont;
  bool get termWindow => _termWindow;
  bool get notifyOnFinish => _notifyOnFinish;
  bool get receiveNotices => _receiveNotices;
  int? get lastNoticeId => _lastNoticeId;
  ConnectionMode get connectionMode => _connectionMode;
  String get agentAddress => _agentAddress;
  String get fingerprint => _fingerprint;
  String get irohId => _irohId;
  bool get paired => _paired;

  Future<void> _load() async {
    try {
      final saved = await _repository.load();
      if (saved != null) {
        _dark = saved.dark;
        _accent = saved.accent;
        _tempUnit = saved.tempUnit;
        _storageUnit = saved.storageUnit;
        _termFont = saved.termFont;
        _termWindow = saved.termWindow;
        _notifyOnFinish = saved.notifyOnFinish;
        _receiveNotices = saved.receiveNotices;
        _lastNoticeId = saved.lastNoticeId;
        _connectionMode = saved.connectionMode;
        _agentAddress = saved.agentAddress;
        _fingerprint = saved.fingerprint;
        _irohId = saved.irohId;
        _paired = saved.paired;
      }
    } catch (_) {
      // Ajustes guardados corruptos (p. ej. un índice de enum fuera de
      // rango): se sigue con los valores por defecto en vez de quedarse
      // en la pantalla de carga para siempre.
    }
    _ready = true;
    notifyListeners();
  }

  Future<void> setDark(bool value) => _update(() => _dark = value);
  Future<void> setAccent(Color value) => _update(() => _accent = value);
  Future<void> setTempUnit(TempUnit value) => _update(() => _tempUnit = value);
  Future<void> setStorageUnit(StorageUnit value) => _update(() => _storageUnit = value);
  Future<void> setTermFont(int value) => _update(() => _termFont = value.clamp(10, 22));
  Future<void> setTermWindow(bool value) => _update(() => _termWindow = value);
  Future<void> setNotifyOnFinish(bool value) => _update(() => _notifyOnFinish = value);
  Future<void> setReceiveNotices(bool value) => _update(() => _receiveNotices = value);
  Future<void> setLastNoticeId(int? value) => _update(() => _lastNoticeId = value);
  Future<void> setConnectionMode(ConnectionMode value) => _update(() => _connectionMode = value);
  Future<void> setPaired(bool value) => _update(() => _paired = value);

  // Cambiar la dirección, la huella o el identificador deja de dar por emparejado al agente.
  Future<void> setAgentAddress(String value) => _update(() {
    if (value != _agentAddress) _paired = false;
    _agentAddress = value;
  });
  Future<void> setFingerprint(String value) => _update(() {
    if (value != _fingerprint) _paired = false;
    _fingerprint = value;
  });
  Future<void> setIrohId(String value) => _update(() {
    if (value != _irohId) _paired = false;
    _irohId = value;
  });

  /// Si [data] es del PC guardado: solo puede cambiar su dirección. El identificador iroh también
  /// cuenta, porque por iroh no se comprueba la huella.
  bool isCurrentAgent(PairingData data) =>
      data.fingerprint == _fingerprint.toLowerCase() &&
      (data.irohId ?? '') == _irohId.toLowerCase();

  /// Guarda de una vez la conexión de un QR. Si es de otro PC, deja de estar emparejada y olvida el
  /// último aviso recibido.
  Future<void> setAgent(PairingData data, ConnectionMode mode) => _update(() {
    if (!isCurrentAgent(data)) {
      _paired = false;
      _lastNoticeId = null;
    }
    _connectionMode = mode;
    _agentAddress = data.address;
    _fingerprint = data.fingerprint;
    _irohId = data.irohId ?? '';
  });

  /// Cambia solo la dirección del PC emparejado, que sigue siendo el mismo. No hace nada si, mientras
  /// se buscaba, ha cambiado la conexión que había.
  Future<bool> moveAgent({
    required String from,
    required String fingerprint,
    required String to,
  }) async {
    if (!_paired ||
        _connectionMode != ConnectionMode.local ||
        _agentAddress != from ||
        _fingerprint != fingerprint) {
      return false;
    }
    await _update(() => _agentAddress = to);
    return true;
  }

  Future<void> _update(VoidCallback change) async {
    change();
    notifyListeners();
    // Se espera a que termine de escribirse en disco: si se cierra la app
    // justo después de guardar, el cambio no debe perderse.
    await _repository.save(
      SettingsData(
        dark: _dark,
        accent: _accent,
        tempUnit: _tempUnit,
        storageUnit: _storageUnit,
        termFont: _termFont,
        termWindow: _termWindow,
        notifyOnFinish: _notifyOnFinish,
        receiveNotices: _receiveNotices,
        lastNoticeId: _lastNoticeId,
        connectionMode: _connectionMode,
        agentAddress: _agentAddress,
        fingerprint: _fingerprint,
        irohId: _irohId,
        paired: _paired,
      ),
    );
  }
}
