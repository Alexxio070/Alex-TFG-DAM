// Tests del escáner de QR y de sus botones en la bienvenida y en Ajustes, sin cámara: la lectura se
// simula llamando a lo que recibe el lector.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_zxing/scanner.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/app.dart';
import 'package:sysmote/data/models/auth.dart';
import 'package:sysmote/data/models/pairing_data.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/pairing/scan_view.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_auth_repository.dart';
import 'fakes/in_memory_token_storage.dart';
import 'helpers/app_harness.dart';

const _codigo = 'K7QX-M2PD-WWTR-4HNB';
final _qr =
    'sysmote://emparejar?v=1&dir=192.168.1.20:8443&huella=${'a' * 64}&iroh=${'b' * 64}'
    '&codigo=$_codigo';

/// Agente que no responde hasta que la app tiene la huella de su certificado, como el real.
class _SinHuella extends FakeAuthRepository {
  _SinHuella(
    this.tester, {
    super.configurado,
    super.registroAbierto,
    super.codigoRegistro,
    super.codigoCaducado,
  });

  final WidgetTester tester;

  @override
  Future<AgentStatus> status() async {
    if (_settings(tester).fingerprint.isEmpty) {
      throw AgentUnavailableException('x', cause: AgentUnavailableCause.fingerprint);
    }
    return super.status();
  }
}

Widget _appConSesion(FakeAuthRepository repo) =>
    app(authRepository: repo, tokenStorage: InMemoryTokenStorage()..write('token-fake'));

SettingsViewModel _settings(WidgetTester tester) =>
    tester.element(find.byType(SysmoteApp)).read<SettingsViewModel>();

AuthViewModel _auth(WidgetTester tester) =>
    tester.element(find.byType(SysmoteApp)).read<AuthViewModel>();

Future<void> _abrirEscaner(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Escanear QR'));
  await tester.pump();
  await tester.tap(find.text('Escanear QR'));
  await pumpFor(tester, 600);
  expect(find.byType(ScanView), findsOneWidget);
}

Future<void> _leer(WidgetTester tester, String text) async {
  const zero = Offset.zero;
  tester.widget<BarcodeScanner>(find.byType(BarcodeScanner)).onDetect!(
    BarcodeCapture(
      barcodes: [
        Barcode(
          format: BarcodeFormat.qrCode,
          text: text,
          bytes: Uint8List(0),
          position: const BarcodePosition(
            topLeft: zero,
            topRight: zero,
            bottomRight: zero,
            bottomLeft: zero,
          ),
        ),
      ],
      imageSize: const Size(100, 100),
      time: DateTime(2026),
    ),
  );
  await pumpFor(tester, 600);
}

