// Texto compartido desde otras apps, por el canal que atiende ShareChannel.kt.

import 'package:flutter/services.dart';

import '../repositories/shared_text_source.dart';

/// [SharedTextSource] sobre la parte nativa de la app.
class AndroidSharedTextSource implements SharedTextSource {
  static const _channel = EventChannel('sysmote/share');

  @override
  Stream<String> get texts => _channel.receiveBroadcastStream().cast<String>();
}
