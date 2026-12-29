// Servicio de avisos de Android, por el canal que atiende NoticeChannel.kt.

import 'package:flutter/services.dart';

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
  Future<void> start() => _channel.invokeMethod('start');

  @override
  Future<void> stop() => _channel.invokeMethod('stop');

  @override
  Future<void> setConnected(bool connected) => _channel.invokeMethod('setConnected', connected);

  @override
  Future<void> show({required int id, required String title, required String message}) =>
      _channel.invokeMethod('show', {'id': id, 'title': title, 'message': message});
}
