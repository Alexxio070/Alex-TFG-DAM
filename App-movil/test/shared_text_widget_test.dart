// Tests de «Compartir con…»: el texto de otra app abre una nota nueva y no se pierde.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/auth/login_view.dart';
import 'package:sysmote/features/notes/note_form_view.dart';

import 'fakes/fake_auth_repository.dart';
import 'fakes/fake_notes_repository.dart';
import 'fakes/fake_shared_text_source.dart';
import 'helpers/app_harness.dart';

const _enlace = 'https://sysmote.example/articulo';

void main() {
  late FakeSharedTextSource compartido;
  late FakeNotesRepository notas;

  setUp(() {
    compartido = FakeSharedTextSource();
    notas = FakeNotesRepository();
  });

  Finder formulario(String texto) => find.descendant(
    of: find.byType(NoteFormView),
    matching: find.widgetWithText(TextField, texto),
  );
  Finder enLista(String texto) => find.textContaining(texto, findRichText: true);
  Future<int> guardadas(String texto) async =>
      (await notas.list()).where((n) => n.content == texto).length;

  Future<void> abrir(WidgetTester tester, String seccion) => openSection(
    tester,
    seccion,
    root: app(sharedTextSource: compartido, notesRepository: notas),
  );

  Future<void> compartir(WidgetTester tester, String texto) async {
    compartido.share(texto);
    await pumpFor(tester, 1000);
  }

  testWidgets('con la app cerrada, al abrirse muestra la nota y no la guarda sola', (tester) async {
    compartido.share(_enlace);
    await startApp(tester, app(sharedTextSource: compartido, notesRepository: notas));
    await pumpFor(tester, 1000);

    expect(find.text('Nueva nota'), findsOneWidget);
    expect(formulario(_enlace), findsOneWidget);
    expect(await guardadas(_enlace), 0);
  });

  testWidgets('con la app abierta guarda la nota y se queda en Notas', (tester) async {
    await abrir(tester, 'Métricas');
    await compartir(tester, _enlace);
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 1000);

    expect(find.byType(NoteFormView), findsNothing);
    expect(find.text('Buscar notas'), findsOneWidget);
    expect(enLista(_enlace), findsOneWidget);
    expect(await guardadas(_enlace), 1);
  });

  testWidgets('estando ya en Notas, la lista muestra la nueva', (tester) async {
    await abrir(tester, 'Notas');
    await compartir(tester, _enlace);
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 1000);

    expect(enLista(_enlace), findsOneWidget);
  });

  testWidgets('cerrar sin guardar descarta el texto y vuelve a donde estaba', (tester) async {
    await abrir(tester, 'Ajustes');
    await compartir(tester, _enlace);
    await tester.tap(find.bySemanticsLabel('Cerrar sin guardar'));
    await pumpFor(tester, 1000);

    expect(find.byType(NoteFormView), findsNothing);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(await guardadas(_enlace), 0);

    await compartir(tester, _enlace);
    expect(formulario(_enlace), findsOneWidget);
  });

  testWidgets('no pierde otra nota a medio escribir', (tester) async {
    await abrir(tester, 'Notas');
    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    await tester.enterText(find.byType(TextField).last, 'a medias');
    await compartir(tester, _enlace);
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 1000);

    expect(formulario('a medias'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 1000);
    expect(await guardadas('a medias'), 1);
    expect(await guardadas(_enlace), 1);
  });

  testWidgets('si el PC no responde, el formulario sigue abierto con el texto', (tester) async {
    await abrir(tester, 'Ajustes');
    notas.error = AgentUnavailableException('El agente no respondió a tiempo');
    await compartir(tester, _enlace);
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 1000);

    expect(formulario(_enlace), findsOneWidget);
    expect(find.textContaining('no respondió a tiempo'), findsOneWidget);
  });

  testWidgets('un texto demasiado largo avisa, no se recorta ni se guarda', (tester) async {
    await abrir(tester, 'Ajustes');
    await compartir(tester, 'a' * 10001);

    expect(find.text('Máximo 10000 caracteres'), findsOneWidget);
    expect(formulario('a' * 10001), findsOneWidget);
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 300);
    expect(find.byType(NoteFormView), findsOneWidget);
  });

  Future<void> iniciarSesion(WidgetTester tester) async {
    await tester.tap(find.text('Iniciar sesión'));
    await pumpFor(tester, 300);
    await tester.enterText(find.byType(TextField).at(0), 'alex');
    await tester.enterText(find.byType(TextField).at(1), 'contraseña-valida');
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await pumpFor(tester, 800);
  }

  testWidgets('sin sesión pide el login y después abre la nota', (tester) async {
    await startApp(
      tester,
      app(
        sharedTextSource: compartido,
        notesRepository: notas,
        authRepository: FakeAuthRepository(),
      ),
    );
    await compartir(tester, _enlace);
    expect(find.byType(LoginView), findsOneWidget);
    expect(find.byType(NoteFormView), findsNothing);

    await iniciarSesion(tester);
    expect(formulario(_enlace), findsOneWidget);
  });

  testWidgets('si la sesión se pierde al guardar, el texto vuelve tras el login', (tester) async {
    await startApp(
      tester,
      app(
        sharedTextSource: compartido,
        notesRepository: notas,
        authRepository: FakeAuthRepository(),
      ),
    );
    await pumpFor(tester, 300);
    await iniciarSesion(tester);
    await compartir(tester, _enlace);
    notas.error = NotAuthenticatedException();
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 1000);
    expect(find.byType(LoginView), findsOneWidget);

    notas.error = null;
    await tester.tap(find.text('Aceptar'));
    await pumpFor(tester, 400);
    await iniciarSesion(tester);
    expect(formulario(_enlace), findsOneWidget);
  });
}
