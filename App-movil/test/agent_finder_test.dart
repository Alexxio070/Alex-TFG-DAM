// Tests de la búsqueda del PC en la red local: qué anuncios se aceptan y qué rellena la app.

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/data/local/mdns_agent_finder.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_agent_finder.dart';
import 'helpers/app_harness.dart';

BonsoirService _anuncio({
  List<String> ips = const ['192.168.1.20'],
  int puerto = 8443,
  String version = '1',
}) => BonsoirService.ignoreNorms(
  name: 'Sysmote',
  type: '_sysmote._tcp',
  hostAddresses: ips,
  port: puerto,
  attributes: {'v': version},
);

Future<SettingsViewModel> _buscar(WidgetTester tester, Map<String, String> agents) async {
  await openSection(tester, 'Ajustes', root: app(agentFinder: FakeAgentFinder(agents)));
  await tester.scrollUntilVisible(
    find.text('Buscar en la red'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.text('Buscar en la red'));
  await tester.pump();
  await tester.tap(find.text('Buscar en la red'));
  await tester.pump();
  await tester.pump();
  return tester.element(find.text('Conexión con el PC')).read<SettingsViewModel>();
}

void main() {
  test('solo acepta anuncios con IPv4, puerto y versión válidos', () {
    expect(announcedAddress(_anuncio()), '192.168.1.20:8443');
    expect(announcedAddress(_anuncio(ips: ['fe80::1', '10.0.0.7'])), '10.0.0.7:8443');
    expect(announcedAddress(_anuncio(ips: ['fe80::1'])), isNull);
    expect(announcedAddress(_anuncio(ips: ['ejemplo.com'])), isNull);
    expect(announcedAddress(_anuncio(ips: [])), isNull);
    expect(announcedAddress(_anuncio(puerto: 0)), isNull);
    expect(announcedAddress(_anuncio(version: '2')), isNull);
  });

  testWidgets('rellena la dirección encontrada sin guardarla', (tester) async {
    final settings = await _buscar(tester, {'192.168.1.20:8443': 'a' * 64});

    expect(find.widgetWithText(TextField, '192.168.1.20:8443'), findsOneWidget);
    expect(settings.agentAddress, kDefaultAgentAddress);
    expect(settings.fingerprint, isEmpty);
  });

  testWidgets('con varios PC deja elegir', (tester) async {
    await _buscar(tester, {'192.168.1.20:8443': 'a' * 64, '192.168.1.30:8443': 'b' * 64});
    await tester.ensureVisible(find.text('192.168.1.30:8443'));
    await tester.pump();
    await tester.tap(find.text('192.168.1.30:8443'));
    await tester.pump();

    expect(find.widgetWithText(TextField, '192.168.1.30:8443'), findsOneWidget);
    expect(find.text('192.168.1.20:8443'), findsNothing);
  });

  testWidgets('si no encuentra ninguno lo dice', (tester) async {
    await _buscar(tester, {});
    expect(find.textContaining('No se ha encontrado ningún PC'), findsOneWidget);
  });
}
