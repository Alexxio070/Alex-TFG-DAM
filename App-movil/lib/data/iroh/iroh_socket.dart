// Un stream de iroh con la forma de un Socket, para usarlo con el cliente HTTP de Dart.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'iroh_connection.dart';

/// Implementa solo lo que usan [HttpClient] y [WebSocket]. Si el agente no contesta nada en
/// [answerTimeout] llama a [onNoAnswer]: abrir un *stream* no falla aunque la conexión esté muerta.
class IrohSocket extends Stream<Uint8List> implements Socket {
  IrohSocket(this._channel, {required Duration answerTimeout, required void Function() onNoAnswer})
    : _answerTimer = Timer(answerTimeout, onNoAnswer);

  final IrohChannel _channel;
  final Timer _answerTimer;
  final _done = Completer<void>();
  Future<void> _writes = Future.value();

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _channel.input
      .map((data) {
        _answerTimer.cancel();
        return data;
      })
      .listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  // Un fallo al escribir no se propaga: la lectura del mismo stream también falla y avisa.
  @override
  void add(List<int> data) =>
      _writes = _writes.then((_) => _channel.write(data)).catchError((Object _) {});

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final data in stream) {
      add(data);
      await _writes;
    }
  }

  @override
  Future<void> flush() => _writes;

  @override
  Future<void> close() {
    _answerTimer.cancel();
    if (!_done.isCompleted) {
      _done.complete(_writes.then((_) => _channel.finish()).catchError((Object _) {}));
    }
    return _done.future;
  }

  @override
  void destroy() => close();

  @override
  Future<void> get done => _done.future;

  @override
  bool setOption(SocketOption option, bool enabled) => true;

  @override
  InternetAddress get address => InternetAddress.loopbackIPv4;

  @override
  InternetAddress get remoteAddress => InternetAddress.loopbackIPv4;

  @override
  int get port => 0;

  @override
  int get remotePort => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
