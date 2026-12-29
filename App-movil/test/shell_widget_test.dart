// Tests de la estructura de la app: menú lateral, navegación y paso entre login y app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';

import 'fakes/fake_auth_repository.dart';
import 'helpers/app_harness.dart';

/// Monta la app sin sesión e inicia sesión desde el formulario.
Future<void> _entrar(WidgetTester tester, FakeAuthRepository repo) async {
  await startApp(tester, app(authRepository: repo));
  await tester.tap(find.text('Iniciar sesión'));
  await tester.pump();
  await tester.pump();

  await tester.enterText(find.byType(TextField).at(0), 'alex');
  await tester.enterText(find.byType(TextField).at(1), 'contraseña-valida');
  await tester.enterText(find.byType(TextField).at(2), 'Pixel 8');
  await tester.tap(find.text('Entrar'));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('arranca en Inicio con el drawer cerrado', (tester) async {
    await startApp(tester);

    expect(find.text('Inicio'), findsWidgets);
    expect(find.text('Conectado'), findsNothing);
  });

  testWidgets('el drawer cambia de sección y se cierra', (tester) async {
    await startApp(tester);

    await tester.tap(find.bySemanticsLabel('Abrir menú'));
    await tester.pumpAndSettle();
    expect(find.text('Conectado'), findsOneWidget);

    await tester.tap(find.text('Métricas'));
    await pumpFor(tester, 500);

    expect(find.text('Conectado'), findsNothing);
    expect(find.text('Métricas'), findsWidgets);
  });

  testWidgets('el engranaje abre Ajustes', (tester) async {
    await startApp(tester);

    await tester.tap(find.bySemanticsLabel('Abrir menú'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await tester.pumpAndSettle();

    expect(find.text('Ajustes'), findsWidgets);
  });

  testWidgets('el drawer se abre arrastrando desde el borde izquierdo', (tester) async {
    await startApp(tester);
    expect(find.text('Conectado'), findsNothing);

    await tester.dragFrom(const Offset(8, 300), const Offset(250, 0));
    await tester.pumpAndSettle();

    expect(find.text('Conectado'), findsOneWidget);
  });

  testWidgets('un arrastre corto desde el borde deja el drawer cerrado', (tester) async {
    await startApp(tester);

    await tester.dragFrom(const Offset(8, 300), const Offset(60, 0));
    await tester.pumpAndSettle();

    expect(find.text('Conectado'), findsNothing);
  });

  testWidgets('el drawer se cierra arrastrando hacia la izquierda', (tester) async {
    await startApp(tester);
    await tester.tap(find.bySemanticsLabel('Abrir menú'));
    await tester.pumpAndSettle();
    expect(find.text('Conectado'), findsOneWidget);

    await tester.dragFrom(const Offset(250, 300), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(find.text('Conectado'), findsNothing);
  });

  testWidgets('sin sesión, la app solo muestra el login', (tester) async {
    await startApp(tester, app(authRepository: FakeAuthRepository()));

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.bySemanticsLabel('Abrir menú'), findsNothing);
  });

  testWidgets('al iniciar sesión pasa a la app y al cerrarla vuelve al login', (tester) async {
    await _entrar(tester, FakeAuthRepository());

    expect(find.bySemanticsLabel('Abrir menú'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Abrir menú'));
    await pumpFor(tester, 500);
    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await pumpFor(tester, 600);
    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await pumpFor(tester, 300);
    await tester.ensureVisible(find.text('Cerrar sesión'));
    await pumpFor(tester, 300);
    await tester.tap(find.text('Cerrar sesión'));
    await pumpFor(tester, 300);

    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('si se cierra la sesión en el PC, vuelve sola a la bienvenida con aviso', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await _entrar(tester, repo);

    repo.closeSession();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Abrir menú'), findsNothing);
    expect(find.text(kSessionInvalidPopup), findsOneWidget);
  });

  testWidgets('el menú indica cuándo se pierde y se recupera la conexión', (tester) async {
    final repo = FakeAuthRepository();
    await _entrar(tester, repo);
    await tester.tap(find.bySemanticsLabel('Abrir menú'));
    await pumpFor(tester, 500);
    expect(find.text('Conectado'), findsOneWidget);

    repo.sinConexion = true;
    await pumpFor(tester, 10000);
    expect(find.text('Desconectado'), findsOneWidget);
    expect(find.text('Conectado'), findsNothing);

    repo.sinConexion = false;
    await pumpFor(tester, 10000);
    expect(find.text('Conectado'), findsOneWidget);
  });

  testWidgets('en segundo plano no comprueba la sesión y al volver lo hace al momento', (
    tester,
  ) async {
    final repo = FakeAuthRepository();
    await _entrar(tester, repo);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    final antes = repo.sessionCalls;

    await tester.pump(const Duration(seconds: 30));
    expect(repo.sessionCalls, antes);

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(repo.sessionCalls, antes + 1);
  });
}
