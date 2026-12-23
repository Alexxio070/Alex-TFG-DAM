// Campos de una macro, compartidos por el diálogo de crear y la ficha.

import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_switch.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/field_label.dart';
import '../../../data/models/home_item.dart';
import '../../../data/repositories/macro_repository.dart';
import '../power_command.dart';
import 'item_tile.dart';

const _maxNameLength = 50;

/// Lo que se está escribiendo en el formulario; con `macro` empieza con sus datos.
class MacroFormState {
  MacroFormState([Macro? macro])
    : name = TextEditingController(text: macro?.label),
      command = TextEditingController(text: macro?.command),
      kind = macro?.kind ?? MacroKind.bolt,
      confirm = macro?.confirm ?? false;

  final TextEditingController name;
  final TextEditingController command;
  MacroKind kind;
  bool confirm;

  /// Error del nombre: demasiado largo o igual que otro de [taken].
  String? nameError(Iterable<String> taken) {
    final value = name.text.trim();
    if (value.length > _maxNameLength) return 'Máximo $_maxNameLength caracteres';
    if (taken.any((other) => other.toLowerCase() == value.toLowerCase())) {
      return 'Ya hay un elemento con ese nombre';
    }
    return null;
  }

  bool isValid(Iterable<String> taken) =>
      name.text.trim().isNotEmpty && nameError(taken) == null && command.text.trim().isNotEmpty;

  MacroData get data =>
      (label: name.text.trim(), command: command.text.trim(), kind: kind, confirm: confirm);

  void dispose() {
    name.dispose();
    command.dispose();
  }
}

/// Nombre, comando, icono y si pide confirmación. [taken] son los nombres que no se pueden repetir.
class MacroFormFields extends StatelessWidget {
  const MacroFormFields({
    super.key,
    required this.form,
    required this.taken,
    required this.onChanged,
  });

  final MacroFormState form;
  final Iterable<String> taken;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        FieldLabel(
          label: 'Nombre',
          error: form.nameError(taken),
          child: AppTextField(
            controller: form.name,
            focusColor: t.accent,
            hint: 'Ej. Silenciar',
            onChanged: (_) => onChanged(),
          ),
        ),
        FieldLabel(
          label: 'Comando',
          error: isPowerCommand(form.command.text) ? kPowerWarning : null,
          child: AppTextField(
            controller: form.command,
            focusColor: t.accent,
            hint: 'Ej. pactl set-sink-mute @DEFAULT_SINK@ toggle',
            mono: true,
            onChanged: (_) => onChanged(),
          ),
        ),
        FieldLabel(
          label: 'Icono',
          child: Row(
            spacing: 10,
            children: [
              for (final kind in MacroKind.values)
                _IconOption(
                  kind: kind,
                  selected: kind == form.kind,
                  onTap: () {
                    form.kind = kind;
                    onChanged();
                  },
                ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    'Pedir confirmación',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: t.ink),
                  ),
                  Text(
                    'Pregunta antes de ejecutarla',
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                ],
              ),
            ),
            AppSwitch(
              value: form.confirm,
              label: 'Pedir confirmación',
              onChanged: (value) {
                form.confirm = value;
                onChanged();
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _IconOption extends StatelessWidget {
  const _IconOption({required this.kind, required this.selected, required this.onTap});

  final MacroKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: switch (kind) {
        MacroKind.volume => 'Volumen',
        MacroKind.lock => 'Candado',
        MacroKind.moon => 'Luna',
        MacroKind.bolt => 'Rayo',
      },
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: t.surface,
            border: Border.all(color: selected ? t.accent : t.border, width: selected ? 2 : 1),
          ),
          child: Center(child: AppIconView(iconFor(kind), color: t.accent, size: 22)),
        ),
      ),
    );
  }
}
