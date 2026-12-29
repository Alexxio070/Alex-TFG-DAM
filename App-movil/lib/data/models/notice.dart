// Avisos que el agente manda al móvil.

/// Un aviso del PC, con el identificador que le da el agente.
class Notice {
  const Notice({required this.id, required this.title, required this.message});

  final int id;
  final String title;
  final String message;
}

/// Avisos que llegan juntos, del más antiguo al más reciente. [lastId] es el último que ha dado el
/// agente y sirve para pedir solo los posteriores en la siguiente conexión.
class NoticeBatch {
  const NoticeBatch({required this.lastId, required this.notices});

  final int lastId;
  final List<Notice> notices;
}
