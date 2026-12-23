// Tests de TerminalViewModel: teclas extra, enganche, cortes y tamaño.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/data/repositories/terminal_repository.dart';
import 'package:sysmote/features/terminal/terminal_viewmodel.dart';

import 'fakes/fake_terminal_repository.dart';

void main() {
  late FakeTerminalRepository repo;

  setUp(() => repo = FakeTerminalRepository()..sessions.add('a'));

  /// Una pestaña ya enganchada a la sesión «a», de 50x20.
  Future<TerminalViewModel> attached(WidgetTester tester) async {
    final vm = TerminalViewModel(repo, id: 'a', onSessionError: (_) => false);
    addTearDown(vm.dispose);
    vm.terminal.resize(50, 20);
    await tester.pump();
    expect(vm.state, TerminalSessionState.ready);
    return vm;
  }

  String screen(TerminalViewModel vm) => vm.terminal.buffer.getText();

  testWidgets('Ctrl + letra manda el código de control, no la letra', (tester) async {
    final vm = await attached(tester);
    vm.toggleCtrl();
    expect(vm.ctrl, isTrue);
    vm.terminal.textInput('c');

    expect(repo.links.single.sent, ['\x03']);
    expect(vm.ctrl, isFalse);
  });

  testWidgets('Alt antepone ESC al siguiente carácter', (tester) async {
    final vm = await attached(tester);
    vm.toggleAlt();
    vm.terminal.textInput('b');

    expect(repo.links.single.sent, ['\x1bb']);
    expect(vm.alt, isFalse);
  });

  testWidgets('sin Ctrl ni Alt, el carácter se manda tal cual', (tester) async {
    final vm = await attached(tester);
    vm.terminal.textInput('a');

    expect(repo.links.single.sent, ['a']);
  });

  testWidgets('no contesta a las consultas del programa: ya lo hace tmux', (tester) async {
    await attached(tester);
    repo.links.single.write('\x1b[c\x1b[6n');
    await tester.pump();

    expect(repo.links.single.sent, isEmpty);
  });

  testWidgets('no se engancha hasta saber el tamaño', (tester) async {
    final vm = TerminalViewModel(repo, id: 'a', onSessionError: (_) => false);
    await tester.pump();
    expect(repo.links, isEmpty);

    vm.terminal.resize(50, 20);
    await tester.pump();
    expect(repo.links.single.sizes, [(50, 20)]);
    vm.dispose();
  });

  testWidgets('varios cambios de tamaño seguidos mandan solo el último', (tester) async {
    final vm = await attached(tester);
    for (final rows in [18, 15, 11]) {
      vm.terminal.resize(50, rows);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 200));

    expect(repo.links.single.sizes, [(50, 20), (50, 11)]);
  });

  testWidgets('tras un corte reintenta solo y muestra la pantalla sin repetirla', (tester) async {
    final vm = await attached(tester);
    repo.attachError = AgentUnavailableException('sin red');
    repo.links.single.end();
    await tester.pump();
    expect(vm.state, TerminalSessionState.reconnecting);
    expect(screen(vm), contains('usuario@pc'));

    vm.terminal.textInput('rm');
    await tester.pump(const Duration(seconds: 5));
    expect(vm.state, TerminalSessionState.reconnecting);

    repo.attachError = null;
    await tester.pump(const Duration(seconds: 8));

    expect(vm.state, TerminalSessionState.ready);
    expect('usuario@pc'.allMatches(screen(vm)), hasLength(1));
    expect(repo.links.last.sent, isEmpty, reason: 'lo tecleado sin conexión se descarta');
  });

  testWidgets('si la sesión terminó en el PC, no reintenta', (tester) async {
    final vm = await attached(tester);
    repo.links.single.end(TerminalClosedException());
    await tester.pump(const Duration(minutes: 1));

    expect(vm.state, TerminalSessionState.closed);
    expect(repo.links, hasLength(1));
  });

  testWidgets('un error de sesión se delega y no reintenta', (tester) async {
    final errors = <Object>[];
    final vm = TerminalViewModel(
      repo,
      id: 'a',
      onSessionError: (error) {
        errors.add(error);
        return true;
      },
    );
    vm.terminal.resize(50, 20);
    await tester.pump();
    repo.links.single.end(SessionExpiredException());
    await tester.pump(const Duration(minutes: 1));

    expect(errors.single, isA<SessionExpiredException>());
    expect(repo.links, hasLength(1));
    vm.dispose();
  });

  testWidgets('en segundo plano suelta el enganche y al volver lo recupera', (tester) async {
    final vm = await attached(tester);
    vm.pause();
    await tester.pump(const Duration(minutes: 1));
    expect(repo.links.single.detached, isTrue);
    expect(repo.links, hasLength(1));

    vm.resume();
    await tester.pump();
    expect(repo.links, hasLength(2));
    expect(vm.state, TerminalSessionState.ready);
  });

  testWidgets('cerrar la pestaña mientras se crea la sesión también cierra la sesión', (
    tester,
  ) async {
    repo.creating = Completer<void>();
    final vm = TerminalViewModel(repo, onSessionError: (_) => false);
    vm.create(window: false);
    vm.dispose();
    repo.creating!.complete();
    await tester.pump();

    expect(repo.sessions, ['a']);
  });
}
