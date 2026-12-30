// Avisos que el agente manda al móvil.

/// Qué creó un aviso: `sysmote notify`, una regla de alerta o una macro.
enum NoticeOrigin {
  manual('PC'),
  rule('Reglas'),
  macro('Macros');

  const NoticeOrigin(this.label);
  final String label;
}

/// Un aviso del PC, con el identificador que le da el agente.
class Notice {
  const Notice({
    required this.id,
    required this.origin,
    required this.title,
    required this.message,
    required this.date,
    required this.read,
  });

  final int id;
  final NoticeOrigin origin;
  final String title;
  final String message;
  final DateTime date;
  final bool read;
}

/// Rato en que la app dejó de recibir avisos porque la cerraron sin que el usuario lo pidiera.
class NoticeCut {
  const NoticeCut({required this.from, required this.to});

  final DateTime from;
  final DateTime to;
}

/// Lo que el usuario ha permitido y hace falta para recibir avisos en segundo plano.
class NoticePermissions {
  const NoticePermissions({required this.notifications, required this.battery});

  /// Mostrar notificaciones.
  final bool notifications;

  /// No limitar la app para ahorrar batería.
  final bool battery;
}

/// Avisos que llegan juntos, del más antiguo al más reciente. [lastId] es el último que ha dado el
/// agente y sirve para pedir solo los posteriores en la siguiente conexión.
class NoticeBatch {
  const NoticeBatch({required this.lastId, required this.notices});

  final int lastId;
  final List<Notice> notices;
}
