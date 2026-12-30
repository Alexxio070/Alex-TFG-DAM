// Búsqueda del PC en la red local por mDNS.

import 'dart:io';

import 'package:bonsoir/bonsoir.dart';

import '../http/pinned_http_client.dart';
import '../models/settings.dart';
import '../repositories/agent_finder.dart';

const _searchTime = Duration(seconds: 4);

/// Dirección de un anuncio de Sysmote, o `null` si no es válida o es de otra versión.
String? announcedAddress(BonsoirService service) {
  if (service.attributes['v'] != '1') return null;
  for (final host in service.hostAddresses) {
    final address = '$host:${service.port}';
    if (InternetAddress.tryParse(host)?.type == InternetAddressType.IPv4 &&
        isValidAgentAddress(address)) {
      return address;
    }
  }
  return null;
}

/// [AgentFinder] con el buscador de servicios de Android.
class MdnsAgentFinder implements AgentFinder {
  @override
  Future<Set<String>> search() async {
    final found = <String>{};
    final discovery = BonsoirDiscovery(type: '_sysmote._tcp', printLogs: false);
    try {
      await discovery.initialize();
      final events = discovery.eventStream!.listen((event) {
        final service = event.service;
        if (service == null) return;
        if (event is BonsoirDiscoveryServiceFoundEvent) {
          service.resolve(discovery.serviceResolver).ignore();
        }
        if (announcedAddress(service) case final address?) found.add(address);
      }, onError: (_) {});
      await discovery.start();
      await Future<void>.delayed(_searchTime);
      await discovery.stop();
      await events.cancel();
    } on Exception {
      return found;
    }
    return found;
  }

  @override
  Future<bool> isAgent(String address, String fingerprint) =>
      presentsFingerprint(address, fingerprint);
}
