// Tests de la dirección nueva del PC emparejado: cuándo se busca, qué se comprueba antes de guardarla
// y qué pasa con la sesión.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/http/pinned_http_client.dart';
import 'package:sysmote/data/models/auth.dart';
import 'package:sysmote/data/models/pairing_data.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/auth/auth_viewmodel.dart';
import 'package:sysmote/features/pairing/agent_locator.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_agent_finder.dart';
import 'fakes/fake_auth_repository.dart';
import 'fakes/in_memory_settings_repository.dart';
import 'fakes/in_memory_token_storage.dart';

final _huella = 'a' * 64;
const _antes = '192.168.1.20:8443';
const _ahora = '192.168.1.77:8443';
const _impostor = '192.168.1.66:8443';

/// Agente que solo responde en [direccion] y apunta a qué dirección va cada petición.
class _Agente extends FakeAuthRepository {
  _Agente(this.settings);

  final SettingsViewModel settings;
  String direccion = _antes;
  AgentUnavailableCause causa = AgentUnavailableCause.timeout;
  final peticiones = <String>[];

  void _llega(String peticion) {
    peticiones.add('$peticion ${settings.agentAddress}');
    if (settings.agentAddress != direccion) throw AgentUnavailableException('x', cause: causa);
  }

  @override
  Future<AgentStatus> status() async {
    _llega('estado');
    return super.status();
  }

  @override
  Future<SessionInfo> session() async {
    _llega('sesion');
    return SessionInfo(usuario: 'alex', dispositivo: 'Pixel 8', creada: DateTime.now());
  }
}

