// Tests de la pantalla de Inicio: ejecutar y crear macros, y arrastrar a carpetas y a la papelera.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/app.dart';
import 'package:sysmote/data/models/home_item.dart';
import 'package:sysmote/data/models/macro_run.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/data/repositories/auth_repository.dart';
import 'package:sysmote/data/repositories/terminal_repository.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/home/power_command.dart';
import 'package:sysmote/features/home/widgets/item_tile.dart';
import 'package:sysmote/features/home/widgets/trash_indicator.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_macro_repository.dart';
import 'fakes/fake_terminal_repository.dart';
import 'helpers/app_harness.dart';

void main() {
  late FakeMacroRepository repo;
  late FakeTerminalRepository terminals;

  setUp(() {
    repo = FakeMacroRepository();
    terminals = FakeTerminalRepository()..sessions.add('t1');
  });

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await startApp(tester, app(macroRepository: repo, terminalRepository: terminals));
    await tester.pumpAndSettle();
  }

  Offset tileCenter(WidgetTester tester, String label) =>
      tester.getCenter(find.ancestor(of: find.text(label), matching: find.byType(ItemTile)).first);

  Offset trashCenter(WidgetTester tester) => tester.getCenter(find.byType(TrashIndicator));

  // Mantiene pulsada la ficha [label] hasta levantarla y la suelta en [target],
  // que se calcula ya con el arrastre en marcha (la papelera solo aparece entonces).
  Future<void> dragTile(WidgetTester tester, String label, Offset Function() target) async {
    final gesture = await tester.startGesture(tileCenter(tester, label));
    await tester.pump(const Duration(milliseconds: 450));
    await gesture.moveTo(target());
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Future<void> makeFolder(WidgetTester tester) =>
      dragTile(tester, 'Silenciar', () => tileCenter(tester, 'Bloquear'));

  Future<void> dragFolderToTrash(WidgetTester tester) =>
      dragTile(tester, 'Carpeta', () => trashCenter(tester));

  Future<void> hold(WidgetTester tester, String label) async {
    final gesture = await tester.startGesture(tileCenter(tester, label));
    await pumpFor(tester, 1600);
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('pide el aviso al terminar solo si está activado en Ajustes', (tester) async {
    await pumpHome(tester);
    final context = tester.element(find.byType(SysmoteApp));
    final settings = Provider.of<SettingsViewModel>(context, listen: false);

    for (final notify in [false, true]) {
      await settings.setNotifyOnFinish(notify);
      await tester.tap(find.text('Silenciar'));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
    }

    expect(repo.notified, [false, true]);
  });

  testWidgets('una macro rápida se queda en Inicio y enseña lo que ha escrito', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('Silenciar'));
    await tester.pump();
    expect(find.text('Ejecutando «Silenciar»'), findsOneWidget);

    await pumpFor(tester, 600);
    expect(find.text('«Silenciar» ha terminado'), findsOneWidget);
    expect(find.text('Correcta · 3,0 s'), findsOneWidget);
    expect(find.text('hecho'), findsOneWidget);
    expect(repo.windows, [false]);
    await tester.pumpAndSettle(const Duration(seconds: 3));

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('hecho'), findsNothing);
    expect(find.text('Bloquear'), findsOneWidget);
  });

  testWidgets('una macro que no escribe nada solo avisa de que ha terminado', (tester) async {
    repo.output = '';
    await pumpHome(tester);

    await tester.tap(find.text('Silenciar'));
    await pumpFor(tester, 700);

    expect(find.text('«Silenciar» ha terminado'), findsOneWidget);
    expect(find.text('Cerrar'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('una macro lenta enseña lo que ha escrito al cerrarse su terminal', (tester) async {
    repo.result = RunState.running;
    await pumpHome(tester);
    await tester.tap(find.text('Silenciar'));
    await pumpFor(tester, 700);
    expect(find.text('Cerrar'), findsNothing);

    final run = repo.history.single;
    repo.history[0] = MacroRun(
      id: run.id,
      macroLabel: run.macroLabel,
      command: run.command,
      start: run.start,
      end: run.start.add(const Duration(seconds: 125)),
      state: RunState.ok,
      exitCode: 0,
      output: 'por fin',
    );
    terminals.links.last.end(TerminalClosedException());
    await pumpFor(tester, 500);

    expect(find.text('Correcta · 2 min 5 s'), findsOneWidget);
    expect(find.text('por fin'), findsOneWidget);
    await pumpFor(tester, 5000);
  });

  for (final state in [RunState.running, RunState.error]) {
    testWidgets('si la macro queda en «${state.label}», se abre su terminal', (tester) async {
      repo.result = state;
      await pumpHome(tester);

      await tester.tap(find.text('Silenciar'));
      await pumpFor(tester, 700);

      expect(find.bySemanticsLabel('Cerrar Silenciar'), findsOneWidget);
      await pumpFor(tester, 5000);
    });
  }

  testWidgets('si el agente no puede ejecutarla, lo dice y sigue en Inicio', (tester) async {
    await pumpHome(tester);
    repo.error = AgentErrorException('Ya hay 6 terminales abiertas en el PC');

    await tester.tap(find.text('Silenciar'));
    await pumpFor(tester, 600);

    expect(find.text('Ya hay 6 terminales abiertas en el PC'), findsOneWidget);
    expect(find.text('Bloquear'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('una macro que apaga el PC avisa siempre antes de ejecutarse', (tester) async {
    repo.items = const [Macro(id: 'm1', label: 'Apagar', command: 'systemctl poweroff')];
    await pumpHome(tester);

    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();

    expect(find.text(kPowerWarning), findsOneWidget);
    expect(repo.history, isEmpty);
    await tester.tap(find.text('Ejecutar'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(repo.history.single.command, 'systemctl poweroff');
  });

  testWidgets('en un móvil pequeño y con el teclado abierto se puede crear una macro', (
    tester,
  ) async {
    await pumpHome(tester);
    tester.view.physicalSize = const Size(360, 640) * tester.view.devicePixelRatio;
    tester.view.viewInsets = FakeViewPadding(bottom: 260 * tester.view.devicePixelRatio);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Añadir macro'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Apagar');
    await tester.enterText(find.byType(TextField).at(1), 'poweroff');
    await tester.pumpAndSettle();
    expect(find.text(kPowerWarning), findsOneWidget);
    await tester.ensureVisible(find.text('Crear'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect((repo.items.last as Macro).command, 'poweroff');
  });

  testWidgets('si no se puede cargar la cuadrícula, se puede reintentar', (tester) async {
    repo.error = AgentErrorException('Sin conexión');
    await pumpHome(tester);
    expect(find.text('Sin conexión'), findsOneWidget);

    repo.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Silenciar'), findsOneWidget);
  });

  testWidgets('sin macros explica cómo crear la primera', (tester) async {
    repo.items = [];
    await pumpHome(tester);
    expect(find.textContaining('Pulsa «+»'), findsOneWidget);
  });

  testWidgets('mantener pulsada una macro abre su ficha y permite editarla', (tester) async {
    await pumpHome(tester);
    await hold(tester, 'Silenciar');

    await tester.enterText(find.byType(TextField).at(0), 'Bloquear');
    await tester.pump();
    expect(find.text('Ya hay un elemento con ese nombre'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Callar');
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Callar'), findsOneWidget);
    expect((repo.items.first as Macro).label, 'Callar');
  });

  testWidgets('una macro de una carpeta se elimina desde su ficha', (tester) async {
    await pumpHome(tester);
    await makeFolder(tester);
    await tester.tap(find.text('Carpeta'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Silenciar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();

    expect((repo.items.first as Folder).children.map((m) => m.label), ['Bloquear']);
  });

  testWidgets('el historial muestra cada ejecución con su salida y se puede borrar', (
    tester,
  ) async {
    repo.output = 'línea uno';
    await pumpHome(tester);
    await repo.run('m1', window: false, notify: false);
    repo.result = RunState.error;
    await repo.run('m2', window: false, notify: false);

    await tester.tap(find.bySemanticsLabel('Historial de macros'));
    await tester.pumpAndSettle();
    expect(find.text('Correcta'), findsOneWidget);
    await tester.tap(find.text('Error'));
    await tester.pumpAndSettle();
    expect(find.text('Error (código 1)'), findsOneWidget);
    expect(find.text('línea uno'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Borrar del historial'));
    await tester.pumpAndSettle();
    expect(repo.history.single.macroLabel, 'Silenciar');

    await tester.tap(find.bySemanticsLabel('Vaciar historial'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vaciar'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no se ha ejecutado nada'), findsOneWidget);
  });

  testWidgets('crea una macro desde el botón añadir', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.bySemanticsLabel('Añadir macro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Reiniciar');
    await tester.enterText(find.byType(TextField).at(1), 'systemctl reboot');
    await tester.pump();
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(find.text('Reiniciar'), findsOneWidget);
  });

  testWidgets('no deja crear una macro con un nombre repetido', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.bySemanticsLabel('Añadir macro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Silenciar');
    await tester.enterText(find.byType(TextField).at(1), 'otro comando');
    await tester.pump();

    expect(find.text('Ya hay un elemento con ese nombre'), findsOneWidget);

    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(find.text('Nueva macro'), findsOneWidget);
  });

  testWidgets('elige un icono para la macro nueva', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.bySemanticsLabel('Añadir macro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Modo avión');
    await tester.enterText(find.byType(TextField).at(1), 'nmcli radio all off');
    await tester.tap(find.bySemanticsLabel('Candado'));
    await tester.pump();
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(find.text('Modo avión'), findsOneWidget);
  });

  testWidgets('arrastrar una macro a la papelera la elimina', (tester) async {
    await pumpHome(tester);

    await dragTile(tester, 'Silenciar', () => trashCenter(tester));

    expect(find.text('Silenciar'), findsNothing);
  });

  testWidgets('soltar una macro sobre otra crea una carpeta', (tester) async {
    await pumpHome(tester);

    await makeFolder(tester);

    expect(find.text('Carpeta'), findsOneWidget);
    expect(find.text('2 macros'), findsOneWidget);
  });

  testWidgets('arrastrar una carpeta con macros a la papelera pregunta qué hacer', (tester) async {
    await pumpHome(tester);
    await makeFolder(tester);

    await dragFolderToTrash(tester);

    expect(find.text('¿Qué hacer con «Carpeta»?'), findsOneWidget);
    expect(find.text('Tiene 2 macros dentro.'), findsOneWidget);
  });

  testWidgets('mover a Sin grupo deshace la carpeta y conserva las macros', (tester) async {
    await pumpHome(tester);
    await makeFolder(tester);

    await dragFolderToTrash(tester);
    await tester.tap(find.text('Mover a Sin grupo'));
    await tester.pumpAndSettle();

    expect(find.text('Carpeta'), findsNothing);
    expect(find.text('Silenciar'), findsOneWidget);
    expect(find.text('Bloquear'), findsOneWidget);
  });

  testWidgets('borrar en el diálogo elimina la carpeta y sus macros', (tester) async {
    await pumpHome(tester);
    await makeFolder(tester);

    await dragFolderToTrash(tester);
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();

    expect(find.text('Carpeta'), findsNothing);
    expect(find.text('Silenciar'), findsNothing);
    expect(find.text('Bloquear'), findsNothing);
  });

  testWidgets('una carpeta con muchas macros se desplaza hasta la última', (tester) async {
    repo = FakeMacroRepository(
      items: [
        Folder(
          id: 'f1',
          name: 'Muchas',
          color: Colors.teal,
          children: [
            for (var i = 1; i <= 20; i++) Macro(id: 'm$i', label: 'Macro $i', command: 'true'),
          ],
        ),
      ],
    );
    await pumpHome(tester);
    await tester.tap(find.text('Muchas'));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('Macro 20').hitTestable(),
      find.byType(GridView).last,
      const Offset(0, -100),
    );

    expect(tester.getBottomLeft(find.text('Macro 20')).dy, lessThan(844));
  });

  testWidgets('un comando largo se puede confirmar', (tester) async {
    repo = FakeMacroRepository(
      items: [Macro(id: 'm1', label: 'Larga', command: 'echo ${'palabra ' * 480}', confirm: true)],
    );
    await pumpHome(tester);
    await tester.tap(find.text('Larga'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ejecutar').hitTestable());
    await tester.pumpAndSettle(const Duration(seconds: 3));

    expect(repo.history, hasLength(1));
  });

  testWidgets('perder la sesión con otra pantalla abierta vuelve a la bienvenida', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.bySemanticsLabel('Historial de macros'));
    await tester.pumpAndSettle();
    expect(find.text('Historial'), findsOneWidget);

    tester
        .element(find.text('Historial'))
        .read<AuthViewModel>()
        .handleSessionError(SessionExpiredException());
    await tester.pumpAndSettle();

    expect(find.text('Historial'), findsNothing);
    expect(find.text(kSessionExpiredPopup), findsOneWidget);
  });
}
