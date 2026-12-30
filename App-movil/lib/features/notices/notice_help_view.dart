// Ayuda para que el fabricante del móvil no corte los avisos.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../data/models/brand_help.dart';
import '../../data/repositories/notice_service.dart';

/// Abre la ayuda de la marca de este móvil.
Future<void> showNoticeHelp(BuildContext context) async {
  final navigator = Navigator.of(context);
  final help = helpForManufacturer(await context.read<NoticeService>().manufacturer());
  await navigator.push(MaterialPageRoute<void>(builder: (_) => NoticeHelpView(help: help)));
}

/// Pasos de [help] y botones para abrir los ajustes que tocan.
class NoticeHelpView extends StatelessWidget {
  const NoticeHelpView({super.key, required this.help});

  final BrandHelp help;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final service = context.read<NoticeService>();
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Avisos en segundo plano',
            icon: AppIcon.close,
            iconLabel: 'Cerrar',
            onIcon: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 16 + MediaQuery.paddingOf(context).bottom),
              children: [
                Text(
                  'Algunos fabricantes cierran las apps para ahorrar batería. En ${help.name}:',
                  style: TextStyle(fontSize: 15, height: 1.45, color: t.ink),
                ),
                const SizedBox(height: 16),
                for (final (index, step) in help.steps.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      '${index + 1}. $step',
                      style: TextStyle(fontSize: 15, height: 1.45, color: t.ink),
                    ),
                  ),
                Text(
                  'Los nombres cambian según la versión del móvil. Aun así, puede haber cortes: los '
                  'avisos se guardan en el PC y llegan al volver a conectar.',
                  style: TextStyle(fontSize: 13, height: 1.45, color: t.muted),
                ),
                const SizedBox(height: 20),
                if (help.hasAutostartScreen) ...[
                  AppButton(
                    label: 'Abrir inicio automático',
                    fill: t.accent,
                    onPressed: service.openAutostartSettings,
                  ),
                  const SizedBox(height: 12),
                ],
                AppButton(label: 'Abrir ajustes de la app', onPressed: service.openAppSettings),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
