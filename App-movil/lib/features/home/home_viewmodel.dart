// ViewModel de la cuadrícula de Inicio.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../data/models/home_item.dart';
import '../../data/models/macro_run.dart';
import '../../data/repositories/agent_exceptions.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/macro_repository.dart';
import '../auth/auth_viewmodel.dart';

/// Máximo de elementos en la cuadrícula.
const kMaxItems = 40;

// Lo que se espera a que una macro rápida termine antes de abrir su terminal.
const _quickRun = Duration(milliseconds: 500);

/// Texto del aviso inferior: título y comando.
typedef RunToastData = ({String title, String command});

/// Una macro lanzada y cómo está tras la primera espera ([run], o `null` si no se ha podido saber).
typedef MacroExecution = ({StartedRun started, MacroRun? run});

/// Mensaje para mostrar un error al hablar con el agente.
String macroErrorText(Object error) =>
    error is AgentUnavailableException || error is AgentErrorException
    ? '$error'
    : 'No se pudo completar la acción';

/// Carga, ordena, agrupa y borra macros y carpetas, y las ejecuta. Los gestos se ven al momento; si
/// el agente rechaza uno, avisa y vuelve a cargar lo que hay guardado.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel(this._repository, this._auth, {required this.openWindow}) {
    _auth.addListener(_onAuthChanged);
  }

  final MacroRepository _repository;
  final AuthViewModel _auth;

  /// Indica si las macros abren también una ventana en el PC.
  final bool Function() openWindow;

  List<HomeItem> _items = [];
  bool _loaded = false;
  String? _loadError;
  bool _dragging = false;
  RunToastData? _toast;
  Timer? _toastTimer;
  Future<void> _lastChange = Future.value();
  int _changes = 0;

  List<HomeItem> get items => _items;

  /// Ya se ha recibido la cuadrícula del agente.
  bool get loaded => _loaded;

  /// Por qué no se ha podido cargar la cuadrícula.
  String? get loadError => _loadError;
  bool get dragging => _dragging;
  RunToastData? get toast => _toast;
  bool get isFull => _items.length >= kMaxItems;

  /// Pide la cuadrícula al agente.
  Future<void> load() async {
    final token = _auth.token;
    final changes = _changes;
    try {
      final items = await _inOrder(_repository.loadItems);
      // Lo que se ha movido mientras cargaba es más reciente que lo recibido.
      if (token != _auth.token || changes != _changes) return;
      _items = items;
      _loaded = true;
      _loadError = null;
    } catch (error) {
      if (_auth.handleSessionError(error)) return;
      if (_loaded) return _showError(error);
      _loadError = macroErrorText(error);
    }
    notifyListeners();
  }

  // Los cambios y las cargas se mandan de uno en uno: cada uno parte del resultado del anterior.
  Future<T> _inOrder<T>(Future<T> Function() operation) {
    final result = _lastChange.then((_) => operation());
    _lastChange = result.then((_) {}, onError: (_) {});
    return result;
  }

  // Muestra ya la cuadrícula cambiada y la guarda después.
  Future<void> _change(List<HomeItem> items, Future<void> Function() save) async {
    _changes++;
    _items = items;
    notifyListeners();
    try {
      await _inOrder(save);
    } catch (error) {
      if (_auth.handleSessionError(error)) return;
      _showError(error);
      await load();
    }
  }

  /// Marca si se está arrastrando un elemento; al empezar, oculta el aviso.
  void setDragging(bool value) {
    if (value) {
      _toastTimer?.cancel();
      _toast = null;
    }
    _dragging = value;
    notifyListeners();
  }

  /// Ejecuta [macro] en el PC y espera un momento por si es rápida. Si no se ha podido lanzar, lo
  /// dice en el aviso y devuelve `null`.
  Future<MacroExecution?> execute(Macro macro) async {
    _showToast((title: 'Ejecutando «${macro.label}»', command: macro.command));
    final StartedRun started;
    try {
      started = await _repository.run(macro.id, window: openWindow());
    } catch (error) {
      if (!_auth.handleSessionError(error)) _showError(error);
      return null;
    }
    await Future<void>.delayed(_quickRun);
    final run = await loadRun(started.runId);
    if (run?.state == RunState.ok) {
      _showToast((title: '«${macro.label}» ha terminado', command: ''));
    }
    return (started: started, run: run);
  }

  /// La ejecución [id] con su salida, o `null` si no se ha podido pedir.
  Future<MacroRun?> loadRun(int id) async {
    try {
      return await _repository.loadRun(id);
    } catch (error) {
      _auth.handleSessionError(error);
      return null;
    }
  }

  /// Avisa de que no caben más elementos.
  void showFullToast() => _showToast((title: 'No caben más botones', command: ''));

  /// Crea una macro al final de la cuadrícula. Lanza el error si el agente no la acepta.
  Future<void> createMacro(MacroData data) async {
    final macro = await _guard(() => _repository.createMacro(data));
    _setItems([..._items, macro]);
  }

  /// Cambia los datos de la macro [id]. Lanza el error si el agente no los acepta.
  Future<void> updateMacro(String id, MacroData data) async {
    final updated = await _guard(() => _repository.updateMacro(id, data));
    Macro replace(Macro macro) => macro.id == id ? updated : macro;
    _setItems([
      for (final item in _items)
        switch (item) {
          Macro() => replace(item),
          Folder() => item.copyWith(children: item.children.map(replace).toList()),
        },
    ]);
  }

  /// Cambia el nombre y el color de la carpeta [id]. Lanza el error si el agente no los acepta.
  Future<void> updateFolder(String id, {required String name, required Color color}) async {
    final label = name.trim().isEmpty ? _newFolderName(except: id) : name.trim();
    await _guard(() => _repository.updateFolder(id, name: label, color: color));
    _setItems([
      for (final item in _items)
        if (item is Folder && item.id == id) item.copyWith(name: label, color: color) else item,
    ]);
  }

  // Como [_inOrder], pero cierra la sesión si el agente ya no la acepta.
  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await _inOrder(operation);
    } catch (error) {
      _auth.handleSessionError(error);
      rethrow;
    }
  }

  void _setItems(List<HomeItem> items) {
    _items = items;
    notifyListeners();
  }

  /// Mueve el elemento [id] a la posición [toIndex].
  void moveItem(String id, int toIndex) {
    final items = List.of(_items);
    final from = items.indexWhere((i) => i.id == id);
    if (from < 0 || from == toIndex) return;
    final moving = items.removeAt(from);
    items.insert(toIndex, moving);
    _change(items, () => _repository.saveLayout(items));
  }

  /// Suelta la macro [id] sobre el elemento de [targetIndex]: si es una carpeta la mete dentro y si
  /// es otra macro crea una carpeta con las dos.
  Future<void> mergeInto(String id, int targetIndex) async {
    final target = _items[targetIndex];
    if (target is Folder) return _moveIntoFolder([id], target);
    // La carpeta no se ve hasta que el agente la crea, porque es él quien le da su id.
    final Folder folder;
    try {
      folder = await _guard(
        () => _repository.createFolder(name: _newFolderName(), color: kAccentColors.first),
      );
    } catch (error) {
      if (_auth.token != null) _showError(error);
      return;
    }
    await _moveIntoFolder([target.id, id], folder, at: target.id);
  }

  // Mete las macros en la carpeta, que ocupa el sitio del elemento [at] si se da.
  Future<void> _moveIntoFolder(List<String> ids, Folder folder, {String? at}) {
    final macros = [
      for (final id in ids) ..._items.whereType<Macro>().where((macro) => macro.id == id),
    ];
    final filled = folder.copyWith(children: [...folder.children, ...macros]);
    final items = [
      for (final item in _items)
        if (item.id == (at ?? folder.id)) filled else if (!ids.contains(item.id)) item,
    ];
    return _change(items, () => _repository.saveLayout(items));
  }

  // «Carpeta», «Carpeta 2»…: el agente no admite dos con el mismo nombre.
  String _newFolderName({String? except}) {
    final taken = {
      for (final folder in _items.whereType<Folder>())
        if (folder.id != except) folder.name.toLowerCase(),
    };
    var name = 'Carpeta';
    for (var n = 2; taken.contains(name.toLowerCase()); n++) {
      name = 'Carpeta $n';
    }
    return name;
  }

  /// Borra el elemento [id] (una carpeta, con sus macros).
  Future<void> deleteItem(String id) {
    final isFolder = _items.any((item) => item is Folder && item.id == id);
    return _change(
      [
        for (final item in _items)
          if (item.id != id)
            item is Folder
                ? item.copyWith(children: item.children.where((macro) => macro.id != id).toList())
                : item,
      ],
      () =>
          isFolder ? _repository.deleteFolder(id, keepMacros: false) : _repository.deleteMacro(id),
    );
  }

  /// Deshace la carpeta [id] y deja sus macros sueltas en su lugar.
  Future<void> ungroupFolder(String id) => _change([
    for (final item in _items)
      if (item is Folder && item.id == id) ...item.children else item,
  ], () => _repository.deleteFolder(id, keepMacros: true));

  void _showError(Object error) => _showToast((title: macroErrorText(error), command: ''));

  void _showToast(RunToastData data) {
    _toastTimer?.cancel();
    _toast = data;
    _toastTimer = Timer(const Duration(milliseconds: 2800), () {
      _toast = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void _onAuthChanged() {
    if (_auth.token != null || !_loaded) return;
    _loaded = false;
    _setItems([]);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _toastTimer?.cancel();
    super.dispose();
  }
}
