// Interfaz de las macros de Inicio: la cuadrícula, la ejecución y el historial.

import 'dart:ui';

import '../models/home_item.dart';
import '../models/macro_run.dart';

/// Lo que se puede editar de una macro.
typedef MacroData = ({String label, String command, MacroKind kind, bool confirm});

/// Guarda las macros y carpetas en el agente y las ejecuta en el PC.
abstract class MacroRepository {
  /// La cuadrícula, en su orden y con las macros de cada carpeta.
  Future<List<HomeItem>> loadItems();

  /// Crea una macro suelta al final.
  Future<Macro> createMacro(MacroData data);
  Future<Macro> updateMacro(String id, MacroData data);

  /// Borra la macro y su historial.
  Future<void> deleteMacro(String id);

  /// Crea una carpeta vacía al final.
  Future<Folder> createFolder({required String name, required Color color});
  Future<void> updateFolder(String id, {required String name, required Color color});

  /// Borra la carpeta. Con [keepMacros], sus macros quedan sueltas en su lugar; si no, se borran.
  Future<void> deleteFolder(String id, {required bool keepMacros});

  /// Guarda el orden y el contenido de las carpetas. [items] debe traer toda la cuadrícula.
  Future<void> saveLayout(List<HomeItem> items);

  /// Ejecuta la macro en una terminal nueva, con una ventana en el PC si [window]. Con [notify],
  /// el PC manda un aviso cuando termine.
  Future<StartedRun> run(String id, {required bool window, required bool notify});

  /// Las últimas ejecuciones, de una macro o de todas, con la más reciente primero.
  Future<List<MacroRun>> runs({String? macroId});

  /// Una ejecución con su salida.
  Future<MacroRun> loadRun(int id);
  Future<void> deleteRun(int id);

  /// Borra el historial de una macro o de todas.
  Future<void> clearRuns({String? macroId});
}
