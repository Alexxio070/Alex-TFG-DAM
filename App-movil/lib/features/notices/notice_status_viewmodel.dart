// ViewModel del estado de los avisos en segundo plano: permisos que faltan y cortes.

import 'package:flutter/widgets.dart';

import '../../core/format.dart';
import '../../data/models/notice.dart';
import '../../data/repositories/notice_service.dart';
import '../settings/settings_viewmodel.dart';
import 'notice_receiver.dart';

/// Lo que se cuenta al usuario al abrir la app: un corte o, con [canAllow], un permiso que falta.
typedef NoticeWarning = ({String title, String body, bool canAllow});

/// Con «Recibir avisos» activado, comprueba al abrir la app y al volver a ella que siguen los
/// permisos y si hubo un corte.
class NoticeStatusViewModel extends ChangeNotifier {
  NoticeStatusViewModel(this._settings, this._receiver, this._service) {
    _lifecycle = AppLifecycleListener(onResume: refresh);
    refresh();
  }

  final SettingsViewModel _settings;
  final NoticeReceiver _receiver;
  final NoticeService _service;
  late final AppLifecycleListener _lifecycle;

  NoticePermissions? _permissions;
  NoticeWarning? _warning;
  bool _disposed = false;

  /// Qué pasa por el permiso que falta, o `null` si están todos.
  String? get missingPermission => switch (_permissions) {
    NoticePermissions(notifications: false) => 'Android no deja mostrar las notificaciones',
    NoticePermissions(battery: false) => 'Android puede cortar los avisos para ahorrar batería',
    _ => null,
  };

  /// Devuelve lo que haya que contar al usuario, una sola vez.
  NoticeWarning? takeWarning() {
    final warning = _warning;
    _warning = null;
    return warning;
  }

  Future<void> refresh() async {
    if (!_settings.receiveNotices || _receiver.enabling) return;
    final missingBefore = missingPermission;
    final cut = await _service.takeCut();
    _permissions = await _service.permissions();
    if (_disposed) return;
    final missing = missingPermission;
    if (cut != null) {
      _warning = (
        title: 'Los avisos se cortaron',
        body:
            'La app se cerró y no recibió avisos desde el ${formatDateTime(cut.from)} hasta el '
            '${formatDateTime(cut.to)}. Los pendientes llegan al volver a conectar.',
        canAllow: false,
      );
    } else if (missing != null && missing != missingBefore) {
      _warning = (title: 'Falta un permiso para los avisos', body: '$missing.', canAllow: true);
    }
    notifyListeners();
  }

  /// Pide el permiso que falta; si Android ya no deja pedirlo, abre los ajustes de la app.
  Future<void> askPermission() async {
    if (_permissions?.notifications ?? true) return _service.requestBatteryExemption();
    if (!await _service.requestPermission()) await _service.openAppSettings();
  }

  @override
  void dispose() {
    _disposed = true;
    _lifecycle.dispose();
    super.dispose();
  }
}
