// Ejecución de una macro desde cualquier sitio de Inicio.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/confirm_card.dart';
import '../../data/models/home_item.dart';
import '../../data/models/macro_run.dart';
import '../shell/shell_viewmodel.dart';
import '../terminal/terminal_tabs_viewmodel.dart';
import 'home_viewmodel.dart';
import 'power_command.dart';
import 'widgets/run_result_sheet.dart';

/// Ejecuta [macro] con una vibración ligera y, si no termina enseguida, abre su terminal. Cuando
/// termina bien, enseña lo que ha escrito. Antes pide confirmación si la macro lo requiere o si
/// puede apagar el PC.
void runMacro(BuildContext context, Macro macro) {
  final home = context.read<HomeViewModel>();
  final tabs = context.read<TerminalTabsViewModel>();
  final shell = context.read<ShellViewModel>();
  final navigator = Navigator.of(context);

  void showResult(MacroRun? run) {
    if (run?.state != RunState.ok || (run?.output ?? '').isEmpty) return;
    if (navigator.mounted) showRunResultSheet(navigator.context, run!);
  }

  Future<void> execute() async {
    HapticFeedback.lightImpact();
    navigator.popUntil((route) => route.isFirst);
    final execution = await home.execute(macro);
    if (execution == null) return;
    final (:started, :run) = execution;
    if (run?.state == RunState.ok) return showResult(run);
    await tabs.openMacro(
      started.terminalId,
      macro.label,
      onFinished: () async => showResult(await home.loadRun(started.runId)),
    );
    shell.select(Section.terminal);
  }

  final power = isPowerCommand(macro.command);
  if (macro.confirm || power) {
    final t = context.tokens;
    showConfirmCard(
      context,
      title: '¿Ejecutar «${macro.label}»?',
      body: power ? kPowerWarning : null,
      confirmLabel: 'Ejecutar',
      confirmColor: power ? kRed : t.accent,
      semanticsLabel: 'Confirmar ejecución',
      top: 260,
      extra: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(10)),
        child: Text(
          '\$ ${macro.command}',
          style: TextStyle(fontFamily: kMonoFont, fontSize: 13, color: t.muted2),
        ),
      ),
      onConfirm: execute,
    );
  } else {
    execute();
  }
}
