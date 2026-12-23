// ViewModel de una pestaña de terminal.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:xterm/xterm.dart';

import '../../data/repositories/terminal_repository.dart';
import 'terminal_text_filter.dart';

// Las líneas que guarda el agente por sesión.
const _maxLines = 10000;

const _maxRetryDelay = Duration(seconds: 8);

// Abrir el teclado cambia el tamaño muchas veces seguidas: solo se manda el último.
const _resizeDelay = Duration(milliseconds: 100);

/// Creando la sesión o enganchándose por primera vez, lista, recuperando el enganche o terminada.
enum TerminalSessionState { opening, ready, reconnecting, closed }

/// Conecta un `Terminal` de xterm.dart con una sesión del agente: manda lo que se teclea, escribe
/// la salida, aplica Ctrl y Alt de la fila de teclas extra y se vuelve a enganchar si se corta.
class TerminalViewModel extends ChangeNotifier {
  /// Con `id` recupera una sesión que ya existe; sin él, hay que llamar a [create].
  TerminalViewModel(this._repository, {this._id, required this.onSessionError}) {
    terminal = _newTerminal();
  }

  final TerminalRepository _repository;

  /// Trata un error de sesión del agente; devuelve `true` si lo era.
  final bool Function(Object error) onSessionError;

  /// Nombre de la macro que ejecuta, si la terminal es de una.
  String? macroLabel;

  /// Se llama si la macro termina y su terminal se cierra sola.
  VoidCallback? onMacroFinished;

  late Terminal terminal;
  String? _id;
  TerminalLink? _link;
  TerminalSessionState _state = TerminalSessionState.opening;
  final _pending = <String>[];
  int _columns = 0;
  int _rows = 0;
  Duration _retryDelay = const Duration(seconds: 1);
  Timer? _retryTimer;
  Timer? _resizeTimer;
  bool _attaching = false;
  bool _paused = false;
  bool _disposed = false;
  bool _ctrl = false;
  bool _alt = false;

  String? get id => _id;
  TerminalSessionState get state => _state;
  bool get ctrl => _ctrl;
  bool get alt => _alt;

  Terminal _newTerminal() =>
      Terminal(maxLines: _maxLines, onOutput: _onTerminalOutput, onResize: _onResize);

  /// Crea la sesión en el PC. Si la pestaña se cierra mientras tanto, la sesión también.
  Future<void> create({required bool window}) async {
    final id = await _repository.create(window: window);
    if (_disposed) {
      await _repository.close(id);
      return;
    }
    _id = id;
    unawaited(_attach());
  }

  /// Cierra la sesión en el PC.
  Future<void> closeSession() async {
    if (_id case final id?) await _repository.close(id);
  }

  /// Suelta el enganche mientras la app no está a la vista.
  void pause() {
    _paused = true;
    _retryTimer?.cancel();
    _link?.detach();
    _link = null;
    if (_state == TerminalSessionState.ready) _setState(TerminalSessionState.reconnecting);
  }

  /// Vuelve a engancharse tras [pause].
  void resume() {
    _paused = false;
    _retryDelay = const Duration(seconds: 1);
    _attach();
  }

  // Hasta que la pestaña no se ve por primera vez no se sabe su tamaño, y sin él no se engancha.
  Future<void> _attach() async {
    final id = _id;
    if (id == null || _columns == 0 || _attaching || _link != null || _paused || _disposed) return;
    _attaching = true;
    final (columns, rows) = (_columns, _rows);
    try {
      final link = await _repository.attach(id, columns: columns, rows: rows);
      if (_paused || _disposed) {
        link.detach();
        return;
      }
      _start(link);
      if ((columns, rows) != (_columns, _rows)) link.resize(_columns, _rows);
    } catch (error) {
      _onLinkLost(error);
    } finally {
      _attaching = false;
    }
  }

  void _start(TerminalLink link) {
    _link = link;
    _retryDelay = const Duration(seconds: 1);
    // El agente reenvía la pantalla con todo su historial: se empieza con una terminal limpia.
    terminal = _newTerminal()..resize(_columns, _rows);
    final withoutTitles = TitleFilter();
    Object? reason;
    link.output.listen(
      (text) {
        if (identical(_link, link)) terminal.write(withoutTitles(text));
      },
      onError: (Object error) => reason = error,
      onDone: () {
        if (!identical(_link, link)) return;
        _link = null;
        _onLinkLost(reason);
      },
    );
    _pending
      ..forEach(link.send)
      ..clear();
    _setState(TerminalSessionState.ready);
  }

  void _onLinkLost(Object? reason) {
    if (_disposed) return;
    if (reason is TerminalClosedException) {
      _setState(TerminalSessionState.closed);
      return;
    }
    if (reason != null && onSessionError(reason)) return;
    if (_state == TerminalSessionState.ready) _setState(TerminalSessionState.reconnecting);
    if (_paused) return;
    _retryTimer?.cancel();
    _retryTimer = Timer(_retryDelay, _attach);
    final next = _retryDelay * 2;
    _retryDelay = next > _maxRetryDelay ? _maxRetryDelay : next;
  }

  void _setState(TerminalSessionState state) {
    _state = state;
    notifyListeners();
  }

  void _onResize(int columns, int rows, int pixelWidth, int pixelHeight) {
    if (columns == _columns && rows == _rows) return;
    final first = _columns == 0;
    _columns = columns;
    _rows = rows;
    if (first) {
      _attach();
      return;
    }
    _resizeTimer?.cancel();
    _resizeTimer = Timer(_resizeDelay, () => _link?.resize(_columns, _rows));
  }

  /// Activa o desactiva Ctrl para la siguiente tecla.
  void toggleCtrl() {
    _ctrl = !_ctrl;
    notifyListeners();
  }

  /// Activa o desactiva Alt para la siguiente tecla.
  void toggleAlt() {
    _alt = !_alt;
    notifyListeners();
  }

  /// Envía una tecla especial (Esc, Tab, flechas).
  void pressKey(TerminalKey key) => terminal.keyInput(key);

  /// Envía [text] como si se hubiera tecleado.
  void pressText(String text) => terminal.textInput(text);

  void _onTerminalOutput(String data) {
    if (isTerminalReply(data)) return;
    var output = data;
    if (_ctrl && data.length == 1) {
      final code = data.toLowerCase().codeUnitAt(0);
      if (code >= 0x61 && code <= 0x7a) output = String.fromCharCode(code - 0x60);
    }
    if (_alt && data.length == 1) output = '\x1b$output';
    if (_ctrl || _alt) {
      _ctrl = false;
      _alt = false;
      notifyListeners();
    }
    // Lo tecleado sin conexión se descarta: ejecutarlo más tarde, a ciegas, sería peor.
    if (_state == TerminalSessionState.opening) {
      _pending.add(output);
    } else {
      _link?.send(output);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _resizeTimer?.cancel();
    _link?.detach();
    super.dispose();
  }
}
