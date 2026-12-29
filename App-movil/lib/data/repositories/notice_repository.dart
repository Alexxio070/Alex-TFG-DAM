// Interfaz de los avisos que llegan del agente.

import '../models/notice.dart';

/// Recibe los avisos del PC mientras dura la conexión.
abstract class NoticeRepository {
  /// Se conecta y da los avisos posteriores a [since] y después los nuevos; el primer lote llega
  /// siempre, aunque esté vacío. Acaba si se corta la conexión y falla con la excepción de sesión
  /// que toque si el agente ya no acepta el token.
  Stream<NoticeBatch> watch({int? since});
}
