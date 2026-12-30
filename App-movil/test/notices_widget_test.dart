// Tests de la pantalla de Avisos: lista, filtros, búsqueda, detalle, borrado y errores.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sysmote/app.dart';
import 'package:sysmote/data/models/notice.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/features/settings/settings_viewmodel.dart';

import 'fakes/fake_notice_repository.dart';
import 'helpers/app_harness.dart';

void main() {
  late FakeNoticeRepository repository;

  setUp(() {
    repository = FakeNoticeRepository()
      ..history = [
        testNotice(3, origin: NoticeOrigin.rule, title: 'CPU alta', message: 'CPU: 93,4 %'),
        testNotice(2, origin: NoticeOrigin.macro, title: 'Compilar', message: 'Ha terminado bien'),
        testNotice(1, title: 'Aviso del PC', message: 'Copia hecha', read: true),
      ];
  });

  Future<void> open(WidgetTester tester) =>
      openSection(tester, 'Avisos', root: app(noticeRepository: repository));

  testWidgets('lista los avisos y distingue los que están sin leer', (tester) async {
    await open(tester);

    expect(find.text('CPU alta'), findsOneWidget);
    expect(find.text('Copia hecha'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^CPU alta(.|\n)*Sin leer|Sin leer(.|\n)*CPU alta')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'Aviso del PC(.|\n)*Sin leer')), findsNothing);
  });

  testWidgets('filtra por origen, sin leer y texto', (tester) async {
    await open(tester);

    await tester.tap(find.text('Reglas'));
    await tester.pump();
    expect(find.text('CPU alta'), findsOneWidget);
    expect(find.text('Compilar'), findsNothing);

    await tester.tap(find.text('PC'));
    await tester.pump();
    await tester.ensureVisible(find.text('Sin leer'));
    await tester.pump();
    await tester.tap(find.text('Sin leer'));
    await tester.pump();
    expect(find.text('Ningún aviso cumple los filtros'), findsOneWidget);

    await tester.ensureVisible(find.text('Todos'));
    await tester.pump();
    await tester.tap(find.text('Todos'));
    await tester.enterText(find.byType(TextField), 'terminado');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('Compilar'), findsOneWidget);
    expect(find.text('CPU alta'), findsNothing);
  });

  testWidgets('abrir un aviso lo marca como leído y se puede dejar sin leer', (tester) async {
    await open(tester);

    await tester.tap(find.text('CPU alta'));
    await tester.pump();
    await tester.pump();
    expect(repository.history.first.read, isTrue);
    expect(find.textContaining('30/12/2026 12:03:00'), findsOneWidget);

    await tester.tap(find.text('Dejar sin leer'));
    await tester.pump();
    expect(repository.history.first.read, isFalse);
  });

  testWidgets('borra un aviso y vacía el historial con confirmación', (tester) async {
    await open(tester);

    await tester.tap(find.text('Compilar'));
    await tester.pump();
    await tester.tap(find.text('Borrar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Compilar'), findsNothing);
    expect(repository.history, hasLength(2));

    await tester.tap(find.bySemanticsLabel('Vaciar avisos'));
    await tester.pump();
    expect(repository.history, hasLength(2));
    await tester.tap(find.text('Vaciar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Aún no hay avisos'), findsOneWidget);
    expect(find.bySemanticsLabel('Vaciar avisos'), findsNothing);
  });

  testWidgets('si el PC no responde lo dice y deja reintentar', (tester) async {
    repository.historyError = AgentUnavailableException('No se pudo conectar con el agente');
    await open(tester);
    expect(find.text('No se pudo conectar con el agente'), findsOneWidget);

    repository.historyError = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('CPU alta'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('se actualiza sola cuando llega un aviso nuevo', (tester) async {
    await open(tester);

    repository.history = [testNotice(4, title: 'Recién llegado'), ...repository.history];
    final context = tester.element(find.byType(SysmoteApp));
    await Provider.of<SettingsViewModel>(context, listen: false).setLastNoticeId(4);
    await tester.pump();
    await tester.pump();

    expect(find.text('Recién llegado'), findsOneWidget);
  });

  testWidgets('en una pantalla estrecha los filtros no se salen', (tester) async {
    await open(tester);

    tester.view.physicalSize = const Size(320, 640) * 3;
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Sin leer'), findsOneWidget);
  });
}
