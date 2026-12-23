// Ejecuciones de macros: la recién lanzada y las del historial.

/// Cómo está o cómo ha acabado una ejecución. En [interrupted], la terminal se cerró antes de que
/// el comando terminara.
enum RunState {
  running('En curso'),
  ok('Correcta'),
  error('Error'),
  cancelled('Cancelada'),
  interrupted('Interrumpida');

  const RunState(this.label);
  final String label;
}

/// Una macro que se acaba de lanzar: su ejecución [runId] ocurre en la terminal [terminalId].
typedef StartedRun = ({int runId, String terminalId});

/// Una ejecución del historial. [output] es el final de lo que mostró; en los listados no viene.
class MacroRun {
  const MacroRun({
    required this.id,
    required this.macroLabel,
    required this.command,
    required this.start,
    required this.end,
    required this.state,
    required this.exitCode,
    this.output,
  });

  final int id;
  final String macroLabel;
  final String command;
  final DateTime start;
  final DateTime? end;
  final RunState state;
  final int? exitCode;
  final String? output;
}
