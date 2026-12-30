// Macros del agente: allí son «acciones» y las carpetas, «grupos».

import 'dart:ui';

import '../core/theme/app_tokens.dart';
import 'agent_api.dart';
import 'models/home_item.dart';
import 'models/macro_run.dart';
import 'repositories/macro_repository.dart';

const _states = {
  'en_curso': RunState.running,
  'correcta': RunState.ok,
  'error': RunState.error,
  'cancelada': RunState.cancelled,
  'interrumpida': RunState.interrupted,
};

/// Habla con las rutas de acciones rápidas del agente. En la app, el id de una macro empieza por
/// `m` y el de una carpeta por `f`: el agente los numera por separado y podrían coincidir.
class AgentMacroRepository implements MacroRepository {
  AgentMacroRepository(this._api);

  final AgentApi Function() _api;

  int _number(String id) => int.parse(id.substring(1));

  Macro _macro(Map<dynamic, dynamic> json) => Macro(
    id: 'm${json['id'] as int}',
    label: json['nombre'] as String,
    command: json['comando'] as String,
    kind: MacroKind.values.asNameMap()[json['icono']] ?? MacroKind.bolt,
    confirm: json['confirmar'] as bool,
  );

  Folder _folder(Map<dynamic, dynamic> json, List<Macro> children) => Folder(
    id: 'f${json['id'] as int}',
    name: json['nombre'] as String,
    color: kAccentColors[(json['color'] as int).clamp(0, kAccentColors.length - 1)],
    children: children,
  );

  MacroRun _run(Map<dynamic, dynamic> json) => MacroRun(
    id: json['id'] as int,
    macroLabel: json['accion'] as String,
    command: json['comando'] as String,
    start: DateTime.parse(json['inicio'] as String).toLocal(),
    end: switch (json['fin']) {
      final String end => DateTime.parse(end).toLocal(),
      _ => null,
    },
    state: _states[json['estado']]!,
    exitCode: json['codigo_salida'] as int?,
    output: json['salida'] as String?,
  );

  Map<String, Object?> _macroBody(MacroData data) => {
    'nombre': data.label,
    'comando': data.command,
    'icono': data.kind.name,
    'confirmar': data.confirm,
  };

  Map<String, Object?> _folderBody(String name, Color color) => {
    'nombre': name,
    'color': kAccentColors.indexOf(color),
  };

  @override
  Future<List<HomeItem>> loadItems() async {
    final api = _api();
    final [groups, actions] = await Future.wait([
      api.request('GET', '/grupos'),
      api.request('GET', '/acciones'),
    ]);
    return parseReply(() {
      final macros = [
        for (final json in (actions as Map)['acciones'] as List)
          (group: json['grupo_id'] as int?, order: json['orden'] as int, macro: _macro(json)),
      ];
      final items = <({int order, HomeItem item})>[
        for (final entry in macros)
          if (entry.group == null) (order: entry.order, item: entry.macro),
        for (final json in (groups as Map)['grupos'] as List)
          (
            order: json['orden'] as int,
            item: _folder(json, [
              for (final entry in macros)
                if (entry.group == json['id']) entry.macro,
            ]),
          ),
      ]..sort((a, b) => a.order.compareTo(b.order));
      return [for (final entry in items) entry.item];
    });
  }

  @override
  Future<Macro> createMacro(MacroData data) async {
    final body = await _api().request('POST', '/acciones', body: _macroBody(data));
    return parseReply(() => _macro(body as Map));
  }

  @override
  Future<Macro> updateMacro(String id, MacroData data) async {
    final body = await _api().request('PUT', '/acciones/${_number(id)}', body: _macroBody(data));
    return parseReply(() => _macro(body as Map));
  }

  @override
  Future<void> deleteMacro(String id) => _api().request('DELETE', '/acciones/${_number(id)}');

  @override
  Future<Folder> createFolder({required String name, required Color color}) async {
    final body = await _api().request('POST', '/grupos', body: _folderBody(name, color));
    return parseReply(() => _folder(body as Map, const []));
  }

  @override
  Future<void> updateFolder(String id, {required String name, required Color color}) =>
      _api().request('PUT', '/grupos/${_number(id)}', body: _folderBody(name, color));

  @override
  Future<void> deleteFolder(String id, {required bool keepMacros}) => _api().request(
    'DELETE',
    '/grupos/${_number(id)}',
    query: {'modo': keepMacros ? 'mover' : 'borrar'},
  );

  @override
  Future<void> saveLayout(List<HomeItem> items) => _api().request(
    'PUT',
    '/orden',
    body: {
      'elementos': [
        for (final item in items)
          switch (item) {
            Macro() => {'tipo': 'accion', 'id': _number(item.id)},
            Folder() => {
              'tipo': 'grupo',
              'id': _number(item.id),
              'acciones': [for (final macro in item.children) _number(macro.id)],
            },
          },
      ],
    },
  );

  @override
  Future<StartedRun> run(String id, {required bool window, required bool notify}) async {
    final body = await _api().request(
      'POST',
      '/acciones/${_number(id)}/ejecutar',
      body: {'ventana': window, 'notificar': notify},
    );
    return parseReply(
      () => (runId: (body as Map)['id'] as int, terminalId: body['terminal'] as String),
    );
  }

  Map<String, String>? _ofMacro(String? macroId) =>
      macroId == null ? null : {'accion': '${_number(macroId)}'};

  @override
  Future<List<MacroRun>> runs({String? macroId}) async {
    final body = await _api().request('GET', '/ejecuciones', query: _ofMacro(macroId));
    return parseReply(() => [for (final json in (body as Map)['ejecuciones'] as List) _run(json)]);
  }

  @override
  Future<MacroRun> loadRun(int id) async {
    final body = await _api().request('GET', '/ejecuciones/$id');
    return parseReply(() => _run(body as Map));
  }

  @override
  Future<void> deleteRun(int id) => _api().request('DELETE', '/ejecuciones/$id');

  @override
  Future<void> clearRuns({String? macroId}) =>
      _api().request('DELETE', '/ejecuciones', query: _ofMacro(macroId));
}
