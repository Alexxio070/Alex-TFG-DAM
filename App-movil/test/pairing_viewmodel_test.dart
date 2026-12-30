// Tests de lo que pasa tras escanear un QR válido: qué conexión se guarda, por dónde se llega al PC
// y qué ocurre con la sesión que hubiera.

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/models/auth.dart';
import 'package:sysmote/data/models/pairing_data.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_auth_repository.dart';
import 'fakes/in_memory_settings_repository.dart';
import 'fakes/in_memory_token_storage.dart';

final _pc = PairingData(address: '192.168.1.20:8443', fingerprint: 'a' * 64, irohId: 'b' * 64);
final _otro = PairingData(
  address: '192.168.1.30:8443',
  fingerprint: 'c' * 64,
  irohId: 'd' * 64,
  code: 'K7QX-M2PD-WWTR-4HNB',
);

/// Agente que solo responde por los modos de [responde] y apunta a qué dirección va cada petición.
class _Agente extends FakeAuthRepository {
  _Agente(this.settings, {super.configurado, super.registroAbierto});

  final SettingsViewModel settings;
  Set<ConnectionMode> responde = {ConnectionMode.local, ConnectionMode.iroh};
  bool desemparejado = false;
  bool conSesion = false;
  final peticiones = <String>[];

  void _llega(String peticion) {
    peticiones.add('$peticion ${settings.connectionMode.name} ${settings.agentAddress}');
    if (!responde.contains(settings.connectionMode)) {
      throw AgentUnavailableException('x', cause: AgentUnavailableCause.timeout);
    }
  }

  @override
  Future<AgentStatus> status() async {
    _llega('estado');
    return super.status();
  }

  @override
  Future<SessionInfo> session() async {
    _llega('sesion');
    if (desemparejado) throw UnpairedException();
    if (!conSesion) throw NotAuthenticatedException();
    return SessionInfo(usuario: 'alex', dispositivo: 'Pixel 8', creada: DateTime.now());
  }

  @override
  Future<void> logout() async {
    _llega('logout');
  }
}

