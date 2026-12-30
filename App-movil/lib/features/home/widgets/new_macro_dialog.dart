// Diálogo para crear una macro.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/modal_card.dart';
import '../../../data/models/home_item.dart';
import '../../../data/repositories/auth_repository.dart';
import '../home_viewmodel.dart';
import 'macro_form.dart';

/// Pide nombre (único y de hasta 50 caracteres), comando, icono y si pide confirmación, y crea la
/// macro.
Future<void> showNewMacroDialog(BuildContext context) {
  final vm = context.read<HomeViewModel>();
  return showTopCard(context, top: 120, side: 20, builder: (_) => _NewMacroCard(vm: vm));
}

class _NewMacroCard extends StatefulWidget {
  const _NewMacroCard({required this.vm});

  final HomeViewModel vm;

  @override
  State<_NewMacroCard> createState() => _NewMacroCardState();
}

class _NewMacroCardState extends State<_NewMacroCard> {
  final _form = MacroFormState();
  bool _saving = false;
  String? _error;

  Iterable<String> get _taken => widget.vm.items.map(
    (item) => switch (item) {
      Macro() => item.label,
      Folder() => item.name,
    },
  );

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.vm.createMacro(_form.data);
      if (mounted) navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = agentErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      label: 'Nueva macro',
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ModalCard(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                Text(
                  'Nueva macro',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: t.ink),
                ),
                MacroFormFields(form: _form, taken: _taken, onChanged: () => setState(() {})),
                if (_error case final error?)
                  Text(error, style: const TextStyle(fontSize: 12, color: kRed)),
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Cancelar',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    Expanded(
                      child: AppButton(
                        label: 'Crear',
                        fill: t.accent,
                        onPressed: _form.isValid(_taken) && !_saving ? _create : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
