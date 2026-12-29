// Tests de AuthViewModel: arranque, bienvenida y popups, registro, login, confirmación en la TUI,
// errores de sesión y agente inalcanzable.

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/models/auth.dart';
import 'package:sysmote/data/repositories/auth_repository.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';

import 'fakes/fake_auth_repository.dart';
import 'fakes/in_memory_token_storage.dart';

/// Crea el ViewModel con la marca de emparejada en memoria y espera al arranque.
Future<AuthViewModel> arrancar(
  AuthRepository repo,
  InMemoryTokenStorage storage, {
  bool emparejada = true,
  Duration pollInterval = const Duration(seconds: 2),
  Future<void> Function()? onForgetDevice,
  void Function(String)? onSessionLost,
}) async {
  var paired = emparejada;
  final vm = AuthViewModel(
    repo,
    storage,
    pollInterval: pollInterval,
    onSessionLost: onSessionLost,
    isPaired: () => paired,
    markPaired: () async => paired = true,
    onForgetDevice: () async {
      paired = false;
      await onForgetDevice?.call();
    },
  );
  await Future<void>.delayed(Duration.zero);
  return vm;
}

/// Arranca y abre el formulario de login desde la bienvenida.
Future<AuthViewModel> enLogin(
  AuthRepository repo,
  InMemoryTokenStorage storage, {
  Duration pollInterval = const Duration(seconds: 2),
  Future<void> Function()? onForgetDevice,
}) async {
  final vm = await arrancar(
    repo,
    storage,
    pollInterval: pollInterval,
    onForgetDevice: onForgetDevice,
  );
  expect(await vm.openLogin(), isNull);
  return vm;
}

