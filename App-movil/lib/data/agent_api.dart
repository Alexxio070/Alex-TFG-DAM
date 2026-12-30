// Peticiones JSON al agente, iguales por HTTPS y por iroh.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'http/pinned_http_client.dart';
import 'repositories/agent_exceptions.dart';
import 'repositories/auth_repository.dart';

/// Código con el que el agente cierra un WebSocket cuya sesión ya no vale.
const kSessionLostCode = 4001;

/// Habla con el agente. Cada variante solo decide por dónde ([client]), a qué dirección ([baseUri])
/// y cuánto esperar ([timeout]).
abstract class AgentApi {
  AgentApi(this._token);

  final String? Function() _token;

  HttpClient get client;
  Uri get baseUri;
  Duration get timeout;

  Map<String, String> get headers => {
    if (_token() case final token?) HttpHeaders.authorizationHeader: 'Bearer $token',
  };

  /// Devuelve el JSON de la respuesta. Lanza la excepción de sesión que toque,
  /// [AgentErrorException] si el agente rechaza la petición o [AgentUnavailableException].
  Future<Object?> request(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, String>? query,
  }) async {
    final (status, text) = await guarded(_send(method, path, body, query));
    final Object? json;
    try {
      json = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      throw AgentUnavailableException(kUnexpectedFormatMessage);
    }
    throwIfSessionError(status, json);
    if (status < 300) return json;
    final error = json is Map ? json : const {};
    throw AgentErrorException(
      error['error'] == 'no_encontrado'
          ? 'Actualiza el agente del PC para usar esta función'
          : '${error['mensaje'] ?? 'El agente respondió con el código $status'}',
      code: error['error'] as String?,
    );
  }

  /// Abre el WebSocket de [path]. Lanza [WebSocketException] si el agente lo rechaza o
  /// [AgentUnavailableException] si no se puede hablar con él.
  Future<WebSocket> openWebSocket(String path, {Map<String, String>? query}) async {
    final uri = baseUri.replace(
      scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
      path: path,
      queryParameters: query,
    );
    final connecting = WebSocket.connect('$uri', headers: headers, customClient: client);
    try {
      return await guarded(connecting);
    } on AgentUnavailableException {
      // Si conecta cuando ya nadie lo espera, no debe quedarse abierto.
      unawaited(connecting.then((socket) => socket.close(), onError: (_) {}));
      rethrow;
    }
  }

  Future<(int, String)> _send(
    String method,
    String path,
    Map<String, Object?>? body,
    Map<String, String>? query,
  ) async {
    final request = await client.openUrl(
      method,
      baseUri.replace(path: path, queryParameters: query),
    );
    headers.forEach(request.headers.set);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    return (response.statusCode, await utf8.decodeStream(response));
  }

  /// Espera [operation] como mucho [timeout] y traduce los fallos de conexión.
  Future<T> guarded<T>(Future<T> operation) async {
    try {
      return await operation.timeout(timeout);
    } on AgentUnavailableException {
      rethrow;
    } on WebSocketException {
      rethrow;
    } on TimeoutException {
      throw AgentUnavailableException(
        'El agente no respondió a tiempo',
        cause: AgentUnavailableCause.timeout,
      );
    } on HandshakeException {
      throw AgentUnavailableException(
        kFingerprintMismatchMessage,
        cause: AgentUnavailableCause.fingerprint,
      );
    } catch (_) {
      throw AgentUnavailableException(
        'No se pudo conectar con el agente',
        cause: AgentUnavailableCause.unreachable,
      );
    }
  }
}

/// Interpreta una respuesta del agente; si no tiene el formato esperado, lanza
/// [AgentUnavailableException].
T parseReply<T>(T Function() parse) {
  try {
    return parse();
  } on TypeError {
    throw AgentUnavailableException(kUnexpectedFormatMessage);
  }
}
