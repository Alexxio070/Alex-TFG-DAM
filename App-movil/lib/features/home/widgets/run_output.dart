// Resultado de una ejecución, compartido por el historial y la hoja que sale al terminar.

import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../data/models/macro_run.dart';

// Lo que guarda el agente del final de la salida.
const _maxSavedOutput = 2000;

Color runStateColor(BuildContext context, RunState state) => switch (state) {
  RunState.error => kRed,
  RunState.ok => context.tokens.accent,
  _ => context.tokens.muted2,
};

/// Salida de un comando. Las líneas no se parten, para conservar las tablas: se desplazan a los
/// lados.
class RunOutput extends StatelessWidget {
  const RunOutput(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (text.isEmpty) {
      return Text('Sin salida', style: TextStyle(fontSize: 14, color: t.muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (text.length >= _maxSavedOutput)
          Text(
            'La salida es larga: solo se guarda el final',
            style: TextStyle(fontSize: 12, color: t.muted2),
          ),
        Container(
          decoration: BoxDecoration(
            color: kTerminalBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              text,
              style: const TextStyle(
                fontFamily: kMonoFont,
                fontSize: 12,
                height: 1.5,
                color: kTerminalForeground,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