void main() {
  late SettingsViewModel settings;
  late FakeAgentFinder finder;
  late AgentLocator locator;
  late DateTime ahora;

  setUp(() async {
    settings = SettingsViewModel(InMemorySettingsRepository());
    await Future<void>.delayed(Duration.zero);
    await settings.setAgent(
      PairingData(address: _antes, fingerprint: _huella, irohId: 'b' * 64),
      ConnectionMode.local,
    );
    await settings.setPaired(true);
    await settings.setLastNoticeId(40);
    finder = FakeAgentFinder({_impostor: 'c' * 64, _ahora: _huella});
    ahora = DateTime(2026);
    locator = AgentLocator(finder, settings, now: () => ahora);
  });

  group('AgentLocator', () {
    test('guarda la dirección con la huella guardada y conserva lo demás', () async {
      expect(await locator.relocate(), isTrue);

      expect(finder.checked, [_impostor, _ahora]);
      expect(settings.agentAddress, _ahora);
      expect(settings.fingerprint, _huella);
      expect(settings.irohId, 'b' * 64);
      expect(settings.paired, isTrue);
      expect(settings.lastNoticeId, 40);
    });

    test('un anuncio con otro certificado no cambia nada', () async {
      finder.agents = {_impostor: 'c' * 64};
      expect(await locator.relocate(), isFalse);
      expect(settings.agentAddress, _antes);
    });

    test('no busca en modo iroh ni sin emparejar', () async {
      await settings.setConnectionMode(ConnectionMode.iroh);
      expect(await locator.relocate(), isFalse);
      await settings.setConnectionMode(ConnectionMode.local);
      await settings.setPaired(false);
      expect(await locator.relocate(), isFalse);
      expect(finder.searches, 0);
    });

    test('espera 30 segundos entre búsquedas', () async {
      finder.agents = {};
      await locator.relocate();
      ahora = ahora.add(const Duration(seconds: 29));
      await locator.relocate();
      expect(finder.searches, 1);
      ahora = ahora.add(const Duration(seconds: 1));
      await locator.relocate();
      expect(finder.searches, 2);
    });

    test('con muchos anuncios falsos solo prueba ocho', () async {
      finder.agents = {for (var i = 1; i <= 50; i++) '10.0.0.$i:8443': 'c' * 64};
      await locator.relocate();
      expect(finder.checked, hasLength(8));
    });

    test('si la conexión cambia mientras busca, no la pisa', () async {
      finder.onSearch = () => settings.setAgentAddress('10.0.0.5:8443');
      expect(await locator.relocate(), isFalse);
      expect(settings.agentAddress, '10.0.0.5:8443');
    });
  });

  group('AuthViewModel', () {
    late InMemoryTokenStorage tokens;
    late _Agente agente;

    Future<AuthViewModel> arrancar() async {
      final vm = AuthViewModel(
        agente,
        tokens,
        isPaired: () => settings.paired,
        markPaired: () => settings.setPaired(true),
        relocate: locator.relocate,
      );
      addTearDown(vm.dispose);
      await pumpEventQueue();
      return vm;
    }

    setUp(() async {
      tokens = InMemoryTokenStorage();
      await tokens.write('token-pc');
      agente = _Agente(settings);
    });

    test('al abrir la app entra en la dirección nueva con la misma sesión', () async {
      agente.direccion = _ahora;
      final vm = await arrancar();

      expect(vm.stage, AuthStage.loggedIn);
      expect(vm.token, 'token-pc');
      expect(vm.checking, isFalse);
      expect(vm.unreachableCause, isNull);
      expect(agente.peticiones, ['sesion $_antes', 'sesion $_ahora']);
    });

    test('con la sesión abierta recupera la conexión sin salir', () async {
      final vm = await arrancar();
      agente.direccion = _ahora;
      await vm.checkSession();

      expect(vm.stage, AuthStage.loggedIn);
      expect(vm.connected, isTrue);
      expect(settings.agentAddress, _ahora);
      expect(agente.peticiones, isNot(contains(contains(_impostor))));
    });

    test('también busca si en la dirección antigua responde otro equipo', () async {
      agente
        ..direccion = _ahora
        ..causa = AgentUnavailableCause.fingerprint;
      expect((await arrancar()).stage, AuthStage.loggedIn);
    });

    test('si no lo encuentra conserva la sesión y dice por qué', () async {
      finder.agents = {_impostor: 'c' * 64};
      agente.direccion = _ahora;
      final vm = await arrancar();

      expect(vm.stage, AuthStage.welcome);
      expect(vm.checking, isFalse);
      expect(vm.unreachableCause, AgentUnavailableCause.timeout);
      expect(await tokens.read(), 'token-pc');
      expect(agente.peticiones, ['sesion $_antes']);
    });

    test('si el agente responde no busca', () async {
      final vm = await arrancar();
      await vm.checkSession();
      expect(finder.searches, 0);
    });
  });

  group('presentsFingerprint', () {
    late SecureServerSocket server;
    late String huella;
    final recibido = <int>[];

    setUpAll(() async {
      final dir = await Directory.systemTemp.createTemp('sysmote_test');
      final cert = '${dir.path}/cert.pem';
      final key = '${dir.path}/key.pem';
      final result = await Process.run('openssl', [
        ...['req', '-x509', '-newkey', 'ec', '-pkeyopt', 'ec_paramgen_curve:prime256v1'],
        ...['-nodes', '-days', '1', '-subj', '/CN=sysmote', '-keyout', key, '-out', cert],
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final context = SecurityContext()
        ..useCertificateChain(cert)
        ..usePrivateKey(key);
      final der = await Process.run('openssl', [
        ...['x509', '-in', cert, '-noout', '-fingerprint', '-sha256'],
      ]);
      huella = '${der.stdout}'.trim().split('=').last.replaceAll(':', '').toLowerCase();
      server = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, context);
      server.listen((socket) => socket.listen(recibido.addAll, onError: (_) {}), onError: (_) {});
      await dir.delete(recursive: true);
    });

    tearDownAll(() => server.close());

    test('solo acepta el certificado de la huella y no envía datos', () async {
      final address = '127.0.0.1:${server.port}';
      expect(await presentsFingerprint(address, huella), isTrue);
      expect(await presentsFingerprint(address, 'c' * 64), isFalse);
      expect(await presentsFingerprint(address, ''), isFalse);
      expect(recibido, isEmpty);
    });

    test('un puerto cerrado o que no habla TLS no vale', () async {
      final mudo = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      mudo.listen((_) {});
      expect(await presentsFingerprint('127.0.0.1:${mudo.port}', huella), isFalse);
      final port = mudo.port;
      await mudo.close();
      expect(await presentsFingerprint('127.0.0.1:$port', huella), isFalse);
    });
  });
}
