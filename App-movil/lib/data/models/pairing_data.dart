// Datos de emparejamiento que lleva el QR de la TUI y su lectura.

import 'settings.dart';

const kForeignQrMessage = 'Este QR no es de Sysmote. Escanea el que muestra la TUI del PC.';
const kQrVersionMessage = 'Este QR es de otra versión de Sysmote. Actualiza la app y el agente.';
const kDamagedQrMessage = 'El QR de Sysmote no es válido. Genera otro en la TUI del PC.';

final _codeFormat = RegExp(r'^[A-Z2-7]{4}(-[A-Z2-7]{4}){3}$');

/// Conexión con un PC leída de su QR, ya validada.
class PairingData {
  const PairingData({required this.address, required this.fingerprint, this.irohId, this.code});

  final String address;
  final String fingerprint;
  final String? irohId;

  /// Código de registro de un solo uso; `null` en el QR de volver a emparejar.
  final String? code;
}

/// El texto escaneado no sirve para emparejar; [message] dice por qué.
class PairingException implements Exception {
  PairingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lee `sysmote://emparejar?v=1&dir=…&huella=…[&iroh=…][&codigo=…]` o lanza [PairingException].
PairingData parsePairingUri(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || !uri.isScheme('sysmote') || uri.host != 'emparejar') {
    throw PairingException(kForeignQrMessage);
  }
  final Map<String, String> params;
  try {
    params = uri.queryParameters;
  } on Exception {
    throw PairingException(kDamagedQrMessage);
  } on ArgumentError {
    throw PairingException(kDamagedQrMessage);
  }
  if (params['v'] != '1') throw PairingException(kQrVersionMessage);
  final address = params['dir'] ?? '';
  final fingerprint = params['huella'] ?? '';
  final irohId = params['iroh'];
  final code = params['codigo'];
  if (!isValidAgentAddress(address) ||
      !isValidFingerprint(fingerprint) ||
      (irohId != null && !isValidIrohId(irohId)) ||
      (code != null && !_codeFormat.hasMatch(code))) {
    throw PairingException(kDamagedQrMessage);
  }
  return PairingData(
    address: address,
    fingerprint: fingerprint.toLowerCase(),
    irohId: irohId?.toLowerCase(),
    code: code,
  );
}
