// Tests de la pantalla de Terminal: estado vacío, creación y recuperación de sesiones, pestañas y
// avisos.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/app.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/data/repositories/terminal_repository.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/terminal/terminal_tabs_viewmodel.dart';
import 'package:sysmote/features/terminal/terminal_viewmodel.dart';

import 'fakes/fake_terminal_repository.dart';
import 'helpers/app_harness.dart';

void main() {
  late FakeTerminalRepository repo;

  setUp(() => repo = FakeTerminalRepository());

  TerminalTabsViewModel tabsOf(WidgetTester tester) =>
      Provider.of<TerminalTabsViewModel>(tester.element(find.byType(SysmoteApp)), listen: false);

  Future<TerminalViewModel> openTerminal(WidgetTester tester) async {
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));
    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await pumpFor(tester, 700);
    return tabsOf(tester).active;
  }

  String screen(TerminalViewModel vm) => vm.terminal.buffer.getText();

  testWidgets('empieza vacía con el aviso y pasa al prompt real al tocarla', (tester) async {
    repo.creating = Completer<void>();
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));

    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await tester.pump();
    expect(find.text('Abriendo terminal…'), findsOneWidget);

    repo.creating!.complete();
    await pumpFor(tester, 300);

    expect(find.text('Abriendo terminal…'), findsNothing);
    expect(screen(tabsOf(tester).active), contains(r'usuario@pc:~$'));
    expect(repo.windows, [false]);
  });

  testWidgets('las teclas escritas mientras se crea la sesión no se pierden', (tester) async {
    repo.creating = Completer<void>();
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));
    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await tester.pump();

    tabsOf(tester).active.terminal.textInput('whoami\r');
    repo.creating!.complete();
    await pumpFor(tester, 300);

    expect(repo.links.single.sent.join(), 'whoami\r');
  });

  testWidgets('si la sesión termina, la pestaña se cierra y vuelve el aviso', (tester) async {
    await openTerminal(tester);

    repo.links.single.end(TerminalClosedException());
    await pumpFor(tester, 200);

    expect(tabsOf(tester).tabs, isEmpty);
    expect(find.text('Toca para abrir una terminal en tu PC'), findsOneWidget);
  });

  testWidgets('recupera las terminales del PC y engancha cada una al verla', (tester) async {
    repo.sessions.addAll(['a', 'b']);
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));

    expect(tabsOf(tester).tabs, hasLength(2));
    expect(repo.links.map((l) => l.id), ['a']);

    await tester.tap(find.text('Terminal 2'));
    await pumpFor(tester, 200);
    expect(repo.links.map((l) => l.id), ['a', 'b']);
  });

  testWidgets('si no se pudieron recuperar al entrar, tocar las recupera en vez de abrir otra', (
    tester,
  ) async {
    repo
      ..sessions.add('a')
      ..listError = AgentUnavailableException('El agente no respondió a tiempo');
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));

    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await pumpFor(tester, 200);
    expect(find.text('El agente no respondió a tiempo'), findsOneWidget);
    expect(repo.sessions, ['a']);

    repo.listError = null;
    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await pumpFor(tester, 200);
    expect(tabsOf(tester).tabs.single.id, 'a');
    await pumpFor(tester, 4000);
  });

  testWidgets('si no se puede crear, avisa y quita la pestaña', (tester) async {
    repo.createError = AgentUnavailableException('No se pudo conectar con el agente');
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));

    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await pumpFor(tester, 200);

    expect(tabsOf(tester).tabs, isEmpty);
    expect(find.text('No se pudo conectar con el agente'), findsOneWidget);
    await pumpFor(tester, 4000);
    expect(find.text('No se pudo conectar con el agente'), findsNothing);
  });

  testWidgets('si no se confirma el cierre, la pestaña se queda y avisa', (tester) async {
    await openTerminal(tester);
    repo.closeError = AgentUnavailableException('sin red');

    await tabsOf(tester).closeTab(tabsOf(tester).active);
    await tester.pump();

    expect(tabsOf(tester).tabs, hasLength(1));
    expect(find.text('No se pudo cerrar la terminal'), findsOneWidget);
    await pumpFor(tester, 4000);
  });

  testWidgets('cerrar la sesión de usuario suelta las terminales sin cerrarlas en el PC', (
    tester,
  ) async {
    await openTerminal(tester);
    final tabs = tabsOf(tester);
    final auth = Provider.of<AuthViewModel>(tester.element(find.byType(SysmoteApp)), listen: false);

    await auth.logout();
    await tester.pump();

    expect(tabs.tabs, isEmpty);
    expect(repo.links.single.detached, isTrue);
    expect(repo.sessions, hasLength(1));
  });

  testWidgets('el botón + abre una pestaña nueva ya lista', (tester) async {
    await openTerminal(tester);

    await tester.tap(find.bySemanticsLabel('Nueva pestaña'));
    await pumpFor(tester, 700);

    final tabs = tabsOf(tester);
    expect(tabs.tabs, hasLength(2));
    expect(tabs.activeIndex, 1);
    expect(find.text('Terminal 1'), findsOneWidget);
    expect(find.text('Terminal 2'), findsOneWidget);
  });

  testWidgets('tocar una pestaña la activa', (tester) async {
    await openTerminal(tester);
    await tester.tap(find.bySemanticsLabel('Nueva pestaña'));
    await pumpFor(tester, 700);

    await tester.tap(find.text('Terminal 1'));
    await tester.pump();

    expect(tabsOf(tester).activeIndex, 0);
  });

  testWidgets('cerrar una pestaña pide confirmación', (tester) async {
    await openTerminal(tester);

    await tester.tap(find.bySemanticsLabel('Cerrar Terminal 1'));
    await pumpFor(tester, 200);
    expect(find.text('¿Cerrar esta pestaña?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await pumpFor(tester, 200);
    expect(tabsOf(tester).tabs, hasLength(1));

    await tester.tap(find.bySemanticsLabel('Cerrar Terminal 1'));
    await pumpFor(tester, 200);
    await tester.tap(find.text('Cerrar'));
    await pumpFor(tester, 200);

    expect(tabsOf(tester).tabs, isEmpty);
    expect(find.text('Toca para abrir una terminal en tu PC'), findsOneWidget);
  });

  testWidgets('no deja abrir más de 6 pestañas', (tester) async {
    await openTerminal(tester);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.bySemanticsLabel('Nueva pestaña'));
      await pumpFor(tester, 700);
    }
    expect(tabsOf(tester).tabs, hasLength(6));

    await tester.tap(find.bySemanticsLabel('Nueva pestaña'));
    await tester.pump();

    expect(tabsOf(tester).tabs, hasLength(6));
    expect(find.text('No caben más pestañas'), findsOneWidget);
    await pumpFor(tester, 4000);
  });

  testWidgets('cerrar una pestaña mientras se crea la sesión no falla', (tester) async {
    repo.creating = Completer<void>();
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));
    await tester.tap(find.text('Toca para abrir una terminal en tu PC'));
    await tester.pump();

    expect(tabsOf(tester).active.state, TerminalSessionState.opening);

    await tester.tap(find.bySemanticsLabel('Cerrar Terminal 1'));
    await pumpFor(tester, 200);
    await tester.tap(find.text('Cerrar'));
    await tester.pump();
    repo.creating!.complete();
    await pumpFor(tester, 700);

    expect(tester.takeException(), isNull);
    expect(repo.sessions, isEmpty);
    expect(tabsOf(tester).tabs, isEmpty);
  });

  testWidgets('cerrar una pestaña por instancia no cierra la equivocada', (tester) async {
    await openTerminal(tester);
    final tabs = tabsOf(tester);
    final tab1 = tabs.tabs[0];

    tabs.addTab();
    await pumpFor(tester, 700);
    tabs.addTab();
    await pumpFor(tester, 700);
    final tab3 = tabs.tabs[2];

    // Se cierra la pestaña 1 (índice 0): tab3 pasa de índice 2 a 1.
    await tabs.closeTab(tab1);
    await tester.pump();
    expect(tabs.tabs, hasLength(2));
    expect(tabs.tabs.contains(tab3), isTrue);

    // "Cerrar" tab3 por instancia, aunque su índice cambiara mientras tanto.
    await tabs.closeTab(tab3);
    await tester.pump();

    expect(tabs.tabs.contains(tab3), isFalse);
    expect(tabs.tabs, hasLength(1));
  });

  testWidgets('la terminal de una macro lleva su nombre y avisa al terminar', (tester) async {
    repo.sessions.addAll(['otra', 'macro']);
    await openSection(tester, 'Terminal', root: app(terminalRepository: repo));

    await tabsOf(tester).openMacro('macro', 'Copia');
    await pumpFor(tester, 300);
    expect(tabsOf(tester).tabs, hasLength(2));
    expect(find.text('Copia'), findsOneWidget);

    repo.links.last.end(TerminalClosedException());
    await pumpFor(tester, 300);
    expect(tabsOf(tester).tabs, hasLength(1));
    expect(find.text('«Copia» ha terminado'), findsOneWidget);
    await pumpFor(tester, 4000);
  });
}
