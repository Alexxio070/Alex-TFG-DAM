// Macros en memoria para los tests.

import 'dart:ui';

import 'package:sysmote/data/models/home_item.dart';
import 'package:sysmote/data/models/macro_run.dart';
import 'package:sysmote/data/repositories/macro_repository.dart';

/// [MacroRepository] con 4 macros de ejemplo. Las que se ejecutan acaban con [result].
class FakeMacroRepository implements MacroRepository {
  FakeMacroRepository({List<HomeItem>? items}) : items = items ?? List.of(_samples);

  static const _samples = [
    Macro(id: 'm1', label: 'Silenciar', command: 'pactl mute', kind: MacroKind.volume),
    Macro(id: 'm2', label: 'Bloquear', command: 'loginctl lock-session', kind: MacroKind.lock),
    Macro(id: 'm3', label: 'Modo noche', command: 'tema oscuro', kind: MacroKind.moon),
    Macro(id: 'm4', label: 'Abrir terminal', command: 'konsole'),
  ];

  List<HomeItem> items;
  final history = <MacroRun>[];
  final windows = <bool>[];
  final notified = <bool>[];
  RunState result = RunState.ok;
  String output = 'hecho';

  /// Si no es `null`, todas las llamadas fallan con ese error.
  Object? error;
  var _created = 0;

  void _check() {
    if (error case final error?) throw error;
  }

  Macro _build(String id, MacroData data) => Macro(
    id: id,
    label: data.label,
    command: data.command,
    kind: data.kind,
    confirm: data.confirm,
  );

  @override
  Future<List<HomeItem>> loadItems() async {
    _check();
    return List.of(items);
  }

  @override
  Future<Macro> createMacro(MacroData data) async {
    _check();
    final macro = _build('m10${++_created}', data);
    items = [...items, macro];
    return macro;
  }

  @override
  Future<Macro> updateMacro(String id, MacroData data) async {
    _check();
    final macro = _build(id, data);
    items = [
      for (final item in items)
        switch (item) {
          Macro() => item.id == id ? macro : item,
          Folder() => item.copyWith(
            children: [for (final child in item.children) child.id == id ? macro : child],
          ),
        },
    ];
    return macro;
  }

  @override
  Future<void> deleteMacro(String id) async {
    _check();
    items = [
      for (final item in items)
        if (item is Folder)
          item.copyWith(children: item.children.where((m) => m.id != id).toList())
        else if (item.id != id)
          item,
    ];
  }

  @override
  Future<Folder> createFolder({required String name, required Color color}) async {
    _check();
    final folder = Folder(id: 'f${++_created}', name: name, color: color, children: const []);
    items = [...items, folder];
    return folder;
  }

  @override
  Future<void> updateFolder(String id, {required String name, required Color color}) async {
    _check();
    items = [
      for (final item in items)
        if (item is Folder && item.id == id) item.copyWith(name: name, color: color) else item,
    ];
  }

  @override
  Future<void> deleteFolder(String id, {required bool keepMacros}) async {
    _check();
    items = [
      for (final item in items)
        if (item is! Folder || item.id != id) item else if (keepMacros) ...item.children,
    ];
  }

  @override
  Future<void> saveLayout(List<HomeItem> items) async {
    _check();
    this.items = List.of(items);
  }

  @override
  Future<StartedRun> run(String id, {required bool window, required bool notify}) async {
    _check();
    windows.add(window);
    notified.add(notify);
    final macros = items.expand((i) => i is Folder ? i.children : [i as Macro]);
    final macro = macros.firstWhere((m) => m.id == id);
    final start = DateTime(2026, 12, 23, 20);
    final runId = history.length + 1;
    history.add(
      MacroRun(
        id: runId,
        macroLabel: macro.label,
        command: macro.command,
        start: start,
        end: result == RunState.running ? null : start.add(const Duration(seconds: 3)),
        state: result,
        exitCode: switch (result) {
          RunState.ok => 0,
          RunState.error => 1,
          _ => null,
        },
        output: output,
      ),
    );
    return (runId: runId, terminalId: 't$runId');
  }

  @override
  Future<List<MacroRun>> runs({String? macroId}) async {
    _check();
    return history.reversed.toList();
  }

  @override
  Future<MacroRun> loadRun(int id) async {
    _check();
    return history.firstWhere((run) => run.id == id);
  }

  @override
  Future<void> deleteRun(int id) async {
    _check();
    history.removeWhere((run) => run.id == id);
  }

  @override
  Future<void> clearRuns({String? macroId}) async {
    _check();
    history.clear();
  }
}
