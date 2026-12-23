// Tests de la limpieza del texto entre xterm.dart y el shell del PC.

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/features/terminal/terminal_text_filter.dart';

void main() {
  test('quita los títulos de zsh, también si llegan partidos por cualquier sitio', () {
    const text = 'antes\x1bk..nal/App-movil\x1b\\\x1b[32mprompt\x1b[0m';

    for (var cut = 0; cut <= text.length; cut++) {
      final filter = TitleFilter();
      final result = filter(text.substring(0, cut)) + filter(text.substring(cut));
      expect(result, 'antes\x1b[32mprompt\x1b[0m', reason: 'partido en $cut');
    }
  });

  test('las respuestas automáticas se reconocen y las teclas no', () {
    for (final reply in [
      '\x1b[?1;2c',
      '\x1b[>0;0;0c',
      '\x1b[0n',
      '\x1b[12;40R',
      '\x1bP!|00\x1b\\',
    ]) {
      expect(isTerminalReply(reply), isTrue, reason: reply.substring(1));
    }
    for (final key in ['c', 'n', '\x1b', '\x1b[A', '\x1bOA', '\x1b[3~', '\x1b[200~c\x1b[201~']) {
      expect(isTerminalReply(key), isFalse, reason: key);
    }
  });
}
