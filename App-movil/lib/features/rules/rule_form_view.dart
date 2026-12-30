// Formulario para crear o editar una regla de alerta.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_segmented.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/confirm_card.dart';
import '../../core/widgets/field_label.dart';
import '../../core/widgets/partition_option.dart';
import '../../data/models/alert_rule.dart';
import '../../data/models/metrics.dart';
import '../../data/repositories/auth_repository.dart';
import '../settings/settings_viewmodel.dart';
import 'rules_viewmodel.dart';

// Los límites que admite el agente.
const _maxNameLength = 50;
const _maxPercentage = 100.0;
const _maxCelsius = 150.0;
const _maxMinutes = 24 * 60.0;

/// Crea una regla o, con [rule], la edita y permite borrarla.
class RuleFormView extends StatefulWidget {
  const RuleFormView({super.key, required this.vm, this.rule});

  final RulesViewModel vm;
  final AlertRule? rule;

  @override
  State<RuleFormView> createState() => _RuleFormViewState();
}

class _RuleFormViewState extends State<RuleFormView> {
  late final TempUnit _unit = context.read<SettingsViewModel>().tempUnit;
  late final _name = TextEditingController(text: widget.rule?.name);
  late final _threshold = TextEditingController(text: _initialThreshold());
  late final _duration = _minutesController(widget.rule?.duration ?? const Duration(minutes: 2));
  late final _cooldown = _minutesController(widget.rule?.cooldown ?? const Duration(minutes: 10));
  late RuleMetric _metric = widget.rule?.metric ?? RuleMetric.cpu;
  late String? _partition = widget.rule?.partition;
  late bool _above = widget.rule?.above ?? true;
  late Future<List<Partition>> _partitions = widget.vm.loadPartitions();
  bool _saving = false;
  String? _error;

  String _initialThreshold() {
    final rule = widget.rule;
    if (rule == null) return '90';
    return formatShortNumber(
      rule.metric == RuleMetric.temperature ? _unit.fromCelsius(rule.threshold) : rule.threshold,
    );
  }

  TextEditingController _minutesController(Duration duration) =>
      TextEditingController(text: formatShortNumber(duration.inSeconds / 60));

  @override
  void dispose() {
    _name.dispose();
    _threshold.dispose();
    _duration.dispose();
    _cooldown.dispose();
    super.dispose();
  }

  bool get _isTemperature => _metric == RuleMetric.temperature;
  String get _thresholdUnit => _isTemperature ? _unit.label : '%';

  (double, double) get _thresholdRange =>
      _isTemperature ? (_unit.fromCelsius(0), _unit.fromCelsius(_maxCelsius)) : (0, _maxPercentage);

  String? get _nameError =>
      _name.text.trim().runes.length > _maxNameLength ? 'Máximo $_maxNameLength caracteres' : null;

  // `null` si lo escrito es un número entre los límites.
  String? _rangeError(TextEditingController field, (double, double) range) {
    final value = parseNumber(field.text);
    final (min, max) = range;
    if (value != null && value >= min && value <= max) return null;
    return 'Escribe un número de ${formatShortNumber(min)} a ${formatShortNumber(max)}';
  }

  String? get _thresholdError => _rangeError(_threshold, _thresholdRange);
  String? get _durationError => _rangeError(_duration, (0, _maxMinutes));
  String? get _cooldownError => _rangeError(_cooldown, (1, _maxMinutes));

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _nameError == null &&
      _thresholdError == null &&
      _durationError == null &&
      _cooldownError == null &&
      (_metric != RuleMetric.disk || _partition != null);

  Duration _minutes(TextEditingController field) =>
      Duration(seconds: (parseNumber(field.text)! * 60).round());

  AlertRule get _rule {
    final threshold = parseNumber(_threshold.text)!;
    return AlertRule(
      id: widget.rule?.id,
      name: _name.text.trim(),
      metric: _metric,
      partition: _metric == RuleMetric.disk ? _partition : null,
      above: _above,
      threshold: _isTemperature ? _unit.toCelsius(threshold) : threshold,
      duration: _minutes(_duration),
      cooldown: _minutes(_cooldown),
      active: widget.rule?.active ?? true,
    );
  }

