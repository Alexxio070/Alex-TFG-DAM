// Formulario para crear o editar una nota.

import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/confirm_card.dart';
import '../../core/widgets/field_label.dart';
import '../../data/models/note.dart';
import '../../data/repositories/auth_repository.dart';
import '../../core/widgets/app_top_bar.dart';
import 'notes_viewmodel.dart';

// El límite que admite el agente.
const _maxLength = 10000;

/// Crea una nota nueva, vacía o con [initialText], o edita [note] y permite borrarla. Al guardar, la
/// ruta devuelve `true`.
class NoteFormView extends StatefulWidget {
  const NoteFormView({super.key, required this.vm, this.note, this.initialText = ''});

  final NotesViewModel vm;
  final Note? note;
  final String initialText;

  @override
  State<NoteFormView> createState() => _NoteFormViewState();
}

class _NoteFormViewState extends State<NoteFormView> {
  late final _content = TextEditingController(text: widget.note?.content ?? widget.initialText);
  bool _saving = false;
  String? _error;

  bool get _editing => widget.note != null;
  String get _text => _content.text.trim();
  bool get _tooLong => _text.runes.length > _maxLength;
  bool get _valid => _text.isNotEmpty && !_tooLong;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.vm.save(id: widget.note?.id, content: _text);
      if (mounted) navigator.pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = agentErrorText(error);
        });
      }
    }
  }

  Future<void> _confirmDelete() {
    final navigator = Navigator.of(context);
    final id = widget.note!.id;
    return showConfirmCard(
      context,
      title: '¿Eliminar esta nota?',
      body: 'También dejará de estar en el PC.',
      confirmLabel: 'Eliminar',
      semanticsLabel: 'Eliminar nota',
      onConfirm: () async {
        try {
          await widget.vm.delete(id);
          if (mounted) navigator.pop();
        } catch (error) {
          if (mounted) setState(() => _error = agentErrorText(error));
        }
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
            title: _editing ? 'Editar nota' : 'Nueva nota',
            icon: AppIcon.close,
            iconLabel: 'Cerrar sin guardar',
            onIcon: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  FieldLabel(
                    label: 'Contenido',
                    child: AppTextField(
                      controller: _content,
                      focusColor: t.accent,
                      multiline: true,
                      autofocus: !_editing,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  if (_tooLong ? 'Máximo $_maxLength caracteres' : _error case final error?)
                    Text(error, style: const TextStyle(fontSize: 12, color: kRed)),
                  const SizedBox(height: 4),
                  Row(
                    spacing: 12,
                    children: [
                      if (_editing)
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
                          onPressed: _valid && !_saving ? _save : null,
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
