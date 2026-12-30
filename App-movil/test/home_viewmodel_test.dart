// Tests de HomeViewModel: reordenar, agrupar y desagrupar sin simular arrastres, y qué se guarda en
// el agente.

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/models/home_item.dart';
import 'package:sysmote/data/repositories/auth_repository.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/home/home_viewmodel.dart';
import 'package:sysmote/features/home/power_command.dart';

import 'fakes/fake_auth_repository.dart';
import 'fakes/fake_macro_repository.dart';
import 'fakes/in_memory_token_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeMacroRepository repo;

  setUp(() => repo = FakeMacroRepository());

  Future<HomeViewModel> openHome() async {
    final auth = AuthViewModel(
      FakeAuthRepository.loggedIn(),
      InMemoryTokenStorage()..write('token-fake'),
    );
    await Future<void>.delayed(Duration.zero);
    final vm = HomeViewModel(repo, auth, openWindow: () => false, notifyOnFinish: () => false);
    addTearDown(vm.dispose);
    await vm.load();
    return vm;
  }

  Future<void> saved() => Future<void>.delayed(Duration.zero);

  // La cuadrícula en texto: los ids, y las carpetas como `nombre(ids)`.
  List<String> layout(List<HomeItem> items) => [
    for (final item in items)
      switch (item) {
        Macro() => item.id,
        Folder() => '${item.name}(${item.children.map((m) => m.id).join(' ')})',
      },
  ];

  test('moveItem cambia el orden de los elementos', () async {
    final vm = await openHome();
    final ids = vm.items.map((i) => i.id).toList();

    vm.moveItem(ids[0], 2);

    expect(vm.items.map((i) => i.id).toList(), [ids[1], ids[2], ids[0], ids[3]]);
  });

  test('mergeInto dos macros crea una carpeta con ambas dentro', () async {
    final vm = await openHome();
    final first = vm.items[0] as Macro;
    final second = vm.items[1] as Macro;

    await vm.mergeInto(first.id, 1);

    expect(vm.items, hasLength(3));
    final folder = vm.items.firstWhere((i) => i is Folder) as Folder;
    expect(folder.children.map((m) => m.id), containsAll([first.id, second.id]));
    expect(vm.items.any((i) => i.id == first.id), isFalse);
  });

  test('mergeInto una macro con una carpeta existente la añade dentro', () async {
    final vm = await openHome();
    final first = vm.items[0] as Macro;
    final second = vm.items[1] as Macro;
    final third = vm.items[2] as Macro;
    await vm.mergeInto(first.id, 1);
    final folderIndex = vm.items.indexWhere((i) => i is Folder);

    await vm.mergeInto(third.id, folderIndex);

    final folder = vm.items.firstWhere((i) => i is Folder) as Folder;
    expect(folder.children.map((m) => m.id), containsAll([first.id, second.id, third.id]));
    expect(vm.items.any((i) => i.id == third.id), isFalse);
  });

  test('ungroupFolder deshace la carpeta y deja las macros sueltas', () async {
    final vm = await openHome();
    final first = vm.items[0] as Macro;
    final second = vm.items[1] as Macro;
    await vm.mergeInto(first.id, 1);
    final folder = vm.items.firstWhere((i) => i is Folder) as Folder;

    vm.ungroupFolder(folder.id);

    expect(vm.items.any((i) => i is Folder), isFalse);
    expect(vm.items.map((i) => i.id), containsAll([first.id, second.id]));
  });

  test('cada cambio se guarda en el agente', () async {
    final vm = await openHome();

    vm.moveItem('m1', 3);
    await vm.mergeInto('m2', 1);
    await saved();
    expect(layout(vm.items), ['Carpeta(m3 m2)', 'm4', 'm1']);
    expect(layout(repo.items), layout(vm.items));

    await vm.mergeInto('m1', 1);
    expect(layout(repo.items), ['Carpeta(m3 m2)', 'Carpeta 2(m4 m1)']);

    await vm.deleteItem('m3');
    await vm.ungroupFolder(vm.items.last.id);
    expect(layout(repo.items), ['Carpeta(m2)', 'm4', 'm1']);
    expect(layout(vm.items), layout(repo.items));
  });

  test('si el agente rechaza un cambio, avisa y recupera lo guardado', () async {
    final vm = await openHome();
    repo.error = AgentErrorException('Ya hay otra con ese nombre');

    final change = vm.deleteItem('m1');
    expect(layout(vm.items), ['m2', 'm3', 'm4']);
    await Future<void>.delayed(Duration.zero);
    repo.error = null;
    await change;
    await vm.load();

    expect(vm.toast?.title, 'Ya hay otra con ese nombre');
    expect(layout(vm.items), ['m1', 'm2', 'm3', 'm4']);
  });

  test('una carga que llega tarde no deshace lo que se acaba de mover', () async {
    final vm = await openHome();

    final loading = vm.load();
    vm.moveItem('m1', 3);
    await loading;
    await saved();

    expect(layout(vm.items), ['m2', 'm3', 'm4', 'm1']);
    expect(layout(repo.items), layout(vm.items));
  });

  test('una carpeta sin nombre recibe uno que no esté repetido', () async {
    final vm = await openHome();
    await vm.mergeInto('m1', 1);
    await vm.mergeInto('m3', 2);
    final second = vm.items.last as Folder;

    await vm.updateFolder(second.id, name: ' ', color: second.color);

    expect((vm.items.last as Folder).name, 'Carpeta 2');
  });

  test('qué comandos avisan de que apagan el PC', () {
    for (final command in ['systemctl poweroff', 'sleep 5; reboot', 'shutdown now', 'init 0']) {
      expect(isPowerCommand(command), isTrue, reason: command);
    }
    for (final command in ['git init', 'echo rebooted', 'loginctl lock-session']) {
      expect(isPowerCommand(command), isFalse, reason: command);
    }
  });
}
