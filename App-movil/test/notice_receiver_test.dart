// Tests de NoticeReceiver: cuándo funciona el servicio, avisos, reintentos y pérdida de la sesión.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/models/notice.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/notices/notice_receiver.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_auth_repository.dart';
import 'fakes/fake_notice_repository.dart';
import 'fakes/fake_notice_service.dart';
import 'fakes/in_memory_settings_repository.dart';
import 'fakes/in_memory_token_storage.dart';

NoticeBatch batch(int lastId, [List<int> ids = const []]) => NoticeBatch(
  lastId: lastId,
  notices: [for (final id in ids) Notice(id: id, title: 'Aviso $id', message: 'Mensaje $id')],
);

void main() {
  late FakeNoticeRepository notices;
  late FakeNoticeService service;
  late SettingsViewModel settings;
  late AuthViewModel auth;
  late NoticeReceiver receiver;

  // Con testWidgets el reloj es falso: los reintentos avanzan con pump().
  Future<void> start(
    WidgetTester tester, {
    FakeAuthRepository? authRepository,
    bool enabled = true,
  }) async {
    notices = FakeNoticeRepository();
    service = FakeNoticeService();
    settings = SettingsViewModel(InMemorySettingsRepository());
    await tester.pump();
    await settings.setPaired(true);
    await settings.setReceiveNotices(enabled);
    auth = AuthViewModel(
      authRepository ?? FakeAuthRepository.loggedIn(),
      InMemoryTokenStorage()..write('token-fake'),
      isPaired: () => settings.paired,
      onForgetDevice: () => settings.setPaired(false),
    );
    receiver = NoticeReceiver(settings, () => auth, notices, service);
    addTearDown(receiver.dispose);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('apagado no arranca nada, y al activarlo pide los permisos y conecta', (
    tester,
  ) async {
    await start(tester, enabled: false);
    expect((service.running, notices.connections.length), (false, 0));

    expect(await receiver.enable(), isTrue);
    await tester.pump();

    expect((service.running, service.batteryRequests), (true, 1));
    expect(notices.since, [null]);
  });

  testWidgets('sin permiso de notificaciones no se activa', (tester) async {
    await start(tester, enabled: false);
    service.permission = false;

    expect(await receiver.enable(), isFalse);
    expect((settings.receiveNotices, service.running), (false, false));
  });

  testWidgets('muestra cada aviso y al reconectar pide solo los posteriores', (tester) async {
    await start(tester);
    notices.connections.single.add(batch(7));
    await tester.pump();
    expect((service.connected, service.shown.length), (true, 0));

    notices.connections.single.add(batch(9, [8, 9]));
    await tester.pump();
    expect(service.shown, [(8, 'Aviso 8', 'Mensaje 8'), (9, 'Aviso 9', 'Mensaje 9')]);

    notices.connections.single.close();
    await tester.pump();
    expect((service.connected, service.running), (false, true));
    await tester.pump(const Duration(seconds: 5));
    expect(notices.since, [null, 9]);
  });

  testWidgets('con muchos avisos pendientes muestra un resumen', (tester) async {
    await start(tester);

    notices.connections.single.add(batch(6, [1, 2, 3, 4, 5, 6]));
    await tester.pump();

    expect(service.shown, [(6, '6 avisos nuevos del PC', 'El último: Aviso 6')]);
    expect(settings.lastNoticeId, 6);
  });

  testWidgets('sin conexión espacia los reintentos, y al volver a la app reintenta ya', (
    tester,
  ) async {
    await start(tester);
    notices.error = AgentUnavailableException('sin red');
    notices.connections.single.close();
    await tester.pump();

    await tester.pump(const Duration(seconds: 5));
    expect(notices.since, hasLength(2));
    await tester.pump(const Duration(seconds: 5));
    expect(notices.since, hasLength(2));
    await tester.pump(const Duration(seconds: 5));
    expect(notices.since, hasLength(3));

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(notices.since, hasLength(4));
    await receiver.disable();
  });

  testWidgets('apagarlo o cerrar la sesión corta la conexión y para el servicio', (tester) async {
    await start(tester);
    await receiver.disable();
    await tester.pump();
    expect((service.running, notices.connections.single.hasListener), (false, false));

    await receiver.enable();
    await tester.pump();
    expect((service.running, notices.connections.last.hasListener), (true, true));

    await auth.logout();
    await tester.pump(const Duration(minutes: 10));
    expect((service.running, notices.connections.last.hasListener), (false, false));
    expect(notices.since, hasLength(2));
  });

  testWidgets('si el agente ya no acepta la sesión, para el servicio', (tester) async {
    await start(tester);

    notices.connections.single.addError(SessionExpiredException());
    await tester.pump();
    await tester.pump();

    expect((auth.stage, service.running), (AuthStage.welcome, false));
  });

  testWidgets('arrancado sin el PC, espera a que responda para entrar y conectar', (tester) async {
    final repository = FakeAuthRepository.loggedIn()..sinConexion = true;
    await start(tester, authRepository: repository);
    expect((auth.stage, service.running), (AuthStage.welcome, true));
    expect(notices.since, isEmpty);

    repository.sinConexion = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();

    expect(auth.stage, AuthStage.loggedIn);
    expect(notices.since, [null]);
  });
}
