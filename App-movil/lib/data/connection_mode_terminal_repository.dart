// Repositorio de terminales que delega en el de HTTPS o en el de iroh según el modo de conexión de
// Ajustes.

import 'models/settings.dart';
import 'repositories/terminal_repository.dart';

/// Elige entre dos [TerminalRepository] según el modo de conexión actual, leído en cada llamada: al
/// cambiarlo en Ajustes, los enganches abiertos siguen por donde estaban.
class ConnectionModeTerminalRepository implements TerminalRepository {
  ConnectionModeTerminalRepository({
    required this.connectionMode,
    required this.local,
    required this.iroh,
  });

  final ConnectionMode Function() connectionMode;
  final TerminalRepository local;
  final TerminalRepository iroh;

  TerminalRepository get _active => connectionMode() == ConnectionMode.iroh ? iroh : local;

  @override
  Future<String> create({required bool window}) => _active.create(window: window);

  @override
  Future<List<String>> list() => _active.list();

  @override
  Future<void> close(String id) => _active.close(id);

  @override
  Future<TerminalLink> attach(String id, {required int columns, required int rows}) =>
      _active.attach(id, columns: columns, rows: rows);
}
