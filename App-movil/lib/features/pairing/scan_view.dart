// Escáner del QR de emparejamiento: abre la cámara y devuelve los datos ya validados.

import 'package:flutter/material.dart';
import 'package:flutter_zxing/scanner.dart';

import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_icon.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../data/models/pairing_data.dart';

const kScanHint = 'Apunta al QR que muestra la TUI del PC (tecla E).';
const kCameraDeniedMessage =
    'Sin permiso para usar la cámara. Actívalo en los ajustes de Android o escribe los datos a mano.';
const kCameraErrorMessage = 'No se puede usar la cámara. Escribe los datos a mano.';

/// Pantalla con la cámara. Se cierra con los [PairingData] del primer QR válido; con cualquier otro
/// avisa y sigue leyendo. La cámara solo está en uso mientras se ve esta pantalla.
class ScanView extends StatefulWidget {
  const ScanView({super.key});

  @override
  State<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<ScanView> {
  final _controller = ScannerController(formats: {BarcodeFormat.qrCode});
  String? _error;
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    try {
      final data = parsePairingUri(capture.barcode.text);
      _done = true;
      Navigator.of(context).pop(data);
    } on PairingException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Escanear QR',
            icon: AppIcon.close,
            iconLabel: 'Cerrar',
            onIcon: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: BarcodeScanner(
              controller: _controller,
              onDetect: _onDetect,
              placeholderBuilder: (_) => const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    error is CameraPermissionException ? kCameraDeniedMessage : kCameraErrorMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, height: 1.45, color: t.ink),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 16 + MediaQuery.paddingOf(context).bottom),
            child: Text(
              _error ?? kScanHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.45, color: _error == null ? t.muted2 : kRed),
            ),
          ),
        ],
      ),
    );
  }
}
