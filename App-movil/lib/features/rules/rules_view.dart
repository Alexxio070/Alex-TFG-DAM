// Pantalla de reglas de alerta: lista, interruptor de cada una y botón de nueva regla.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_fab.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_switch.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../data/models/alert_rule.dart';
import '../../data/repositories/metrics_repository.dart';
import '../../data/repositories/rule_repository.dart';
import '../auth/auth_viewmodel.dart';
import '../settings/settings_viewmodel.dart';
import 'rule_form_view.dart';
import 'rules_viewmodel.dart';

/// Abre las reglas de alerta.
void showRules(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ChangeNotifierProvider(
      create: (context) => RulesViewModel(
        context.read<RuleRepository>(),
        context.read<MetricsRepository>(),
        context.read<AuthViewModel>(),
      ),
      child: const RulesView(),
    ),
  ),
);

/// Lista de reglas; tocar una o «+» abre [RuleFormView].
class RulesView extends StatelessWidget {
  const RulesView({super.key});

  void _openForm(BuildContext context, RulesViewModel vm, [AlertRule? rule]) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RuleFormView(vm: vm, rule: rule),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RulesViewModel>();
    final t = context.tokens;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final rules = vm.rules;
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          Column(
            children: [
              AppTopBar(
                title: 'Reglas de alerta',
                icon: AppIcon.back,
                iconLabel: 'Volver',
                onIcon: () => Navigator.of(context).pop(),
              ),
              if (vm.error case final error?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      Text(error, style: const TextStyle(fontSize: 13, color: kRed)),
                      AppButton(label: 'Reintentar', onPressed: vm.load),
                    ],
                  ),
                ),
              Expanded(
                child: switch (rules) {
                  null when vm.error == null => const Center(child: CircularProgressIndicator()),
                  null => const SizedBox.shrink(),
                  [] => Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'Pulsa «+» para que el PC te avise, por ejemplo, si la CPU pasa del 90 %',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: t.muted2),
                      ),
                    ),
                  ),
                  _ => RefreshIndicator(
                    onRefresh: vm.load,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(12, 12, 12, 100 + bottomInset),
                      itemCount: rules.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) => _RuleCard(
                        rule: rules[index],
                        onTap: () => _openForm(context, vm, rules[index]),
                        onActive: (active) => vm.setActive(rules[index], active),
                      ),
                    ),
                  ),
                },
              ),
            ],
          ),
          if (rules != null)
            Positioned(
              right: 20,
              bottom: 28 + bottomInset,
              child: AppFab(label: 'Nueva regla', onTap: () => _openForm(context, vm)),
            ),
        ],
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({required this.rule, required this.onTap, required this.onActive});

  final AlertRule rule;
  final VoidCallback onTap;
  final ValueChanged<bool> onActive;

  String _minutes(Duration duration) => '${formatShortNumber(duration.inSeconds / 60)} min';

  String _condition(TempUnit unit) {
    final temperature = rule.metric == RuleMetric.temperature;
    final limit = temperature
        ? '${formatShortNumber(unit.fromCelsius(rule.threshold))} ${unit.label}'
        : '${formatShortNumber(rule.threshold)} %';
    return [
      rule.metric.label,
      ?rule.partition,
      rule.above ? 'a más de' : 'a menos de',
      limit,
      if (rule.duration > Duration.zero) 'durante ${_minutes(rule.duration)}',
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: t.border),
    );
    return Material(
      color: t.surface,
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      rule.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
                    ),
                    Text(
                      _condition(context.watch<SettingsViewModel>().tempUnit),
                      style: TextStyle(fontSize: 13, height: 1.4, color: t.muted2),
                    ),
                    Text(
                      'Un aviso cada ${_minutes(rule.cooldown)} como mucho',
                      style: TextStyle(fontSize: 12, color: t.muted),
                    ),
                  ],
                ),
              ),
              AppSwitch(label: 'Activar ${rule.name}', value: rule.active, onChanged: onActive),
            ],
          ),
        ),
      ),
    );
  }
}
