// Interfaz de los avisos del agente: los que llegan y su historial.

import '../models/notice.dart';

/// Recibe los avisos del PC mientras dura la conexión y gestiona los guardados.
abstract class NoticeRepository {
  /// Se conecta y da los avisos posteriores a [since] y después los nuevos; el primer lote llega
  /// siempre, aunque esté vacío. Acaba si se corta la conexión y falla con la excepción de sesión
  /// que toque si el agente ya no acepta el token.
  Stream<NoticeBatch> watch({int? since});

  /// Los últimos avisos que cumplen todos los filtros, con el más reciente primero.
  Future<List<Notice>> list({NoticeOrigin? origin, bool unreadOnly = false, String query = ''});

  Future<void> setRead(int id, {required bool read});
  Future<void> delete(int id);

  /// Borra todo el historial.
  Future<void> clear();
}
