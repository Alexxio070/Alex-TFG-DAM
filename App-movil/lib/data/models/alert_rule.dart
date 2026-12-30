// Reglas de alerta: cuándo avisa el PC de una métrica.

/// Métrica que vigila una regla.
enum RuleMetric {
  cpu('CPU'),
  ram('RAM'),
  temperature('Temperatura'),
  disk('Disco');

  const RuleMetric(this.label);
  final String label;
}

/// Avisa cuando [metric] está por encima ([above]) o por debajo de [threshold] durante [duration].
class AlertRule {
  const AlertRule({
    this.id,
    required this.name,
    required this.metric,
    this.partition,
    required this.above,
    required this.threshold,
    required this.duration,
    required this.cooldown,
    this.active = true,
  });

  /// `null` si aún no se ha guardado.
  final int? id;
  final String name;
  final RuleMetric metric;

  /// Id de la partición vigilada; solo en las reglas de disco.
  final String? partition;
  final bool above;

  /// En °C para la temperatura y en porcentaje para lo demás.
  final double threshold;
  final Duration duration;

  /// Tiempo mínimo entre dos avisos.
  final Duration cooldown;
  final bool active;

  AlertRule withActive(bool active) => AlertRule(
    id: id,
    name: name,
    metric: metric,
    partition: partition,
    above: above,
    threshold: threshold,
    duration: duration,
    cooldown: cooldown,
    active: active,
  );
}
