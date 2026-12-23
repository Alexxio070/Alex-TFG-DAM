// Limpieza del texto entre xterm.dart y el shell del PC.

// Título de ventana de tmux y screen (`ESC k título ESC \`), que zsh envía en cada prompt.
final _title = RegExp('\x1bk[^\x1b\x07]*(?:\x1b\\\\|\x07)');
final _unfinishedTitle = RegExp('\x1b(?:k[^\x1b\x07]*\x1b?)?\$');

final _terminalReply = RegExp('^\x1b\\[[?>]?[\\d;]*[cnRt]\$|^\x1bP');

/// Quita de la salida los títulos de ventana: xterm.dart no conoce esa secuencia y escribiría el
/// título en pantalla. Guarda el final de cada trozo si la secuencia llega partida.
class TitleFilter {
  var _held = '';

  String call(String chunk) {
    final text = (_held + chunk).replaceAll(_title, '');
    final cut = _unfinishedTitle.firstMatch(text)?.start ?? text.length;
    _held = text.substring(cut);
    return text.substring(0, cut);
  }
}

/// Indica si [data] es una respuesta automática de xterm.dart a una consulta del programa (tipo de
/// terminal, posición del cursor…). tmux ya ha contestado: otra respuesta se escribiría en el shell.
bool isTerminalReply(String data) => _terminalReply.hasMatch(data);