void main() {
  Future<void> crearCuentaConQr(
    WidgetTester tester, {
    String codigo = _codigo,
    bool caducado = false,
  }) async {
    final repo = _SinHuella(
      tester,
      configurado: false,
      registroAbierto: true,
      codigoRegistro: codigo.replaceAll('-', ''),
      codigoCaducado: caducado,
    );
    await startApp(tester, app(authRepository: repo));
    await _abrirEscaner(tester);
    await _leer(tester, _qr);

    expect(find.text('Crear la cuenta'), findsOneWidget);
    expect(find.textContaining('ódigo de registro'), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.text('Crear cuenta'));
    await tester.pump();
    expect(find.text('Escribe el usuario y la contraseña.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'alex');
    await tester.enterText(find.byType(TextField).at(1), 'Clave1');
    await tester.tap(find.text('Crear cuenta'));
    await pumpFor(tester, 600);
  }

  testWidgets('una instalación nueva escanea y crea la cuenta sin ver el código', (tester) async {
    await crearCuentaConQr(tester);

    expect(_auth(tester).stage, AuthStage.loggedIn);
  });

  testWidgets('con un QR caducado pide otro, y al volver se puede escribir el código', (
    tester,
  ) async {
    await crearCuentaConQr(tester, caducado: true);

    expect(find.textContaining('El QR ha caducado. Genera otro'), findsOneWidget);
    await tester.tap(find.text('Volver'));
    await tester.pump();
    expect(find.text('Escanear QR'), findsOneWidget);
    await tester.tap(find.text('Registrar cuenta'));
    await pumpFor(tester, 600);
    expect(find.text('Código de registro'), findsOneWidget);
  });

  testWidgets('con un QR ya usado pide otro', (tester) async {
    await crearCuentaConQr(tester, codigo: 'AAAA-AAAA-AAAA-AAAA');

    expect(find.textContaining('El QR ya no es válido. Genera otro'), findsOneWidget);
  });

  testWidgets('un QR ajeno avisa, no cambia nada y deja seguir escaneando', (tester) async {
    await startApp(tester, app(authRepository: _SinHuella(tester)));
    await _abrirEscaner(tester);
    await _leer(tester, 'https://ejemplo.com');

    expect(find.text(kForeignQrMessage), findsOneWidget);
    expect(_settings(tester).fingerprint, isEmpty);
    await _leer(tester, _qr);
    expect(find.byType(ScanView), findsNothing);
    expect(_settings(tester).fingerprint, 'a' * 64);
  });

  testWidgets('al cerrar el escáner queda la entrada a mano', (tester) async {
    await startApp(tester, app(authRepository: _SinHuella(tester)));
    await _abrirEscaner(tester);
    await tester.tap(find.bySemanticsLabel('Cerrar'));
    await pumpFor(tester, 600);
    await tester.tap(find.text('Conectar con el agente'));
    await pumpFor(tester, 600);
    expect(find.text('Conexión con el PC'), findsOneWidget);
  });

  for (final (error, aviso) in const [
    (CameraPermissionException(), kCameraDeniedMessage),
    (CameraNotFoundException(), kCameraErrorMessage),
  ]) {
    testWidgets('${error.runtimeType} explica cómo seguir', (tester) async {
      await startApp(tester, app(authRepository: _SinHuella(tester)));
      await _abrirEscaner(tester);
      final scanner = tester.widget<BarcodeScanner>(find.byType(BarcodeScanner));
      final view = scanner.errorBuilder!(tester.element(find.byType(ScanView)), error);
      await tester.pumpWidget(MaterialApp(home: view));
      expect(find.text(aviso), findsOneWidget);
    });
  }

  testWidgets('emparejado: cancelar no toca la conexión ni la sesión', (tester) async {
    final repo = FakeAuthRepository.loggedIn();
    await openSection(tester, 'Ajustes', root: _appConSesion(repo));
    final antes = _settings(tester).agentAddress;
    await tester.scrollUntilVisible(
      find.text('Escanear QR'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _abrirEscaner(tester);
    await _leer(tester, _qr);

    expect(find.text('¿Cambiar de PC?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await pumpFor(tester, 600);
    expect(_settings(tester).agentAddress, antes);
    expect(_settings(tester).fingerprint, isEmpty);
    expect(_auth(tester).stage, AuthStage.loggedIn);
    expect(repo.logoutCalls, 0);
  });

  testWidgets('emparejado: al confirmar cierra la sesión y pide el login del nuevo', (
    tester,
  ) async {
    final repo = FakeAuthRepository.loggedIn();
    await openSection(tester, 'Ajustes', root: _appConSesion(repo));
    await tester.scrollUntilVisible(
      find.text('Escanear QR'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _abrirEscaner(tester);
    await _leer(tester, _qr);
    await tester.tap(find.text('Cambiar'));
    await pumpFor(tester, 600);

    expect(repo.logoutCalls, 1);
    expect(_auth(tester).stage, AuthStage.needsLogin);
    expect(_settings(tester).agentAddress, '192.168.1.20:8443');
  });
}
