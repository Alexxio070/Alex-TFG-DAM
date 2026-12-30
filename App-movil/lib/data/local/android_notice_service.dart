// Servicio de avisos de Android, por el canal que atiende NoticeChannel.kt.

import 'package:flutter/services.dart';

import '../models/notice.dart';
import '../repositories/notice_service.dart';

/// [NoticeService] sobre la parte nativa de la app.
class AndroidNoticeService implements NoticeService {
  static const _channel = MethodChannel('sysmote/notices');

  @override
  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  @override
  Future<void> requestBatteryExemption() => _channel.invokeMethod('requestBatteryExemption');

  @override
  Future<NoticePermissions> permissions() async {
    final granted = (await _channel.invokeMapMethod<String, bool>('permissions'))!;
    return NoticePermissions(
      notifications: granted['notifications']!,
      battery: granted['battery']!,
    );
  }

  @override
  Future<NoticeCut?> takeCut() async {
    final cut = await _channel.invokeListMethod<int>('takeCut');
    if (cut == null) return null;
    return NoticeCut(
      from: DateTime.fromMillisecondsSinceEpoch(cut.first),
      to: DateTime.fromMillisecondsSinceEpoch(cut.last),
    );
  }

  @override
  Future<String> manufacturer() async => (await _channel.invokeMethod<String>('manufacturer'))!;

  @override
  Future<void> openAutostartSettings() => _channel.invokeMethod('openAutostartSettings');

  @override
  Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');

  @override
  Future<void> start() => _channel.invokeMethod('start');

  @override
  Future<void> stop() => _channel.invokeMethod('stop');

  @override
  Future<void> setConnected(bool connected) => _channel.invokeMethod('setConnected', connected);

  @override
  Future<void> show({required int id, required String title, required String message}) =>
      _channel.invokeMethod('show', {'id': id, 'title': title, 'message': message});
}
