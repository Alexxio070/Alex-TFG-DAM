// Tests de la pantalla de Notas: listar, crear, editar, borrar, buscar y copiar.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/models/note.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/data/repositories/notes_repository.dart';
import 'package:sysmote/features/auth/login_view.dart';
import 'package:sysmote/features/notes/note_form_view.dart';

import 'fakes/fake_notes_repository.dart';
import 'helpers/app_harness.dart';

void main() {
  Future<void> openNotes(WidgetTester tester, {NotesRepository? repository}) =>
      openSection(tester, 'Notas', root: app(notesRepository: repository));

  Finder note(String text) => find.textContaining(text, findRichText: true);
  Finder formField() =>
      find.descendant(of: find.byType(NoteFormView), matching: find.byType(TextField));

  testWidgets('lista las notas de ejemplo con su origen', (tester) async {
    await openNotes(tester);

    expect(note('docs.flutter.dev'), findsOneWidget);
    expect(note('systemctl restart nginx'), findsOneWidget);
    expect(find.textContaining('Desde el PC'), findsOneWidget);
    expect(find.textContaining('Desde el móvil'), findsNWidgets(2));
  });

  testWidgets('crea una nota y la muestra en la lista', (tester) async {
    await openNotes(tester);

    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    expect(find.text('Nueva nota'), findsOneWidget);

    await tester.enterText(formField(), 'Comprar cable HDMI');
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 600);

    expect(note('Comprar cable HDMI'), findsOneWidget);
  });

  testWidgets('no permite guardar una nota vacía', (tester) async {
    await openNotes(tester);

    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 300);

    expect(find.text('Nueva nota'), findsOneWidget);
  });

  testWidgets('edita una nota existente', (tester) async {
    await openNotes(tester);

    await tester.tap(find.bySemanticsLabel('Editar nota').first);
    await pumpFor(tester, 500);
    expect(find.text('Editar nota'), findsOneWidget);

    await tester.enterText(formField(), 'texto cambiado');
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 600);

    expect(note('texto cambiado'), findsOneWidget);
  });

  testWidgets('elimina una nota tras confirmar', (tester) async {
    await openNotes(tester);

    await tester.tap(find.bySemanticsLabel('Editar nota').first);
    await pumpFor(tester, 500);
    await tester.tap(find.text('Eliminar'));
    await pumpFor(tester, 200);
    expect(find.text('¿Eliminar esta nota?'), findsOneWidget);

    await tester.tap(find.text('Eliminar').last);
    await pumpFor(tester, 600);

    expect(note('docs.flutter.dev'), findsNothing);
  });

  testWidgets('filtra al buscar', (tester) async {
    await openNotes(tester);

    await tester.enterText(find.byType(TextField), 'nginx');
    await pumpFor(tester, 500);

    expect(note('systemctl restart nginx'), findsOneWidget);
    expect(note('docs.flutter.dev'), findsNothing);
  });

  testWidgets('avisa cuando la búsqueda no tiene resultados', (tester) async {
    await openNotes(tester);

    await tester.enterText(find.byType(TextField), 'zzz');
    await pumpFor(tester, 500);

    expect(find.text('Sin resultados para «zzz»'), findsOneWidget);
  });

  testWidgets('copiar muestra el aviso', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    await openNotes(tester);

    await tester.tap(find.bySemanticsLabel('Copiar nota').first);
    await pumpFor(tester, 200);

    expect(find.text('Copiado'), findsOneWidget);
    await pumpFor(tester, 2500);
  });

  testWidgets('si falla el guardado dice el motivo, conserva lo escrito y deja reintentar', (
    tester,
  ) async {
    final notes = FakeNotesRepository();
    await openNotes(tester, repository: notes);

    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    await tester.enterText(formField(), 'Comprar cable HDMI');
    await tester.pump();
    notes.error = AgentUnavailableException('El PC no responde');
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 400);

    expect(find.text('El PC no responde'), findsOneWidget);
    expect(find.text('Comprar cable HDMI'), findsOneWidget);

    notes.error = null;
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 600);

    expect(find.byType(NoteFormView), findsNothing);
    expect(note('Comprar cable HDMI'), findsOneWidget);
  });

  testWidgets('no deja guardar una nota más larga de lo que admite el agente', (tester) async {
    final notes = FakeNotesRepository();
    await openNotes(tester, repository: notes);

    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    await tester.enterText(formField(), 'a' * 10001);
    await tester.pump();
    expect(find.text('Máximo 10000 caracteres'), findsOneWidget);
    await tester.tap(find.text('Guardar'), warnIfMissed: false);
    await pumpFor(tester, 300);

    expect(await notes.list(), hasLength(3));
  });

  testWidgets('si no se pueden cargar dice el motivo, no que no haya notas', (tester) async {
    final notes = FakeNotesRepository()..error = AgentUnavailableException('El PC no responde');
    await openNotes(tester, repository: notes);

    expect(find.text('El PC no responde'), findsOneWidget);
    expect(find.text('Aún no hay notas'), findsNothing);

    notes.error = null;
    await tester.tap(find.text('Reintentar'));
    await pumpFor(tester, 200);

    expect(find.text('El PC no responde'), findsNothing);
    expect(note('docs.flutter.dev'), findsOneWidget);
  });

  testWidgets('deslizar recarga, también con la lista vacía', (tester) async {
    final notes = FakeNotesRepository();
    for (final id in [1, 2, 3]) {
      await notes.delete(id);
    }
    await openNotes(tester, repository: notes);
    expect(find.text('Aún no hay notas'), findsOneWidget);

    await notes.create('Desde fuera');
    await tester.fling(find.text('Aún no hay notas'), const Offset(0, 400), 1000);
    await pumpFor(tester, 1500);

    expect(note('Desde fuera'), findsOneWidget);
  });

  testWidgets('vuelve a pedir las notas cada vez que se entra', (tester) async {
    final notes = FakeNotesRepository();
    await openNotes(tester, repository: notes);
    await notes.create('Desde fuera');

    for (final section in ['Avisos', 'Notas']) {
      await tester.tap(find.bySemanticsLabel('Abrir menú'));
      await pumpFor(tester, 500);
      await tester.tap(find.bySemanticsLabel(section));
      await pumpFor(tester, 600);
    }

    expect(note('Desde fuera'), findsOneWidget);
  });

  testWidgets('perder la sesión al guardar lleva al login', (tester) async {
    final notes = FakeNotesRepository();
    await openNotes(tester, repository: notes);

    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    await tester.enterText(formField(), 'Comprar cable HDMI');
    await tester.pump();
    notes.error = SessionExpiredException();
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 600);

    expect(find.byType(LoginView), findsOneWidget);
  });

  testWidgets('no deja guardar dos veces mientras la primera está en marcha', (tester) async {
    final notes = _FailingNotesRepository();
    await openNotes(tester, repository: notes);

    await tester.tap(find.bySemanticsLabel('Nueva nota'));
    await pumpFor(tester, 500);
    await tester.enterText(formField(), 'Comprar cable HDMI');
    await tester.pump();

    await tester.tap(find.text('Guardar'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await pumpFor(tester, 400);

    expect(notes.createCalls, 1);
  });
}

class _FailingNotesRepository implements NotesRepository {
  final _notes = FakeNotesRepository();
  int createCalls = 0;

  @override
  Future<List<Note>> list({String query = ''}) => _notes.list(query: query);

  @override
  Future<void> create(String content) async {
    createCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    throw Exception('fallo simulado');
  }

  @override
  Future<void> update(int id, String content) => _notes.update(id, content);

  @override
  Future<void> delete(int id) => _notes.delete(id);
}
