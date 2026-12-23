// Historial de ejecuciones: la lista y el detalle de cada una.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/confirm_card.dart';
import '../../data/models/home_item.dart';
import '../../data/models/macro_run.dart';
import '../../data/repositories/macro_repository.dart';
import '../auth/auth_viewmodel.dart';
import 'home_viewmodel.dart';
import 'run_history_viewmodel.dart';

/// Abre el historial de [macro] o, sin ella, el de todas.
void showRunHistory(BuildContext context, {Macro? macro}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ChangeNotifierProvider(
      create: (context) => RunHistoryViewModel(
        context.read<MacroRepository>(),
        context.read<AuthViewModel>(),
        macroId: macro?.id,
      ),
      child: RunHistoryView(title: macro == null ? 'Historial' : 'Historial de ${macro.label}'),
    ),
  ),
);

Color _stateColor(BuildContext context, RunState state) => switch (state) {
  RunState.error => kRed,
  RunState.ok => context.tokens.accent,
  _ => context.tokens.muted2,
};

/// Lista de ejecuciones, con la más reciente arriba; al tocar una se abre su detalle.
class RunHistoryView extends StatelessWidget {
  const RunHistoryView({super.key, required this.title});

  final String title;

  void _confirmClear(BuildContext context, RunHistoryViewModel vm) => showConfirmCard(
    context,
    title: '¿Vaciar el historial?',
    body: 'Se borrarán del PC todas las ejecuciones de esta lista y las más antiguas.',
    confirmLabel: 'Vaciar',
    semanticsLabel: 'Vaciar historial',
    onConfirm: vm.clear,
  );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<RunHistoryViewModel>();
    final t = context.tokens;
    final runs = vm.runs;
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          AppTopBar(
            title: title,
            icon: AppIcon.back,
            iconLabel: 'Volver',
            onIcon: () => Navigator.of(context).pop(),
            trailing: runs == null || runs.isEmpty
                ? null
                : TopBarButton(
                    icon: AppIcon.trash,
                    label: 'Vaciar historial',
                    onTap: () => _confirmClear(context, vm),
                  ),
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
            child: switch (runs) {
              null when vm.error == null => const Center(child: CircularProgressIndicator()),
              null => const SizedBox.shrink(),
              [] => Center(
                child: Text(
                  'Aún no se ha ejecutado nada',
                  style: TextStyle(fontSize: 15, color: t.muted2),
                ),
              ),
              _ => RefreshIndicator(
                onRefresh: vm.load,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    12,
                    12,
                    12,
                    12 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: runs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _RunCard(
                    run: runs[index],
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _RunDetailView(vm: vm, run: runs[index]),
                      ),
                    ),
                  ),
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _RunCard extends StatelessWidget {
  const _RunCard({required this.run, required this.onTap});

  final MacroRun run;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: t.border),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      run.macroLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
                    ),
                  ),
                  Text(
                    run.state.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _stateColor(context, run.state),
                    ),
                  ),
                ],
              ),
              Text(
                '\$ ${run.command}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: kMonoFont, fontSize: 12, color: t.muted2),
              ),
              Text(formatDateTime(run.start), style: TextStyle(fontSize: 12, color: t.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RunDetailView extends StatefulWidget {
  const _RunDetailView({required this.vm, required this.run});

  final RunHistoryViewModel vm;
  final MacroRun run;

  @override
  State<_RunDetailView> createState() => _RunDetailViewState();
}

class _RunDetailViewState extends State<_RunDetailView> {
  late final Future<MacroRun> _full = widget.vm.loadRun(widget.run.id);

  void _delete() {
    widget.vm.delete(widget.run.id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          AppTopBar(
            title: widget.run.macroLabel,
            icon: AppIcon.back,
            iconLabel: 'Volver',
            onIcon: () => Navigator.of(context).pop(),
            trailing: TopBarButton(
              icon: AppIcon.trash,
              label: 'Borrar del historial',
              onTap: _delete,
            ),
          ),
          Expanded(
            child: FutureBuilder(
              future: _full,
              builder: (context, snapshot) => ListView(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                children: [
                  ..._facts(context, snapshot.data ?? widget.run),
                  const SizedBox(height: 16),
                  switch (snapshot) {
                    AsyncSnapshot(:final error?) => Text(
                      macroErrorText(error),
                      style: const TextStyle(fontSize: 13, color: kRed),
                    ),
                    AsyncSnapshot(:final data?) => _Output(data.output ?? ''),
                    _ => const Center(child: CircularProgressIndicator()),
                  },
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _facts(BuildContext context, MacroRun run) {
    final t = context.tokens;
    final code = run.exitCode;
    return [
      for (final (label, value) in [
        ('Estado', run.state == RunState.error ? 'Error (código $code)' : run.state.label),
        ('Comando', run.command),
        ('Inicio', formatDateTime(run.start)),
        if (run.end case final end?) ('Fin', formatDateTime(end)),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 90,
                child: Text(label, style: TextStyle(fontSize: 14, color: t.muted2)),
              ),
              Expanded(
                child: Text(value, style: TextStyle(fontSize: 14, color: t.ink)),
              ),
            ],
          ),
        ),
    ];
  }
}

class _Output extends StatelessWidget {
  const _Output(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (text.isEmpty) {
      return Text('Sin salida', style: TextStyle(fontSize: 14, color: t.muted));
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kTerminalBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SelectableText(
        text,
        style: const TextStyle(
          fontFamily: kMonoFont,
          fontSize: 12,
          height: 1.5,
          color: kTerminalForeground,
        ),
      ),
    );
  }
}
