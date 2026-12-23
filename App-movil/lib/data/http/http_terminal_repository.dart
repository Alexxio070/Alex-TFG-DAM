// Terminales del agente por HTTPS con la huella del certificado fijada.

import 'dart:io';

import '../agent_terminal_repository.dart';
import 'pinned_http_client.dart';

/// Habla con las terminales del agente por HTTPS (USB o red local).
class HttpTerminalRepository extends AgentTerminalRepository {
  HttpTerminalRepository(this._address, String Function() fingerprint, super.token)
    : client = pinnedHttpClient(fingerprint);

  final String Function() _address;

  @override
  final HttpClient client;

  @override
  Uri get baseUri => Uri.parse('https://${_address()}');

  @override
  Duration get timeout => const Duration(seconds: 3);
}
