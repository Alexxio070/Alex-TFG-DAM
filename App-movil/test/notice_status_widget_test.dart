// Tests del estado de los avisos: corte y permisos al abrir la app, y ayuda según la marca.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/app.dart';
import 'package:sysmote/core/theme/app_theme.dart';
import 'package:sysmote/core/theme/app_tokens.dart';
import 'package:sysmote/data/models/brand_help.dart';
import 'package:sysmote/data/models/notice.dart';
import 'package:sysmote/data/repositories/notice_service.dart';
import 'package:sysmote/features/notices/notice_help_view.dart';
import 'package:sysmote/features/notices/notice_status_viewmodel.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_notice_service.dart';
import 'helpers/app_harness.dart';

void main() {
  late FakeNoticeService service;

  setUp(() => service = FakeNoticeService());

  // Lo que ocurre al volver a la app.
  Future<void> refresh(WidgetTester tester) async {
    final context = tester.element(find.byType(SysmoteApp));
    await Provider.of<NoticeStatusViewModel>(context, listen: false).refresh();
    await tester.pump();
    await tester.pump();
  }

  // Abre Ajustes con los avisos activados o no y vuelve a la app.
  Future<void> openWith(WidgetTester tester, {required bool enabled}) async {
    await openSection(
      tester,
      'Ajustes',
      root: app(noticeService: service),
      size: const Size(390, 1800),
    );
    final context = tester.element(find.byType(SysmoteApp));
    await Provider.of<SettingsViewModel>(context, listen: false).setReceiveNotices(enabled);
    await refresh(tester);
  }

  testWidgets('cuenta el corte una sola vez y lleva a la ayuda', (tester) async {
    service.cut = NoticeCut(from: DateTime(2026, 12, 30, 2, 10), to: DateTime(2026, 12, 30, 7, 45));
    await openWith(tester, enabled: true);

    expect(find.text('Los avisos se cortaron'), findsOneWidget);
    expect(find.textContaining('30/12/2026 02:10:00'), findsOneWidget);
    expect(find.textContaining('30/12/2026 07:45:00'), findsOneWidget);

    await tester.tap(find.text('Ver ayuda').last);
    await pumpFor(tester, 600);
    expect(find.textContaining('En Xiaomi:'), findsOneWidget);
    expect(find.text('Los avisos se cortaron'), findsNothing);
  });

  testWidgets('si falta un permiso avisa y deja pedirlo desde Ajustes', (tester) async {
    service.granted = const NoticePermissions(notifications: true, battery: false);
    await openWith(tester, enabled: true);
    expect(find.text('Falta un permiso para los avisos'), findsOneWidget);
    await tester.tap(find.text('Permitir').last);
    await tester.pump();
    expect(service.batteryRequests, 1);

    await tester.tap(find.text('Permitir'));
    expect(service.batteryRequests, 2);

    service
      ..granted = const NoticePermissions(notifications: false, battery: true)
      ..permission = false;
    await refresh(tester);
    await tester.tap(find.text('Cerrar'));
    await tester.pump();
    await tester.tap(find.text('Permitir'));
    await tester.pump();
    expect(service.opened, ['app']);
  });

  testWidgets('con los avisos apagados no comprueba nada', (tester) async {
    service
      ..cut = NoticeCut(from: DateTime(2026), to: DateTime(2026))
      ..granted = const NoticePermissions(notifications: false, battery: false);
    await openWith(tester, enabled: false);

    expect(find.text('Los avisos se cortaron'), findsNothing);
    expect(find.text('Falta un permiso'), findsNothing);
    expect(find.text('Si dejan de llegar'), findsNothing);
  });

  testWidgets('la ayuda de Xiaomi abre el inicio automático', (tester) async {
    await tester.pumpWidget(
      Provider<NoticeService>.value(
        value: service,
        child: MaterialApp(
          theme: buildTheme(dark: false, accent: kAccentColors.first),
          home: NoticeHelpView(help: helpForManufacturer('Xiaomi')),
        ),
      ),
    );

    expect(find.textContaining('Sin restricciones'), findsOneWidget);
    await tester.tap(find.text('Abrir inicio automático'));
    await tester.tap(find.text('Abrir ajustes de la app'));
    expect(service.opened, ['inicio automático', 'app']);
  });

  test('una marca desconocida recibe la ayuda general, sin botón de inicio automático', () {
    expect(helpForManufacturer('samsung').name, 'Samsung');
    expect(helpForManufacturer('Google').name, 'este móvil');
    expect(helpForManufacturer('').hasAutostartScreen, isFalse);
  });
}