void main() {
  late SettingsViewModel settings;
  late InMemoryTokenStorage tokens;

  setUp(() async {
    settings = SettingsViewModel(InMemorySettingsRepository());
    tokens = InMemoryTokenStorage();
    await Future<void>.delayed(Duration.zero);
  });

  Future<AuthViewModel> arrancar(_Agente agente) async {
    final vm = AuthViewModel(
      agente,
      tokens,
      isPaired: () => settings.paired,
      markPaired: () => settings.setPaired(true),
      isCurrentAgent: settings.isCurrentAgent,
      saveAgent: settings.setAgent,
      onForgetDevice: () async {
        await settings.setAgentAddress(kDefaultAgentAddress);
        await settings.setFingerprint('');
        await settings.setIrohId('');
        await settings.setPaired(false);
      },
    );
    addTearDown(vm.dispose);
    await Future<void>.delayed(Duration.zero);
    agente.peticiones.clear();
    return vm;
  }

  /// Arranca con [_pc] emparejado y la sesión abierta.
  Future<(AuthViewModel, _Agente)> conSesion() async {
    await settings.setAgent(_pc, ConnectionMode.local);
    await settings.setPaired(true);
    await settings.setLastNoticeId(40);
    await tokens.write('token-pc');
    final agente = _Agente(settings)..conSesion = true;
    final vm = await arrancar(agente);
    expect(vm.stage, AuthStage.loggedIn);
    return (vm, agente);
  }

  test('en la red local guarda todo y abre el registro con el código, una sola vez', () async {
    final vm = await arrancar(_Agente(settings, configurado: false, registroAbierto: true));
    await vm.pair(_otro);

    expect(vm.stage, AuthStage.needsRegistration);
    expect(settings.connectionMode, ConnectionMode.local);
    expect(settings.agentAddress, _otro.address);
    expect(settings.fingerprint, _otro.fingerprint);
    expect(settings.irohId, _otro.irohId);
    expect(settings.paired, isTrue);
    expect(vm.takeRegistrationCode(), _otro.code);
    expect(vm.takeRegistrationCode(), isNull);
  });

  test('si la red local no responde, usa iroh', () async {
    final agente = _Agente(settings)..responde = {ConnectionMode.iroh};
    final vm = await arrancar(agente);
    await vm.pair(_pc);

    expect(settings.connectionMode, ConnectionMode.iroh);
    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.unreachableCause, isNull);
  });

  test('si no responde por ninguno, queda en local y dice por qué', () async {
    final vm = await arrancar(_Agente(settings)..responde = {});
    await vm.pair(_pc);

    expect(vm.stage, AuthStage.welcome);
    expect(vm.checking, isFalse);
    expect(vm.unreachableCause, AgentUnavailableCause.timeout);
    expect(settings.connectionMode, ConnectionMode.local);
    expect(settings.agentAddress, _pc.address);
    expect(settings.paired, isFalse);
  });

  test('sin iroh en el QR no lo intenta', () async {
    final agente = _Agente(settings)..responde = {ConnectionMode.iroh};
    final vm = await arrancar(agente);
    await vm.pair(PairingData(address: _pc.address, fingerprint: _pc.fingerprint));

    expect(agente.peticiones, ['estado local ${_pc.address}']);
    expect(vm.stage, AuthStage.welcome);
  });

  test('si el PC ya tiene cuenta, pide el login y descarta el código', () async {
    final vm = await arrancar(_Agente(settings));
    await vm.pair(_otro);

    expect(vm.stage, AuthStage.needsLogin);
    expect(vm.takeRegistrationCode(), isNull);
  });

  test('sin cuenta y con el registro cerrado avisa en la bienvenida', () async {
    final vm = await arrancar(_Agente(settings, configurado: false));
    await vm.pair(_pc);

    expect(vm.stage, AuthStage.welcome);
    expect(vm.takeSessionNotice(), kRegistrationClosedPopup);
  });

  test('otro PC: cierra la sesión en el anterior y no manda su token al nuevo', () async {
    final (vm, agente) = await conSesion();
    await vm.pair(_otro);

    expect(agente.peticiones, ['logout local ${_pc.address}', 'estado local ${_otro.address}']);
    expect(await tokens.read(), isNull);
    expect(vm.token, isNull);
    expect(settings.lastNoticeId, isNull);
    expect(vm.stage, AuthStage.needsLogin);
  });

  test('otro PC con el anterior apagado: también olvida la sesión', () async {
    final (vm, agente) = await conSesion();
    agente.responde = {};
    await vm.pair(_otro);

    expect(await tokens.read(), isNull);
    expect(vm.stage, AuthStage.welcome);
    expect(settings.agentAddress, _otro.address);
  });

  test('la misma huella con otro identificador iroh cuenta como otro PC', () async {
    final (vm, agente) = await conSesion();
    await vm.pair(
      PairingData(address: _pc.address, fingerprint: _pc.fingerprint, irohId: 'e' * 64),
    );

    expect(agente.peticiones.first, startsWith('logout'));
    expect(await tokens.read(), isNull);
  });

  test('el mismo PC con otra dirección conserva la sesión y los avisos', () async {
    final (vm, agente) = await conSesion();
    await vm.pair(
      PairingData(address: '192.168.1.99:8443', fingerprint: _pc.fingerprint, irohId: _pc.irohId),
    );

    expect(agente.peticiones, ['sesion local 192.168.1.99:8443']);
    expect(vm.stage, AuthStage.loggedIn);
    expect(vm.token, 'token-pc');
    expect(settings.lastNoticeId, 40);
    expect(settings.paired, isTrue);
  });

  test('el mismo PC apagado no cierra la sesión', () async {
    final (vm, agente) = await conSesion();
    agente.responde = {};
    await vm.pair(_pc);

    expect(vm.stage, AuthStage.loggedIn);
    expect(vm.connected, isFalse);
    expect(await tokens.read(), 'token-pc');
  });

  test('el mismo PC, que había desemparejado el móvil: vuelve a la red local y al login', () async {
    final (vm, agente) = await conSesion();
    agente.desemparejado = true;
    await vm.pair(_pc);

    expect(vm.stage, AuthStage.needsLogin);
    expect(await tokens.read(), isNull);
    expect(settings.connectionMode, ConnectionMode.local);
    expect(settings.agentAddress, _pc.address);
    expect(settings.paired, isTrue);
  });
}
