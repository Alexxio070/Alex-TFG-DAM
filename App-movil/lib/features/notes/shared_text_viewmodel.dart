// Texto compartido desde otras apps que espera a convertirse en nota.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/shared_text_source.dart';

/// Guarda en memoria cada texto compartido hasta que se guarda o se descarta su nota. Así no se
/// pierde si antes hay que iniciar sesión.
class SharedTextViewModel extends ChangeNotifier {
  SharedTextViewModel(SharedTextSource source) {
    _subscription = source.texts.listen((text) {
      _pending.add(text);
      notifyListeners();
    });
  }

  late final StreamSubscription<String> _subscription;
  final _pending = <String>{};

  List<String> get pending => List.of(_pending);

  /// Olvida [text]: su nota ya se ha guardado o se ha cerrado sin guardar.
  void remove(String text) => _pending.remove(text);

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
