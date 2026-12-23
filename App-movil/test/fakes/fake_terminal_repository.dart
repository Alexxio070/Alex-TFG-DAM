// Terminales en memoria para los tests.

import 'dart:async';

import 'package:sysmote/data/repositories/terminal_repository.dart';

/// [TerminalRepository] con las sesiones en una lista. Al engancharse, envía [screen].
class FakeTerminalRepository implements TerminalRepository {
  final sessions = <String>[];
  final windows = <bool>[];
  final links = <FakeTerminalLink>[];
  String screen = 'usuario@pc:~\$ ';

  /// Si no son `null`, las llamadas de ese tipo fallan con ese error.
  Object? createError;
  Object? listError;
  Object? closeError;
  Object? attachError;

  /// Si no es `null`, crear una sesión espera a que se complete.
  Completer<void>? creating;
  var _created = 0;

  @override
  Future<String> create({required bool window}) async {
    await creating?.future;
    if (createError case final error?) throw error;
    final id = 's${++_created}';
    sessions.add(id);
    windows.add(window);
    return id;
  }

  @override
  Future<List<String>> list() async {
    if (listError case final error?) throw error;
    return [...sessions];
  }

  @override
  Future<void> close(String id) async {
    if (closeError case final error?) throw error;
    sessions.remove(id);
  }

  @override
  Future<TerminalLink> attach(String id, {required int columns, required int rows}) async {
    if (attachError case final error?) throw error;
    if (!sessions.contains(id)) throw TerminalClosedException();
    final link = FakeTerminalLink(id, (columns, rows))..write(screen);
    links.add(link);
    return link;
  }
}

class FakeTerminalLink implements TerminalLink {
  FakeTerminalLink(this.id, (int, int) size) : sizes = [size];

  final String id;
  final List<(int, int)> sizes;
  final sent = <String>[];
  final _output = StreamController<String>();
  bool detached = false;

  @override
  Stream<String> get output => _output.stream;

  void write(String text) => _output.add(text);

  /// Termina el enganche: sin [reason], como un corte de red.
  void end([Object? reason]) {
    if (reason != null) _output.addError(reason);
    _output.close();
  }

  @override
  void send(String data) => sent.add(data);

  @override
  void resize(int columns, int rows) => sizes.add((columns, rows));

  @override
  void detach() {
    detached = true;
    _output.close();
  }
}
