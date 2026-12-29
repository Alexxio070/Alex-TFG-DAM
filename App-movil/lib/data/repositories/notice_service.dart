// Interfaz del servicio de Android que mantiene viva la app y muestra las notificaciones.

/// Notificación de que se ha perdido la sesión. Los avisos del agente empiezan en el 1.
const kSessionLostNoticeId = 0;

/// Lo que la app necesita del sistema para recibir avisos en segundo plano.
abstract class NoticeService {
  /// Pide permiso para mostrar notificaciones, si falta, y devuelve si lo hay.
  Future<bool> requestPermission();

  /// Pide que Android no corte la app para ahorrar batería, si aún la limita.
  Future<void> requestBatteryExemption();

  Future<void> start();
  Future<void> stop();

  /// Cambia el texto de la notificación fija del servicio.
  Future<void> setConnected(bool connected);

  /// Muestra una notificación; otra con el mismo [id] la sustituye.
  Future<void> show({required int id, required String title, required String message});
}