void main() {
  test('avisa del motivo cuando el agente deja de aceptar la sesión', () async {
    final motivos = <String>[];
    final storage = InMemoryTokenStorage()..write('token-fake');
    final repo = FakeAuthRepository.loggedIn()..tokenCaducado = true;

    final vm = await arrancar(repo, storage, onSessionLost: motivos.add);
    vm.handleSessionError(UnpairedException());

    expect(motivos, [kSessionExpiredPopup, kUnpairedReason]);
  });

  test('con un token guardado y sin respuesta queda a la espera del agente', () async {
    final storage = InMemoryTokenStorage()..write('token-fake');
    final repo = FakeAuthRepository.loggedIn()..sinConexion = true;
    final vm = await arrancar(repo, storage);
    expect((vm.stage, vm.awaitingAgent), (AuthStage.welcome, true));

    repo.sinConexion = false;
    await vm.refresh();
    expect((vm.stage, vm.awaitingAgent), (AuthStage.loggedIn, false));

    await vm.logout();
    expect(vm.awaitingAgent, isFalse);
  });

  group('bienvenida', () {
    test('sin token arranca en la bienvenida y marca la app como emparejada', () async {
      final vm = await arrancar(FakeAuthRepository(), InMemoryTokenStorage(), emparejada: false);

      expect(vm.stage, AuthStage.welcome);
      expect(vm.paired, isTrue);
      expect(vm.unreachableCause, isNull);
    });

    test('sin emparejar y sin agente no avisa de nada al arrancar', () async {
      final vm = await arrancar(_Unreachable(), InMemoryTokenStorage(), emparejada: false);

      expect(vm.stage, AuthStage.welcome);
      expect(vm.paired, isFalse);
      expect(vm.unreachableCause, isNull);
    });

    test('connect() sin agente avisa de la causa y sigue sin emparejar', () async {
      final repo = _Unreachable();
      final vm = await arrancar(repo, InMemoryTokenStorage(), emparejada: false);

      await vm.connect();

      expect(vm.paired, isFalse);
      expect(vm.unreachableCause, AgentUnavailableCause.timeout);

      repo.available = true;
      await vm.connect();

      expect(vm.paired, isTrue);
      expect(vm.unreachableCause, isNull);
    });

    test('emparejada y sin agente: avisa al arrancar y se recupera al volver', () async {
      final repo = _Unreachable();
      final vm = await arrancar(repo, InMemoryTokenStorage());

      expect(vm.stage, AuthStage.welcome);
      expect(vm.unreachableCause, AgentUnavailableCause.timeout);

      repo.available = true;
      await vm.refresh();

      expect(vm.unreachableCause, isNull);
    });

    test('un código HTTP inesperado se avisa como respuesta inesperada', () async {
      final vm = await arrancar(
        _Unreachable(error: AgentErrorException('500')),
        InMemoryTokenStorage(),
      );

      expect(vm.unreachableCause, AgentUnavailableCause.unexpected);
    });

    group('popups según el estado del agente', () {
      final abierto = FakeAuthRepository(configurado: false, registroAbierto: true);
      final cerrado = FakeAuthRepository(configurado: false);

      test('con cuenta: login abre el formulario y registro avisa', () async {
        final vm = await arrancar(FakeAuthRepository(), InMemoryTokenStorage());

        expect(await vm.openRegistration(), kAccountExistsPopup);
        expect(vm.stage, AuthStage.welcome);
        expect(await vm.openLogin(), isNull);
        expect(vm.stage, AuthStage.needsLogin);
      });

      test('sin cuenta y registro abierto: registro abre el formulario y login avisa', () async {
        final vm = await arrancar(abierto, InMemoryTokenStorage());

        expect(await vm.openLogin(), kNoAccountPopup);
        expect(vm.stage, AuthStage.welcome);
        expect(await vm.openRegistration(), isNull);
        expect(vm.stage, AuthStage.needsRegistration);
      });

      test('sin cuenta y registro cerrado: los dos avisan de que está cerrado', () async {
        final vm = await arrancar(cerrado, InMemoryTokenStorage());

        expect(await vm.openLogin(), kRegistrationClosedPopup);
        expect(await vm.openRegistration(), kRegistrationClosedPopup);
        expect(vm.stage, AuthStage.welcome);
      });
    });

    test('pulsar un botón sin agente no abre nada y avisa de la causa', () async {
      final repo = _Unreachable()..available = true;
      final vm = await arrancar(repo, InMemoryTokenStorage());
      repo.available = false;

      expect(await vm.openLogin(), isNull);

      expect(vm.stage, AuthStage.welcome);
      expect(vm.unreachableCause, AgentUnavailableCause.timeout);
    });

    test('backToWelcome() deja el formulario y borra el error', () async {
      final vm = await enLogin(FakeAuthRepository(), InMemoryTokenStorage());
      await vm.submit(usuario: 'alex', contrasena: 'mala', dispositivo: 'Pixel 8');

      vm.backToWelcome();

      expect(vm.stage, AuthStage.welcome);
      expect(vm.error, isNull);
    });
  });

  FakeAuthRepository sinCuenta({bool caducado = false}) => FakeAuthRepository(
    configurado: false,
    registroAbierto: true,
    codigoRegistro: 'K7QXM2PD9WTR4HNB',
    codigoCaducado: caducado,
  );

  Future<AuthViewModel> registrando(FakeAuthRepository repo, InMemoryTokenStorage storage) async {
    final vm = await arrancar(repo, storage);
    expect(await vm.openRegistration(), isNull);
    return vm;
  }

  test('si otro móvil se adelanta al registrar, vuelve a la bienvenida con el popup', () async {
    final repo = sinCuenta();
    final vm = await registrando(repo, InMemoryTokenStorage());
    repo.configurado = true;

    final popup = await vm.register(
      codigo: 'K7QXM2PD9WTR4HNB',
      usuario: 'alex',
      contrasena: 'Abcd1',
      dispositivo: 'Pixel 8',
    );

    expect(popup, kAccountExistsPopup);
    expect(vm.stage, AuthStage.welcome);
  });

  test('register con un código vigente guarda el token y abre sesión', () async {
    final storage = InMemoryTokenStorage();
    final vm = await registrando(sinCuenta(), storage);

    await vm.register(
      codigo: 'K7QX-M2PD-9WTR-4HNB',
      usuario: 'alex',
      contrasena: 'Abcd1',
      dispositivo: 'Pixel 8',
    );

    expect(vm.stage, AuthStage.loggedIn);
    expect(await storage.read(), isNotNull);
  });

  test('register con un código caducado explica cómo generar otro', () async {
    final vm = await registrando(sinCuenta(caducado: true), InMemoryTokenStorage());

    await vm.register(
      codigo: 'K7QXM2PD9WTR4HNB',
      usuario: 'alex',
      contrasena: 'Abcd1',
      dispositivo: 'Pixel 8',
    );

    expect(vm.stage, AuthStage.needsRegistration);
    expect(vm.error, contains('caducado'));
    expect(vm.error, contains('ventana del QR'));
  });

  test('register con un código inválido deja un error específico', () async {
    final vm = await registrando(sinCuenta(), InMemoryTokenStorage());

    await vm.register(
      codigo: 'AAAA-AAAA-AAAA-AAAA',
      usuario: 'alex',
      contrasena: 'Abcd1',
      dispositivo: 'Pixel 8',
    );

    expect(vm.stage, AuthStage.needsRegistration);
    expect(vm.error, 'El código de registro no es válido');
  });

  test('register con una contraseña débil muestra los motivos', () async {
    final vm = await registrando(sinCuenta(), InMemoryTokenStorage());

    await vm.register(
      codigo: 'K7QXM2PD9WTR4HNB',
      usuario: 'alex',
      contrasena: 'abc',
      dispositivo: 'Pixel 8',
    );

    expect(vm.stage, AuthStage.needsRegistration);
    expect(vm.error, contains('Mínimo 5 caracteres'));
    expect(vm.error, contains('mayúscula'));
  });

  test('agente con cuenta y sin sesión activa: login sin aviso', () async {
    final vm = await enLogin(FakeAuthRepository(), InMemoryTokenStorage());

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.sesionActivaAviso, isFalse);
  });

  test('con sesión activa en otro dispositivo: avisa antes del login', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final vm = await enLogin(repo, InMemoryTokenStorage());

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.sesionActivaAviso, isTrue);
  });

  test('con un token válido guardado, arranca con sesión', () async {
    final repo = FakeAuthRepository();
    final outcome = await repo.login(
      usuario: 'alex',
      contrasena: 'contraseña-valida',
      dispositivo: 'Pixel 8',
    ) as LoggedIn;
    final storage = InMemoryTokenStorage()..write(outcome.token);

    final vm = await arrancar(repo, storage, emparejada: false);

    expect(vm.stage, AuthStage.loggedIn);
    expect(vm.paired, isTrue);
    expect(vm.hasSessionNotice, isFalse);
  });

  group('avisos de la sesión', () {
    test(
      'un token pasado de los 7 días avisa de que la sesión ha caducado, una sola vez',
      () async {
        final storage = InMemoryTokenStorage()..write('token-viejo');
        final vm = await arrancar(FakeAuthRepository()..tokenCaducado = true, storage);

        expect(vm.stage, AuthStage.welcome);
        expect(await storage.read(), isNull);
        expect(vm.takeSessionNotice(), kSessionExpiredPopup);
        expect(vm.takeSessionNotice(), isNull);
      },
    );

    test('un token que el agente no reconoce avisa de que la sesión ya no es válida', () async {
      final storage = InMemoryTokenStorage()..write('token-viejo');
      final vm = await arrancar(FakeAuthRepository(), storage);

      expect(vm.stage, AuthStage.welcome);
      expect(await storage.read(), isNull);
      expect(vm.takeSessionNotice(), kSessionInvalidPopup);
      expect(vm.takeSessionNotice(), isNull);
    });

    test('los dos avisos son distintos', () {
      expect(kSessionInvalidPopup, isNot(kSessionExpiredPopup));
    });

    test('sin token guardado no avisa', () async {
      final vm = await arrancar(FakeAuthRepository(), InMemoryTokenStorage());

      expect(vm.hasSessionNotice, isFalse);
      expect(vm.takeSessionNotice(), isNull);
    });

    test('un login con credenciales incorrectas no avisa de la sesión', () async {
      final vm = await enLogin(FakeAuthRepository(), InMemoryTokenStorage());

      await vm.submit(usuario: 'alex', contrasena: 'mala', dispositivo: 'Pixel 8');

      expect(vm.hasSessionNotice, isFalse);
    });
  });

  test('submit con credenciales correctas guarda el token y abre sesión', () async {
    final storage = InMemoryTokenStorage();
    final vm = await enLogin(FakeAuthRepository(), storage);

    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    expect(vm.stage, AuthStage.loggedIn);
    expect(await storage.read(), isNotNull);
  });

  test('submit con credenciales incorrectas deja un error y vuelve a needsLogin', () async {
    final vm = await enLogin(FakeAuthRepository(), InMemoryTokenStorage());

    await vm.submit(usuario: 'alex', contrasena: 'mala', dispositivo: 'Pixel 8');

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.error, isNotNull);
  });

  test('submit bloqueado muestra la cuenta atrás y vuelve sola a needsLogin', () async {
    final repo = FakeAuthRepository()..bloqueadoPor = TooManyAttemptsException(2);
    final vm = await enLogin(repo, InMemoryTokenStorage());

    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');
    expect(vm.stage, AuthStage.blocked);
    expect(vm.blockedSecondsLeft, 2);

    await Future<void>.delayed(const Duration(milliseconds: 2200));

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.blockedSecondsLeft, lessThanOrEqualTo(0));
  });

  test('submit con una sesión activa espera la confirmación y la cuenta atrás baja', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final vm = await enLogin(
      repo,
      InMemoryTokenStorage(),
      pollInterval: const Duration(seconds: 1),
    );

    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    expect(vm.stage, AuthStage.pendingConfirmation);
    expect(vm.pendingSesionActivaEn, 'iPhone 15');
    expect(vm.pendingSecondsLeft, 300);

    await Future<void>.delayed(const Duration(milliseconds: 1100));

    expect(vm.pendingSecondsLeft, 299);
  });

  test('cuando se aprueba la solicitud pendiente, entra con sesión', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final storage = InMemoryTokenStorage();
    final vm = await enLogin(repo, storage, pollInterval: const Duration(milliseconds: 200));

    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');
    repo.approvePending();
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(vm.stage, AuthStage.loggedIn);
    expect(await storage.read(), isNotNull);
  });

  test('cuando se rechaza la solicitud, vuelve al login con un aviso', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final vm = await enLogin(
      repo,
      InMemoryTokenStorage(),
      pollInterval: const Duration(milliseconds: 200),
    );

    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');
    repo.rejectPending();
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.error, isNotNull);
  });

  test('cuando caduca la solicitud, vuelve al login con un aviso', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final vm = await enLogin(
      repo,
      InMemoryTokenStorage(),
      pollInterval: const Duration(milliseconds: 200),
    );

    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');
    repo.expirePending();
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.error, isNotNull);
  });

  test('cancelPending() deja de esperar, avisa al agente y vuelve al login', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final vm = await enLogin(repo, InMemoryTokenStorage());
    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    vm.cancelPending();

    expect(vm.stage, AuthStage.needsLogin);
    expect(repo.canceladas, ['solicitud-fake']);
  });

  test('volver a la bienvenida mientras espera también cancela la solicitud', () async {
    final repo = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
    final vm = await enLogin(repo, InMemoryTokenStorage());
    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    vm.backToWelcome();

    expect(vm.stage, AuthStage.welcome);
    expect(repo.canceladas, ['solicitud-fake']);
  });

  test('una aprobación que tarda en llegar entra con sesión', () async {
    final vm = await enLogin(
      _SlowApproval(),
      InMemoryTokenStorage(),
      pollInterval: const Duration(milliseconds: 40),
    );
    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(vm.stage, AuthStage.loggedIn);
    expect(vm.error, isNull);
  });

  test('una aprobación que llega después de cancelar no entra', () async {
    final vm = await enLogin(
      _SlowApproval(),
      InMemoryTokenStorage(),
      pollInterval: const Duration(milliseconds: 40),
    );
    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');
    await Future<void>.delayed(const Duration(milliseconds: 60));

    vm.cancelPending();
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.token, isNull);
  });

  Future<AuthViewModel> conSesion(
    FakeAuthRepository repo,
    InMemoryTokenStorage storage, {
    Future<void> Function()? onForgetDevice,
  }) async {
    final outcome = await repo.login(
      usuario: 'alex',
      contrasena: 'contraseña-valida',
      dispositivo: 'Pixel 8',
    ) as LoggedIn;
    await storage.write(outcome.token);
    return arrancar(repo, storage, onForgetDevice: onForgetDevice);
  }

  test('token expone el token de la sesión y se vacía al cerrar sesión', () async {
    final repo = FakeAuthRepository();
    final vm = await conSesion(repo, InMemoryTokenStorage());

    expect(vm.token, isNotNull);

    await vm.logout();

    expect(vm.token, isNull);
  });

  test(
    'un no_autenticado en una petición protegida borra el token y avisa de que ya no es válida',
    () async {
      final storage = InMemoryTokenStorage();
      var olvidado = false;
      final vm = await conSesion(
        FakeAuthRepository(),
        storage,
        onForgetDevice: () async => olvidado = true,
      );

      expect(vm.handleSessionError(NotAuthenticatedException()), isTrue);
      await Future<void>.delayed(Duration.zero);

      expect(vm.stage, AuthStage.welcome);
      expect(vm.takeSessionNotice(), kSessionInvalidPopup);
      expect(vm.paired, isTrue);
      expect(vm.token, isNull);
      expect(await storage.read(), isNull);
      expect(olvidado, isFalse);
    },
  );

  test(
    'un sesion_caducada en una petición protegida borra el token y avisa de que caducó',
    () async {
      final storage = InMemoryTokenStorage();
      final vm = await conSesion(FakeAuthRepository(), storage);

      expect(vm.handleSessionError(SessionExpiredException()), isTrue);
      await Future<void>.delayed(Duration.zero);

      expect(vm.stage, AuthStage.welcome);
      expect(vm.takeSessionNotice(), kSessionExpiredPopup);
      expect(vm.paired, isTrue);
      expect(vm.token, isNull);
      expect(await storage.read(), isNull);
    },
  );

  test('un desemparejado olvida también el equipo', () async {
    var olvidado = false;
    final storage = InMemoryTokenStorage();
    final vm = await conSesion(
      FakeAuthRepository(),
      storage,
      onForgetDevice: () async => olvidado = true,
    );

    expect(vm.handleSessionError(UnpairedException()), isTrue);
    await Future<void>.delayed(Duration.zero);

    expect(olvidado, isTrue);
    expect(await storage.read(), isNull);
    expect(vm.stage, AuthStage.welcome);
    expect(vm.paired, isFalse);
    expect(vm.hasSessionNotice, isFalse);
  });

  test('checkSession() vuelve a la bienvenida con aviso si se cerró en el PC', () async {
    final repo = FakeAuthRepository();
    final storage = InMemoryTokenStorage();
    final vm = await conSesion(repo, storage);
    await vm.checkSession();
    expect(vm.stage, AuthStage.loggedIn);

    repo.closeSession();
    await vm.checkSession();
    await Future<void>.delayed(Duration.zero);

    expect(vm.stage, AuthStage.welcome);
    expect(vm.takeSessionNotice(), kSessionInvalidPopup);
    expect(await storage.read(), isNull);
  });

  test('handleSessionError ignora los errores que no son de sesión', () async {
    final vm = await conSesion(FakeAuthRepository(), InMemoryTokenStorage());

    expect(vm.handleSessionError(AgentErrorException('x')), isFalse);
    expect(vm.stage, AuthStage.loggedIn);
  });

  test('unpair() olvida el equipo', () async {
    var olvidado = false;
    final vm = await conSesion(
      FakeAuthRepository(),
      InMemoryTokenStorage(),
      onForgetDevice: () async => olvidado = true,
    );

    await vm.unpair();

    expect(olvidado, isTrue);
  });

  test('logout() borra el token y vuelve a la bienvenida emparejada', () async {
    final repo = FakeAuthRepository();
    final storage = InMemoryTokenStorage();
    final vm = await enLogin(repo, storage);
    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    await vm.logout();

    expect(vm.stage, AuthStage.welcome);
    expect(vm.paired, isTrue);
    expect(await storage.read(), isNull);
    expect(repo.logoutCalls, 1);
  });

  test('unpair() borra el token y la marca y vuelve a la bienvenida', () async {
    final repo = FakeAuthRepository();
    final storage = InMemoryTokenStorage();
    final vm = await enLogin(repo, storage);
    await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

    await vm.unpair();

    expect(vm.stage, AuthStage.welcome);
    expect(vm.paired, isFalse);
    expect(await storage.read(), isNull);
    expect(repo.unpairCalls, 1);
  });

  group('agente inalcanzable', () {
    test('con token guardado: no lo borra y entra cuando el agente vuelve', () async {
      final fake = FakeAuthRepository.loggedIn();
      final repo = _Unreachable(inner: fake);
      final storage = InMemoryTokenStorage()..write('token-fake');
      final vm = await arrancar(repo, storage);

      expect(vm.stage, AuthStage.welcome);
      expect(await storage.read(), 'token-fake');

      repo.available = true;
      await vm.openLogin();

      expect(vm.stage, AuthStage.loggedIn);
    });

    test('un login sin conexión deja el error y vuelve al formulario', () async {
      final repo = _Unreachable()..available = true;
      final vm = await enLogin(repo, InMemoryTokenStorage());
      repo.available = false;

      await vm.submit(usuario: 'a', contrasena: 'b', dispositivo: 'c');

      expect(vm.stage, AuthStage.needsLogin);
      expect(vm.error, 'sin agente');
    });

    test('logout() y unpair() olvidan la sesión aunque el agente no responda', () async {
      final repo = _Unreachable()..available = true;
      final storage = InMemoryTokenStorage()..write('t0k3n');
      var olvidado = false;
      final vm = await arrancar(repo, storage, onForgetDevice: () async => olvidado = true);
      repo.available = false;

      await vm.logout();
      expect(await storage.read(), isNull);

      await vm.unpair();
      expect(olvidado, isTrue);
    });

    test(
      'logout() y unpair() olvidan lo local aunque el agente falle o ya no reconozca el token',
      () async {
        for (final error in <Exception>[
          NotAuthenticatedException(),
          SessionExpiredException(),
          UnpairedException(),
          AgentErrorException('Error interno del agente'),
        ]) {
          final repo = _Unreachable(error: error)..available = true;
          final storage = InMemoryTokenStorage();
          var olvidado = false;
          final vm = await enLogin(repo, storage, onForgetDevice: () async => olvidado = true);
          await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');
          expect(vm.stage, AuthStage.loggedIn);
          repo.available = false;

          await vm.logout();
          expect(vm.stage, AuthStage.welcome);
          expect(await storage.read(), isNull);

          await vm.unpair();
          expect(olvidado, isTrue);
          expect(vm.stage, AuthStage.welcome);
        }
      },
    );

    test('un fallo de red mientras espera la confirmación no la cancela', () async {
      final fake = FakeAuthRepository()..sesionActivaEnDispositivo = 'iPhone 15';
      final repo = _Unreachable(inner: fake)..available = true;
      final vm = await enLogin(
        repo,
        InMemoryTokenStorage(),
        pollInterval: const Duration(milliseconds: 100),
      );
      await vm.submit(usuario: 'alex', contrasena: 'contraseña-valida', dispositivo: 'Pixel 8');

      repo.available = false;
      await Future<void>.delayed(const Duration(milliseconds: 250));

      expect(vm.stage, AuthStage.pendingConfirmation);
      vm.cancelPending();
      await Future<void>.delayed(Duration.zero);

      expect(vm.stage, AuthStage.needsLogin);
    });

    test('checkSession() sin conexión no cierra la sesión', () async {
      final repo = _Unreachable(inner: FakeAuthRepository.loggedIn())..available = true;
      final storage = InMemoryTokenStorage();
      await storage.write('token-fake');
      final vm = await arrancar(repo, storage);
      expect(vm.stage, AuthStage.loggedIn);

      repo.available = false;
      await vm.checkSession();

      expect(vm.stage, AuthStage.loggedIn);
      expect(vm.hasSessionNotice, isFalse);
    });

    test('connected cambia al perder y recuperar la conexión, y avisa solo al cambiar', () async {
      final repo = FakeAuthRepository();
      final vm = await conSesion(repo, InMemoryTokenStorage());
      var avisos = 0;
      vm.addListener(() => avisos++);
      expect(vm.connected, isTrue);

      repo.sinConexion = true;
      await vm.checkSession();
      await vm.checkSession();
      expect(vm.connected, isFalse);
      expect(avisos, 1);

      repo.sinConexion = false;
      await vm.checkSession();
      expect(vm.connected, isTrue);
      expect(avisos, 2);
    });

    test('un error que responde el agente cuenta como conectado', () async {
      final repo = _Unreachable(
        inner: FakeAuthRepository.loggedIn(),
        error: AgentErrorException('error interno'),
      )..available = true;
      final vm = await arrancar(repo, InMemoryTokenStorage()..write('token-fake'));

      repo.available = false;
      await vm.checkSession();

      expect(vm.stage, AuthStage.loggedIn);
      expect(vm.connected, isTrue);
    });
  });
}