  Future<void> _submit(Future<void> Function() change) async {
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await change();
      if (mounted) navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = agentErrorText(error);
      });
    }
  }

  void _confirmDelete(AlertRule rule) => showConfirmCard(
    context,
    title: '¿Eliminar «${rule.name}»?',
    body: 'Los avisos que ya ha creado se conservan.',
    confirmLabel: 'Eliminar',
    semanticsLabel: 'Eliminar regla',
    onConfirm: () => _submit(() => widget.vm.delete(rule.id!)),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rule = widget.rule;
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          AppTopBar(
            title: rule == null ? 'Nueva regla' : 'Editar regla',
            icon: AppIcon.close,
            iconLabel: 'Cerrar sin guardar',
            onIcon: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 18,
                children: [
                  FieldLabel(
                    label: 'Nombre',
                    error: _nameError,
                    child: AppTextField(
                      controller: _name,
                      focusColor: t.accent,
                      hint: 'Será el título del aviso',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  FieldLabel(
                    label: 'Métrica',
                    crossAxisAlignment: CrossAxisAlignment.start,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: AppSegmented<RuleMetric>(
                        label: 'Métrica',
                        value: _metric,
                        onChanged: (metric) => setState(() => _metric = metric),
                        options: [for (final metric in RuleMetric.values) (metric, metric.label)],
                      ),
                    ),
                  ),
                  if (_metric == RuleMetric.disk)
                    FieldLabel(label: 'Partición', child: _partitionPicker(context)),
                  FieldLabel(
                    label: 'Avisar si está',
                    crossAxisAlignment: CrossAxisAlignment.start,
                    child: AppSegmented<bool>(
                      label: 'Avisar si está',
                      value: _above,
                      onChanged: (above) => setState(() => _above = above),
                      options: const [(true, 'A más de'), (false, 'A menos de')],
                    ),
                  ),
                  _numberField('Límite ($_thresholdUnit)', _threshold, _thresholdError),
                  _numberField(
                    'Minutos seguidos antes de avisar',
                    _duration,
                    _durationError,
                    help: 'Con 0 avisa en cuanto se cumple.',
                  ),
                  _numberField('Minutos entre un aviso y el siguiente', _cooldown, _cooldownError),
                  if (_error case final error?)
                    Text(error, style: const TextStyle(fontSize: 12, color: kRed)),
                  Row(
                    spacing: 12,
                    children: [
                      if (rule != null)
                        Expanded(
                          child: AppButton(
                            label: 'Eliminar',
                            textColor: kRed,
                            onPressed: _saving ? null : () => _confirmDelete(rule),
                          ),
                        ),
                      Expanded(
                        child: AppButton(
                          label: 'Guardar',
                          fill: t.accent,
                          onPressed: _valid && !_saving
                              ? () => _submit(() => widget.vm.save(_rule))
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numberField(
    String label,
    TextEditingController controller,
    String? error, {
    String? help,
  }) => FieldLabel(
    label: label,
    error: error,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        AppTextField(
          controller: controller,
          focusColor: context.tokens.accent,
          numeric: true,
          onChanged: (_) => setState(() {}),
        ),
        if (help != null) Text(help, style: TextStyle(fontSize: 12, color: context.tokens.muted)),
      ],
    ),
  );

  Widget _partitionPicker(BuildContext context) => FutureBuilder(
    future: _partitions,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.error case final error?) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(agentErrorText(error), style: const TextStyle(fontSize: 12, color: kRed)),
            AppButton(
              label: 'Reintentar',
              onPressed: () => setState(() => _partitions = widget.vm.loadPartitions()),
            ),
          ],
        );
      }
      final partitions = snapshot.data!;
      final missing = _partition != null && partitions.every((p) => p.id != _partition);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (partitions.isEmpty) const Text('El agente no ha encontrado ninguna partición'),
          for (final partition in partitions)
            PartitionOption(
              partition: partition,
              selected: partition.id == _partition,
              unit: context.read<SettingsViewModel>().storageUnit,
              onTap: () => setState(() => _partition = partition.id),
            ),
          if (missing)
            Text(
              '$_partition no está montada ahora; la regla no avisa hasta que lo esté.',
              style: TextStyle(fontSize: 12, color: context.tokens.muted),
            ),
        ],
      );
    },
  );
}
