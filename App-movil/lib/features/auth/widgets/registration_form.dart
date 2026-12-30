// Formulario para crear la cuenta del agente la primera vez.

import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/field_label.dart';
import '../../../data/device_name.dart';
import '../auth_viewmodel.dart';
import 'auth_banner.dart';

/// Usuario y contraseña, y «Volver» a la bienvenida. Pide el código de registro de la TUI solo si
/// no ha llegado con el QR.
class RegistrationForm extends StatefulWidget {
  const RegistrationForm({super.key, required this.vm, required this.onPopup});

  final AuthViewModel vm;

  /// Muestra el popup que devuelve el registro cuando otro móvil se ha adelantado.
  final void Function(String message) onPopup;

  @override
  State<RegistrationForm> createState() => _RegistrationFormState();
}

class _RegistrationFormState extends State<RegistrationForm> {
  late final _codigoQr = widget.vm.takeRegistrationCode();
  final _codigo = TextEditingController();
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  var _dispositivo = kDefaultDeviceName;
  String? _aviso;

  @override
  void initState() {
    super.initState();
    readDeviceName().then((name) => _dispositivo = name);
  }

  @override
  void dispose() {
    _codigo.dispose();
    _usuario.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  void _submit() {
    final codigo = _codigoQr ?? _codigo.text.trim();
    if (codigo.isEmpty || _usuario.text.trim().isEmpty || _contrasena.text.isEmpty) {
      setState(
        () => _aviso = _codigoQr == null
            ? 'Escribe el código, el usuario y la contraseña.'
            : 'Escribe el usuario y la contraseña.',
      );
      return;
    }
    setState(() => _aviso = null);
    widget.vm
        .register(
          codigo: codigo,
          escaneado: _codigoQr != null,
          usuario: _usuario.text.trim(),
          contrasena: _contrasena.text,
          dispositivo: _dispositivo,
        )
        .then((popup) {
          if (popup != null) widget.onPopup(popup);
        });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final vm = widget.vm;
    final busy = vm.stage == AuthStage.registering;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Text(
            'Crear la cuenta',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: t.ink),
          ),
          if (_codigoQr == null) ...[
            AuthBanner(
              text: 'Pulsa E en la TUI del PC para ver el código de registro.',
              color: t.muted2,
            ),
            FieldLabel(
              label: 'Código de registro',
              child: AppTextField(
                controller: _codigo,
                focusColor: t.accent,
                mono: true,
                autofocus: true,
                hint: 'K7QX-M2PD-9WTR-4HNB',
              ),
            ),
          ],
          FieldLabel(
            label: 'Usuario',
            child: AppTextField(
              controller: _usuario,
              focusColor: t.accent,
              autofocus: _codigoQr != null,
            ),
          ),
          FieldLabel(
            label: 'Contraseña',
            child: AppTextField(controller: _contrasena, focusColor: t.accent, obscureText: true),
          ),
          if (_aviso ?? vm.error case final message?)
            Text(message, style: const TextStyle(fontSize: 13, color: kRed)),
          AppButton(
            label: busy ? 'Creando…' : 'Crear cuenta',
            fill: t.accent,
            onPressed: busy ? null : _submit,
          ),
          AppButton(label: 'Volver', onPressed: widget.vm.backToWelcome),
        ],
      ),
    );
  }
}
