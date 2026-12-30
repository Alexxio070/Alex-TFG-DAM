// Texto compartido simulado para los tests.

import 'dart:async';

import 'package:sysmote/data/repositories/shared_text_source.dart';

/// [SharedTextSource] al que se le envía el texto con [share].
class FakeSharedTextSource implements SharedTextSource {
  final _controller = StreamController<String>();

  void share(String text) => _controller.add(text);

  @override
  Stream<String> get texts => _controller.stream;
}
