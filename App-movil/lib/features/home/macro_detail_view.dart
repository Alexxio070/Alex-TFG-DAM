// Ficha de una macro: editarla, ver su historial o eliminarla.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/confirm_card.dart';
import '../../data/models/home_item.dart';
import '../../data/repositories/auth_repository.dart';
import 'home_viewmodel.dart';
import 'run_history_view.dart';
import 'widgets/macro_form.dart';

/// Abre la ficha de [macro].
void showMacroDetail(BuildContext context, Macro macro) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => MacroDetailView(macro: macro)));

/// Edita [macro]; los cambios no se guardan hasta pulsar «Guardar».
class MacroDetailView extends StatefulWidget {
  const MacroDetailView({super.key, required this.macro});

  final Macro macro;

  @override
  State<MacroDetailView> createState() => _MacroDetailViewState();
}

class _MacroDetailViewState extends State<MacroDetailView> {
  late final _form = MacroFormState(widget.macro);
  late final _taken = _otherNames(context.read<HomeViewModel>().items);
  bool _saving = false;
  String? _error;

  // Los nombres que ya hay en su mismo sitio: la cuadrícula o su carpeta.
  List<String> _otherNames(List<HomeItem> items) {
    final id = widget.macro.id;
    for (final folder in items.whereType<Folder>()) {
      if (folder.children.any((macro) => macro.id == id)) {
        return [
          for (final macro in folder.children)
            if (macro.id != id) macro.label,
        ];
      }
    }
    return [
      for (final item in items)
        if (item.id != id)
          switch (item) {
            Macro() => item.label,
            Folder() => item.name,
          },
    ];
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vm = context.read<HomeViewModel>();
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await vm.updateMacro(widget.macro.id, _form.data);
      if (mounted) navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = agentErrorText(error);
      });
    }
  }

  void _confirmDelete() {
    final vm = context.read<HomeViewModel>();
    final navigator = Navigator.of(context);
    showConfirmCard(
      context,
      title: '¿Eliminar «${widget.macro.label}»?',
      body: 'También se borrará su historial.',
      confirmLabel: 'Eliminar',
      semanticsLabel: 'Eliminar macro',
      onConfirm: () {
        navigator.popUntil((route) => route.isFirst);
        vm.deleteItem(widget.macro.id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Editar macro',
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
                  MacroFormFields(form: _form, taken: _taken, onChanged: () => setState(() {})),
                  if (_error case final error?)
                    Text(error, style: const TextStyle(fontSize: 12, color: kRed)),
                  AppButton(
                    label: 'Ver historial',
                    onPressed: () => showRunHistory(context, macro: widget.macro),
                  ),
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Eliminar',
                          textColor: kRed,
                          onPressed: _confirmDelete,
                        ),
                      ),
                      Expanded(
                        child: AppButton(
                          label: 'Guardar',
                          fill: t.accent,
                          onPressed: _form.isValid(_taken) && !_saving ? _save : null,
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
}