/// Falla con [error] mientras `available` sea false y, si no, delega en un
/// [FakeAuthRepository].
class _Unreachable implements AuthRepository {
  _Unreachable({FakeAuthRepository? inner, this.error}) : _inner = inner ?? FakeAuthRepository();

  final FakeAuthRepository _inner;
  bool available = false;

  /// Lo que se lanza sin agente; por defecto, un timeout.
  final Exception? error;

  T _guard<T>(T Function() call) {
    if (!available) {
      throw error ?? AgentUnavailableException('sin agente', cause: AgentUnavailableCause.timeout);
    }
    return call();
  }

  @override
  Future<AgentStatus> status() async => _guard(_inner.status).then((s) => s);

  @override
  Future<LoginOutcome> login({
    required String usuario,
    required String contrasena,
    required String dispositivo,
  }) async => _guard(
    () => _inner.login(usuario: usuario, contrasena: contrasena, dispositivo: dispositivo),
  );

  @override
  Future<LoggedIn> register({
    required String codigo,
    required String usuario,
    required String contrasena,
    required String dispositivo,
  }) async => _guard(
    () => _inner.register(
      codigo: codigo,
      usuario: usuario,
      contrasena: contrasena,
      dispositivo: dispositivo,
    ),
  );

  @override
  Future<LoginRequestStatus> checkLoginRequest(String solicitudId) async =>
      _guard(() => _inner.checkLoginRequest(solicitudId));

  @override
  Future<void> cancelLoginRequest(String solicitudId) async =>
      _guard(() => _inner.cancelLoginRequest(solicitudId));

  @override
  Future<SessionInfo> session() async => _guard(_inner.session);

  @override
  Future<void> logout() async => _guard(_inner.logout);

  @override
  Future<void> unpair() async => _guard(_inner.unpair);
}

/// Entrega el token una sola vez, como el agente, y tarda más que el intervalo de consulta.
class _SlowApproval extends FakeAuthRepository {
  _SlowApproval() {
    sesionActivaEnDispositivo = 'iPhone 15';
  }

  bool _delivered = false;

  @override
  Future<LoginRequestStatus> checkLoginRequest(String solicitudId) async {
    final first = !_delivered;
    _delivered = true;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!first) throw AgentErrorException('La solicitud no existe');
    return const LoginRequestApproved(token: 'token-fake', usuario: 'alex');
  }
}
