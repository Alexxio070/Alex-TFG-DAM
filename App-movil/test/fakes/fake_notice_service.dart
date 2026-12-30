// Servicio de avisos en memoria para los tests.

import 'package:sysmote/data/models/notice.dart';
import 'package:sysmote/data/repositories/notice_service.dart';

/// [NoticeService] que apunta lo que se le pide.
class FakeNoticeService implements NoticeService {
  bool permission = true;
  NoticePermissions granted = const NoticePermissions(notifications: true, battery: true);
  NoticeCut? cut;
  final opened = <String>[];
  bool running = false;
  bool connected = false;
  int batteryRequests = 0;
  final shown = <(int, String, String)>[];

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> requestBatteryExemption() async => batteryRequests++;

  @override
  Future<NoticePermissions> permissions() async => granted;

  @override
  Future<NoticeCut?> takeCut() async {
    final taken = cut;
    cut = null;
    return taken;
  }

  @override
  Future<String> manufacturer() async => 'Xiaomi';

  @override
  Future<void> openAutostartSettings() async => opened.add('inicio automático');

  @override
  Future<void> openAppSettings() async => opened.add('app');

  @override
  Future<void> start() async => running = true;

  @override
  Future<void> stop() async => running = false;

  @override
  Future<void> setConnected(bool connected) async => this.connected = connected;

  @override
  Future<void> show({required int id, required String title, required String message}) async =>
      shown.add((id, title, message));
}
