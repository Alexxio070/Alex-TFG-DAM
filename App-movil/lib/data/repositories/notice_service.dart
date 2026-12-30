// Interfaz del servicio de Android que mantiene viva la app y muestra las notificaciones.

import '../models/notice.dart';

/// Notificación de que se ha perdido la sesión. Los avisos del agente empiezan en el 1.
const kSessionLostNoticeId = 0;

/// Lo que la app necesita del sistema para recibir avisos en segundo plano.
abstract class NoticeService {
  /// Pide permiso para mostrar notificaciones, si falta, y devuelve si lo hay.
  Future<bool> requestPermission();

  /// Pide que Android no corte la app para ahorrar batería, si aún la limita.
  Future<void> requestBatteryExemption();

  /// Permisos que hay ahora mismo: algunos móviles los retiran por su cuenta.
  Future<NoticePermissions> permissions();

  /// El último corte que aún no se ha contado, una sola vez, o `null`.
  Future<NoticeCut?> takeCut();

  /// Fabricante del móvil, que decide qué ayuda se muestra.
  Future<String> manufacturer();

  /// Abre el inicio automático de Xiaomi o, si no está, los ajustes de la app.
  Future<void> openAutostartSettings();
  Future<void> openAppSettings();

  /// Pone en marcha el servicio y lo revisa cada cierto tiempo, por si lo cierran.
  Future<void> start();
  Future<void> stop();

  /// Cambia el texto de la notificación fija del servicio.
  Future<void> setConnected(bool connected);

  /// Muestra una notificación; otra con el mismo [id] la sustituye.
  Future<void> show({required int id, required String title, required String message});
}
