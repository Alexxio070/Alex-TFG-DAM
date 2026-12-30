// Tests de las reglas de alerta: lista, interruptor, formulario, validación, borrado y errores.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/app.dart';
import 'package:sysmote/core/widgets/app_button.dart';
import 'package:sysmote/core/widgets/app_switch.dart';
import 'package:sysmote/data/models/alert_rule.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_rule_repository.dart';
import 'helpers/app_harness.dart';

const _cpu = AlertRule(
  id: 1,
  name: 'CPU alta',
  metric: RuleMetric.cpu,
  above: true,
  threshold: 90,
  duration: Duration(minutes: 2),
  cooldown: Duration(minutes: 10),
);
const _temperature = AlertRule(
  id: 2,
  name: 'Calor',
  metric: RuleMetric.temperature,
  above: true,
  threshold: 85,
  duration: Duration.zero,
  cooldown: Duration(seconds: 90),
  active: false,
);

void main() {
  late FakeRuleRepository repository;

  setUp(() => repository = FakeRuleRepository([_cpu, _temperature]));

  Future<void> open(WidgetTester tester, {TempUnit unit = TempUnit.celsius}) async {
    await openSection(
      tester,
      'Avisos',
      root: app(ruleRepository: repository),
      size: const Size(390, 1100),
    );
    final context = tester.element(find.byType(SysmoteApp));
    await Provider.of<SettingsViewModel>(context, listen: false).setTempUnit(unit);
    await tester.tap(find.bySemanticsLabel('Reglas de alerta'));
    await pumpFor(tester, 600);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await pumpFor(tester, 600);
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
    matching: find.byType(TextField),
  );

  bool canSave(WidgetTester tester) =>
      tester.widget<AppButton>(find.widgetWithText(AppButton, 'Guardar')).onPressed != null;

  testWidgets('lista las reglas con su condición', (tester) async {
    await open(tester);

    expect(find.text('CPU a más de 90 % durante 2 min'), findsOneWidget);
    expect(find.text('Un aviso cada 10 min como mucho'), findsOneWidget);
    expect(find.text('Temperatura a más de 85 °C'), findsOneWidget);
    expect(find.text('Un aviso cada 1,5 min como mucho'), findsOneWidget);
  });

  testWidgets('el interruptor activa y desactiva sin cambiar lo demás', (tester) async {
    await open(tester);

    await tap(tester, find.byType(AppSwitch).first);

    final rule = repository.rules.first;
    expect((rule.active, rule.name, rule.threshold), (false, 'CPU alta', 90));
    expect(tester.widget<AppSwitch>(find.byType(AppSwitch).first).value, isFalse);
  });

  testWidgets('crea una regla de disco con su partición', (tester) async {
    repository.rules = [];
    await open(tester);
    expect(find.textContaining('Pulsa «+»'), findsOneWidget);

    await tap(tester, find.bySemanticsLabel('Nueva regla'));
    await tester.enterText(field('Nombre'), 'Disco lleno');
    await tap(tester, find.text('Disco'));
    expect(canSave(tester), isFalse);
    await tap(tester, find.text('/home'));
    await tester.enterText(field('Límite (%)'), '92,5');
    await tester.pump();
    await tap(tester, find.text('Guardar'));

    final rule = repository.rules.single;
    expect((rule.id, rule.metric, rule.partition), (null, RuleMetric.disk, 'home'));
    expect((rule.threshold, rule.above, rule.active), (92.5, true, true));
    expect(find.text('Disco lleno'), findsOneWidget);
  });

  testWidgets('cambiar de disco a otra métrica no guarda la partición', (tester) async {
    await open(tester);
    await tap(tester, find.text('CPU alta'));
    await tap(tester, find.text('Disco'));
    await tap(tester, find.text('/home'));
    await tap(tester, find.text('RAM'));
    await tap(tester, find.text('Guardar'));

    final rule = repository.rules.first;
    expect((rule.metric, rule.partition), (RuleMetric.ram, null));
  });

  testWidgets('en °F el límite se muestra y se guarda convertido', (tester) async {
    await open(tester, unit: TempUnit.fahrenheit);
    expect(find.text('Temperatura a más de 185 °F'), findsOneWidget);

    await tap(tester, find.text('Calor'));
    await tester.enterText(field('Límite (°F)'), '194');
    await tester.pump();
    await tap(tester, find.text('Guardar'));

    final rule = repository.rules.last;
    expect((rule.threshold, rule.cooldown, rule.active), (90, _temperature.cooldown, false));
  });

  testWidgets('no deja guardar valores que el agente no admite', (tester) async {
    await open(tester);
    await tap(tester, find.text('CPU alta'));

    for (final (label, wrong, right) in [
      ('Límite (%)', '101', '90'),
      ('Límite (%)', 'abc', '90'),
      ('Minutos seguidos antes de avisar', '1441', '0'),
      ('Minutos entre un aviso y el siguiente', '0,5', '1'),
      ('Nombre', '  ', 'CPU'),
      ('Nombre', 'a' * 51, 'a' * 50),
    ]) {
      await tester.enterText(field(label), wrong);
      await tester.pump();
      expect(canSave(tester), isFalse, reason: '$label: $wrong');
      await tester.enterText(field(label), right);
      await tester.pump();
      expect(canSave(tester), isTrue, reason: '$label: $right');
    }
  });

  testWidgets('borra una regla con confirmación', (tester) async {
    await open(tester);
    await tap(tester, find.text('CPU alta'));
    await tap(tester, find.text('Eliminar'));
    expect(repository.rules, hasLength(2));

    await tap(tester, find.text('Eliminar').last);
    expect(repository.rules.single.name, 'Calor');
    expect(find.text('CPU alta'), findsNothing);
  });

  testWidgets('si el PC no responde lo dice en la lista y en el formulario', (tester) async {
    await open(tester);
    await tap(tester, find.text('CPU alta'));
    repository.error = AgentUnavailableException('No se pudo conectar con el agente');
    await tap(tester, find.text('Guardar'));
    expect(find.text('No se pudo conectar con el agente'), findsOneWidget);
    expect(find.text('Editar regla'), findsOneWidget);

    await tap(tester, find.bySemanticsLabel('Cerrar sin guardar'));
    await tap(tester, find.byType(AppSwitch).first);
    expect(find.text('No se pudo conectar con el agente'), findsOneWidget);

    repository.error = null;
    await tap(tester, find.text('Reintentar'));
    expect(find.text('Reintentar'), findsNothing);
  });
}
