// ViewModel de las pestañas de la terminal.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../data/repositories/agent_exceptions.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/terminal_repository.dart';
import '../auth/auth_viewmodel.dart';
import 'terminal_viewmodel.dart';

/// Máximo de pestañas abiertas a la vez, el mismo que admite el agente.
const kMaxTerminalTabs = 6;

const _noticeDuration = Duration(seconds: 4);

/// Lista de pestañas, una por sesión del agente. Las suelta con la app en segundo plano y al perder
/// la sesión de usuario; las terminales siguen en el PC.
class TerminalTabsViewModel extends ChangeNotifier {
  TerminalTabsViewModel(this._repository, this._auth, {required this.openWindow}) {
    _auth.addListener(_onAuthChanged);
    _lifecycle = AppLifecycleListener(onPause: _pause, onResume: _resume);
  }

  final TerminalRepository _repository;
  final AuthViewModel _auth;

  /// Indica si las terminales nuevas abren también una ventana en el PC.
  final bool Function() openWindow;

  late final AppLifecycleListener _lifecycle;
  final List<TerminalViewModel> _tabs = [];
  int _activeIndex = 0;
  bool _restored = false;
  bool _restoring = false;
  String? _notice;
  Timer? _noticeTimer;

  List<TerminalViewModel> get tabs => _tabs;
  int get activeIndex => _activeIndex;
  TerminalViewModel get active => _tabs[_activeIndex];
  bool get isFull => _tabs.length >= kMaxTerminalTabs;

  /// Se están pidiendo al agente las terminales que ya estaban abiertas.
  bool get restoring => _restoring;

  /// Aviso que se muestra unos segundos.
  String? get notice => _notice;

  /// Recupera las terminales abiertas en el PC, una vez por sesión de usuario. Si el agente no
  /// responde no avisa: se vuelve a intentar al abrir una terminal.
  Future<void> restore() => _restore(onError: (_) {});

  /// Abre la primera terminal o, si no se habían podido recuperar las que ya había, esas.
  Future<void> openFirst() async {
    if (_restoring) return;
    await _restore(onError: _showError);
    if (_restored && _tabs.isEmpty) addTab();
  }

  Future<void> _restore({required void Function(Object error) onError}) async {
    if (_restored || _restoring) return;
    final token = _auth.token;
    _restoring = true;
    notifyListeners();
    try {
      final ids = await _repository.list();
      if (token != _auth.token) return;
      _restored = true;
      for (final id in ids) {
        if (_tabs.any((tab) => tab.id == id)) continue;
        _add(TerminalViewModel(_repository, id: id, onSessionError: _auth.handleSessionError));
      }
    } catch (error) {
      if (!_auth.handleSessionError(error)) onError(error);
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  /// Muestra la pestaña de una macro que se acaba de ejecutar en la sesión [id].
  /// [onFinished] se llama si la terminal se cierra sola.
  Future<void> openMacro(String id, String label, {VoidCallback? onFinished}) async {
    await restore();
    if (!_tabs.any((tab) => tab.id == id)) {
      _add(TerminalViewModel(_repository, id: id, onSessionError: _auth.handleSessionError));
    }
    _activeIndex = _tabs.indexWhere((tab) => tab.id == id);
    active
      ..macroLabel = label
      ..onMacroFinished = onFinished;
    notifyListeners();
  }

  /// Abre una pestaña nueva ya creando la sesión, o avisa si no caben más.
  Future<void> addTab() async {
    if (isFull) {
      _showNotice('No caben más pestañas');
      return;
    }
    final vm = TerminalViewModel(_repository, onSessionError: _auth.handleSessionError);
    _add(vm);
    _activeIndex = _tabs.length - 1;
    notifyListeners();
    try {
      await vm.create(window: openWindow());
    } catch (error) {
      if (!_discard(vm)) return;
      if (!_auth.handleSessionError(error)) _showError(error);
    }
  }

  void _add(TerminalViewModel vm) {
    vm.addListener(() => _onTabChanged(vm));
    _tabs.add(vm);
  }

  // Si la sesión de una pestaña termina (exit, Ctrl+D o la ventana del PC), la pestaña se cierra
  // sola, sin pedir confirmación: ya fue una acción explícita del usuario.
  void _onTabChanged(TerminalViewModel vm) {
    if (vm.state == TerminalSessionState.closed && _removeTab(vm)) {
      // Se libera después: no se puede liberar un ChangeNotifier desde su
      // propio listener.
      scheduleMicrotask(vm.dispose);
      if (vm.macroLabel case final label?) _showNotice('«$label» ha terminado');
      vm.onMacroFinished?.call();
    }
    notifyListeners();
  }

  /// Activa la pestaña [index].
  void selectTab(int index) {
    _activeIndex = index;
    notifyListeners();
  }

  /// Cierra la pestaña [vm] y su sesión. Si el agente no confirma el cierre, la pestaña se queda
  /// para no dejar en el PC una sesión olvidada.
  Future<void> closeTab(TerminalViewModel vm) async {
    try {
      await vm.closeSession();
    } catch (error) {
      if (!_auth.handleSessionError(error)) _showNotice('No se pudo cerrar la terminal');
      return;
    }
    _discard(vm);
  }

  bool _discard(TerminalViewModel vm) {
    if (!_removeTab(vm)) return false;
    vm.dispose();
    notifyListeners();
    return true;
  }

  bool _removeTab(TerminalViewModel vm) {
    final index = _tabs.indexOf(vm);
    if (index == -1) return false;
    _tabs.removeAt(index);
    if (_activeIndex > index || _activeIndex >= _tabs.length) {
      _activeIndex = _activeIndex > 0 ? _activeIndex - 1 : 0;
    }
    return true;
  }

  void _showError(Object error) => _showNotice(
    error is AgentUnavailableException || error is AgentErrorException
        ? '$error'
        : 'No se pudo abrir la terminal',
  );

  void _showNotice(String text) {
    _notice = text;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(_noticeDuration, () {
      _notice = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void _pause() {
    for (final vm in _tabs) {
      vm.pause();
    }
  }

  void _resume() {
    for (final vm in _tabs) {
      vm.resume();
    }
  }

  void _onAuthChanged() {
    if (_auth.token != null) return;
    _restored = false;
    if (_tabs.isEmpty) return;
    final released = [..._tabs];
    _tabs.clear();
    _activeIndex = 0;
    notifyListeners();
    for (final vm in released) {
      vm.dispose();
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _lifecycle.dispose();
    _noticeTimer?.cancel();
    for (final vm in _tabs) {
      vm.dispose();
    }
    super.dispose();
  }
}
