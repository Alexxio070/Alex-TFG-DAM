// Interfaz de las terminales remotas: las sesiones son del agente y siguen aunque la app se cierre.

/// Crea, lista y cierra las sesiones de terminal del agente, y se engancha a ellas.
abstract class TerminalRepository {
  /// Abre una sesión en el PC, con una ventana conectada a ella si [window], y devuelve su
  /// identificador.
  Future<String> create({required bool window});

  /// Identificadores de las sesiones abiertas, de la más antigua a la más nueva.
  Future<List<String>> list();

  /// Cierra la sesión y lo que se ejecute en ella. Si ya no existe, no hace nada.
  Future<void> close(String id);

  /// Se engancha a la sesión con ese tamaño. Lanza [TerminalClosedException] si ya no existe.
  Future<TerminalLink> attach(String id, {required int columns, required int rows});
}

/// Un enganche a una sesión: soltarlo o perderlo no la cierra.
abstract class TerminalLink {
  /// La pantalla con su historial y después la salida en vivo. Acaba si se corta la conexión; si
  /// la sesión ha terminado, antes da [TerminalClosedException], y si el agente ya no acepta el
  /// token, la excepción de sesión que toque.
  Stream<String> get output;

  void send(String data);
  void resize(int columns, int rows);
  void detach();
}

/// La sesión de terminal ya no existe en el PC.
class TerminalClosedException implements Exception {}
