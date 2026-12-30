// Pantalla de Ajustes: unidades, métricas, terminal, apariencia y dispositivo.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_segmented.dart';
import '../../core/widgets/app_stepper.dart';
import '../../core/widgets/app_switch.dart';
import '../../core/widgets/confirm_card.dart';
import '../auth/auth_viewmodel.dart';
import '../auth/widgets/info_dialog.dart';
import '../notices/notice_help_view.dart';
import '../notices/notice_receiver.dart';
import '../notices/notice_status_viewmodel.dart';
import 'settings_viewmodel.dart';
import 'widgets/accent_sheet.dart';
import 'widgets/connection_fields.dart';
import 'widgets/settings_group.dart';
import 'widgets/terminal_preview.dart';

/// Muestra y cambia los ajustes de [SettingsViewModel] y la sesión de [AuthViewModel].
class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsViewModel>();
    final auth = context.watch<AuthViewModel>();
    final notices = context.watch<NoticeStatusViewModel>();
    final t = context.tokens;
    final fahrenheit = s.tempUnit == TempUnit.fahrenheit;
    final limit = fahrenheit
        ? '${formatNumber(s.tempUnit.fromCelsius(s.tempLimit.toDouble()), 0)} °F'
        : '${s.tempLimit} °C';
    final accentIndex = kAccentColors.indexOf(s.accent);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 40 + MediaQuery.paddingOf(context).bottom),
      children: [
        SettingsGroup(
          title: 'Unidades',
          children: [
            SettingsRow(
              label: 'Temperatura',
              trailing: AppSegmented<TempUnit>(
                label: 'Unidad de temperatura',
                value: s.tempUnit,
                onChanged: s.setTempUnit,
                options: const [(TempUnit.celsius, '°C'), (TempUnit.fahrenheit, '°F')],
              ),
            ),
            SettingsRow(
              label: 'Almacenamiento',
              sublabel: 'GB (base 10) o GiB (base 2)',
              trailing: AppSegmented<StorageUnit>(
                label: 'Unidad de almacenamiento',
                value: s.storageUnit,
                onChanged: s.setStorageUnit,
                options: const [(StorageUnit.gb, 'GB'), (StorageUnit.gib, 'GiB')],
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Métricas',
          children: [
            SettingsRow(
              label: 'Alerta de temperatura',
              sublabel: 'Resalta la temperatura si pasa del límite',
              trailing: AppSwitch(
                label: 'Alerta de temperatura',
                value: s.tempAlert,
                onChanged: s.setTempAlert,
              ),
            ),
            if (s.tempAlert)
              SettingsRow(
                label: 'Límite',
                trailing: AppStepper(
                  valueLabel: limit,
                  valueMinWidth: 64,
                  decreaseLabel: 'Bajar límite',
                  increaseLabel: 'Subir límite',
                  onDecrease: () => s.setTempLimit(s.tempLimit - 5),
                  onIncrease: () => s.setTempLimit(s.tempLimit + 5),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: 'Terminal',
          children: [
            SettingsRow(
              label: 'Tamaño de fuente',
              trailing: AppStepper(
                valueLabel: '${s.termFont} px',
                valueMinWidth: 56,
                decreaseLabel: 'Reducir fuente',
                increaseLabel: 'Aumentar fuente',
                onDecrease: () => s.setTermFont(s.termFont - 1),
                onIncrease: () => s.setTermFont(s.termFont + 1),
              ),
            ),
            SettingsRow(
              label: 'Ventana en el PC',
              sublabel: 'Abre también cada terminal nueva en el escritorio',
              trailing: AppSwitch(
                label: 'Ventana en el PC',
                value: s.termWindow,
                onChanged: s.setTermWindow,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: TerminalPreview(fontSize: s.termFont),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Avisos',
          children: [
            SettingsRow(
              label: 'Recibir avisos',
              sublabel: 'Mantiene la conexión con el PC aunque cierres la app',
              trailing: AppSwitch(
                label: 'Recibir avisos',
                value: s.receiveNotices,
                onChanged: (value) => _setReceiveNotices(context, value),
              ),
            ),
            if (s.receiveNotices) ...[
              if (notices.missingPermission case final missing?)
                SettingsRow(
                  label: 'Falta un permiso',
                  sublabel: missing,
                  trailing: _RowButton(label: 'Permitir', onPressed: notices.askPermission),
                ),
              SettingsRow(
                label: 'Si dejan de llegar',
                sublabel: 'Ajustes que evitan que el móvil cierre la app',
                trailing: _RowButton(label: 'Ver ayuda', onPressed: () => showNoticeHelp(context)),
              ),
            ],
          ],
        ),
        SettingsGroup(
          title: 'Macros',
          children: [
            SettingsRow(
              label: 'Notificar al terminar',
              sublabel: 'Se guarda, pero la app aún no envía notificaciones',
              trailing: AppSwitch(
                label: 'Notificar al terminar',
                value: s.notifyOnFinish,
                onChanged: s.setNotifyOnFinish,
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Apariencia',
          children: [
            SettingsRow(
              label: 'Tema',
              trailing: AppSegmented<bool>(
                label: 'Tema',
                value: s.dark,
                onChanged: s.setDark,
                options: const [(false, 'Claro'), (true, 'Oscuro')],
              ),
            ),
            SettingsRow(
              label: 'Color de acento',
              trailing: _AccentButton(
                color: s.accent,
                name: accentIndex >= 0 ? kAccentNames[accentIndex] : 'Personalizado',
                onTap: () => showAccentSheet(context, current: s.accent, onPick: s.setAccent),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: 'Dispositivo',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  const ConnectionFields(),
                  Divider(height: 1, color: t.border),
                  Text(
                    auth.stage == AuthStage.loggedIn
                        ? 'Este móvil tiene una sesión abierta con el PC.'
                        : 'Este móvil no tiene ninguna sesión abierta con el PC.',
                    style: TextStyle(fontSize: 13, color: t.muted),
                  ),
                  if (auth.stage == AuthStage.loggedIn)
                    AppButton(label: 'Cerrar sesión', onPressed: auth.logout),
                  AppButton(
                    label: 'Desemparejar',
                    fill: kRed,
                    onPressed: () => _confirmUnpair(context, auth),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _setReceiveNotices(BuildContext context, bool value) async {
    final receiver = context.read<NoticeReceiver>();
    if (!value) return receiver.disable();
    if (await receiver.enable() || !context.mounted) return;
    await showInfoDialog(
      context,
      'Para recibir avisos, permite las notificaciones de Sysmote en los ajustes de Android.',
    );
  }

  Future<void> _confirmUnpair(BuildContext context, AuthViewModel auth) {
    return showConfirmCard(
      context,
      title: '¿Desemparejar este móvil?',
      body: 'Dejarás de controlar el PC desde la app hasta que vuelvas a emparejarlos.',
      confirmLabel: 'Desemparejar',
      semanticsLabel: 'Desemparejar',
      onConfirm: auth.unpair,
    );
  }
}

class _RowButton extends StatelessWidget {
  const _RowButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 104,
    child: AppButton(label: label, onPressed: onPressed),
  );
}

class _AccentButton extends StatelessWidget {
  const _AccentButton({required this.color, required this.name, required this.onTap});

  final Color color;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: 'Cambiar color de acento',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: t.borderStrong),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 8, 0),
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                  ),
                  Text(
                    name,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: t.ink),
                  ),
                  AppIconView(AppIcon.chevronRight, color: t.ink, size: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
