// Emparejar escaneando un QR, desde la bienvenida y desde Ajustes.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/confirm_card.dart';
import '../../data/models/pairing_data.dart';
import '../auth/auth_viewmodel.dart';
import '../settings/settings_viewmodel.dart';
import 'scan_view.dart';

/// Abre el escáner y usa la conexión del QR leído. Si ya hay un PC, pide confirmación antes de tocar
/// nada. Devuelve si se ha usado un QR.
Future<bool> scanAndPair(BuildContext context) async {
  final auth = context.read<AuthViewModel>();
  final settings = context.read<SettingsViewModel>();
  final data = await Navigator.of(context)
      .push(MaterialPageRoute<PairingData>(builder: (_) => const ScanView()));
  if (data == null || !context.mounted) return false;
  if (!auth.hasAgent) {
    await auth.pair(data);
    return true;
  }

  final same = settings.isCurrentAgent(data);
  var confirmed = false;
  await showConfirmCard(
    context,
    title: same ? '¿Actualizar la conexión?' : '¿Cambiar de PC?',
    body: same
        ? 'Es el PC que ya tienes emparejado. Se usará la dirección ${data.address}.'
        : 'Este móvil ya está emparejado con un PC. Se cerrará su sesión y se usará la conexión '
              'de este QR: ${data.address}.',
    confirmLabel: same ? 'Actualizar' : 'Cambiar',
    confirmColor: same ? settings.accent : null,
    onConfirm: () => confirmed = true,
  );
  if (confirmed) await auth.pair(data);
  return confirmed;
}
