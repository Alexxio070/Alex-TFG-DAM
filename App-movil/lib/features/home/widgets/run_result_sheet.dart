// Hoja con el resultado de una macro que ha terminado.

import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/modal_card.dart';
import '../../../data/models/macro_run.dart';
import 'run_output.dart';

/// Muestra el nombre, el estado, la duración y la salida de [run] hasta que se cierra.
Future<void> showRunResultSheet(BuildContext context, MacroRun run) => showBottomCard(
  context,
  builder: (context) {
    final t = context.tokens;
    return Semantics(
      label: 'Resultado de ${run.macroLabel}',
      child: BottomSheetCard(
        bottomPadding: 20,
        children: [
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  run.macroLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: t.ink),
                ),
              ),
              Text(
                [
                  run.state.label,
                  if (run.end case final end?) formatDuration(end.difference(run.start)),
                ].join(' · '),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: runStateColor(context, run.state),
                ),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
            child: SingleChildScrollView(child: RunOutput(run.output ?? '')),
          ),
          AppButton(label: 'Cerrar', onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  },
);
