// Tests de AgentTerminalRepository y de IrohSocket: el cliente HTTP y WebSocket de verdad contra un
// servidor local, con un stream de iroh simulado en medio.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sysmote/data/agent_terminal_repository.dart';
import 'package:sysmote/data/iroh/iroh_connection.dart';
import 'package:sysmote/data/iroh/iroh_agent_api.dart';
import 'package:sysmote/data/repositories/agent_exceptions.dart';
import 'package:sysmote/data/repositories/auth_repository.dart';
import 'package:sysmote/data/repositories/terminal_repository.dart';

class _TcpChannel implements IrohChannel {
  _TcpChannel(this._socket);

  final Socket _socket;

  @override
  Stream<Uint8List> get input => _socket;

  @override
  Future<void> write(List<int> data) async => _socket.add(data);

  @override
  Future<void> finish() => _socket.close();
}

class _TcpLink implements IrohLink {
  _TcpLink(this._port);

  final int _port;
  bool closed = false;

  @override
  Future<IrohChannel> openChannel() async =>
      _TcpChannel(await Socket.connect(InternetAddress.loopbackIPv4, _port));

  @override
  Future<String> exchange(String request) => throw UnimplementedError();

  @override
  void close() => closed = true;
}

void main() {
  late HttpServer server;
  late _TcpLink link;
  late AgentTerminalRepository repo;
  late FutureOr<void> Function(HttpRequest request) handle;

  Future<void> reply(HttpRequest request, int status, [Object? body]) async {
    request.response.statusCode = status;
    if (body != null) request.response.write(jsonEncode(body));
    await request.response.close();
  }

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) => handle(request));
    link = _TcpLink(server.port);
    final api = IrohAgentApi(
      IrohConnection(() => 'a' * 64, connector: (_) async => link),
      () => 't0k3n',
    );
    repo = AgentTerminalRepository(() => api);
  });

  tearDown(() => server.close(force: true));

  Future<WebSocket> accept(void Function() attach) {
    final accepted = Completer<WebSocket>();
    handle = (request) async => accepted.complete(await WebSocketTransformer.upgrade(request));
    attach();
    return accepted.future;
  }

  test('crear manda la ventana y el token, y devuelve el identificador', () async {
    late String seen;
    handle = (request) async {
      final body = await utf8.decodeStream(request);
      seen =
          '${request.method} ${request.uri.path} ${request.headers.value('authorization')} $body';
      await reply(request, 201, {'id': 'abc', 'ventana': true});
    };

    expect(await repo.create(window: true), 'abc');
    expect(seen, 'POST /terminales Bearer t0k3n {"ventana":true}');
  });

  test('listar devuelve los identificadores en orden', () async {
    handle = (request) => reply(request, 200, {
      'terminales': [
        {'id': 'a', 'creada': 'x'},
        {'id': 'b', 'creada': 'y'},
      ],
    });

    expect(await repo.list(), ['a', 'b']);
  });

  test('cerrar una terminal que ya no existe no es un error', () async {
    handle = (request) => reply(request, 404, {'error': 'terminal_desconocida', 'mensaje': 'x'});

    await repo.close('a');
  });

  test('los errores del agente llegan con su mensaje, y los de sesión con su excepción', () async {
    handle = (request) =>
        reply(request, 503, {'error': 'tmux_no_disponible', 'mensaje': 'Falta «tmux» en el PC'});
    await expectLater(
      repo.create(window: false),
      throwsA(isA<AgentErrorException>().having((e) => e.message, 'message', contains('tmux'))),
    );

    handle = (request) => reply(request, 404, {'error': 'no_encontrado', 'mensaje': 'x'});
    await expectLater(
      repo.list(),
      throwsA(
        isA<AgentErrorException>().having((e) => e.message, 'message', contains('Actualiza')),
      ),
    );

    handle = (request) => reply(request, 401, {'error': 'sesion_caducada', 'mensaje': 'x'});
    await expectLater(repo.list(), throwsA(isA<SessionExpiredException>()));
    await expectLater(
      repo.attach('a', columns: 50, rows: 20),
      throwsA(isA<SessionExpiredException>()),
    );
  });

  test('engancharse a una terminal que ya no existe', () async {
    handle = (request) => reply(request, 404);

    await expectLater(
      repo.attach('a', columns: 50, rows: 20),
      throwsA(isA<TerminalClosedException>()),
    );
  });

  test('el enganche manda primero el tamaño y las teclas en binario', () async {
    late Future<TerminalLink> attaching;
    final socket = await accept(() => attaching = repo.attach('a', columns: 50, rows: 900));
    final received = StreamIterator(socket);
    final terminal = await attaching;
    terminal.send('ñ');

    await received.moveNext();
    expect(received.current, '{"columnas":50,"filas":300}');
    await received.moveNext();
    expect(received.current, utf8.encode('ñ'));
    await received.cancel();
  });

  test('un carácter partido entre dos mensajes llega entero', () async {
    late Future<TerminalLink> attaching;
    final socket = await accept(() => attaching = repo.attach('a', columns: 50, rows: 20));
    final terminal = await attaching;
    final bytes = utf8.encode('a€b');
    socket
      ..add(bytes.sublist(0, 2))
      ..add(bytes.sublist(2));
    unawaited(socket.close());

    expect(await terminal.output.join(), 'a€b');
  });

  test('el código de cierre dice si terminó la terminal, la sesión o solo la conexión', () async {
    Future<TerminalLink> closedWith(int code, String reason) async {
      late Future<TerminalLink> attaching;
      final socket = await accept(() => attaching = repo.attach('a', columns: 50, rows: 20));
      socket.listen((_) {});
      final terminal = await attaching;
      unawaited(socket.close(code, reason));
      return terminal;
    }

    await expectLater(
      (await closedWith(4000, 'terminal_cerrada')).output,
      emitsInOrder([emitsError(isA<TerminalClosedException>()), emitsDone]),
    );
    await expectLater(
      (await closedWith(4001, 'desemparejado')).output,
      emitsInOrder([emitsError(isA<UnpairedException>()), emitsDone]),
    );
    await expectLater((await closedWith(3000, 'reenganchar')).output, emitsDone);
  });

  test('si el agente no contesta, cierra la conexión iroh para poder reconectar', () async {
    handle = (_) {};

    final pending = repo.list();
    unawaited(expectLater(pending, throwsA(isA<AgentUnavailableException>())));
    await Future<void>.delayed(const Duration(milliseconds: 3300));

    expect(link.closed, isTrue);
    await server.close(force: true);
    await pending.then((_) {}, onError: (_) {});
  });
}
