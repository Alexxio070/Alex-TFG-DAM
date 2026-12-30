// Búsqueda en la red local simulada para los tests.

import 'package:sysmote/data/repositories/agent_finder.dart';

/// [AgentFinder] que encuentra las direcciones de [agents], cada una con la huella de su certificado.
class FakeAgentFinder implements AgentFinder {
  FakeAgentFinder([this.agents = const {}]);

  Map<String, String> agents;
  int searches = 0;
  final checked = <String>[];

  /// Se ejecuta durante la búsqueda, para cambiar algo mientras dura.
  Future<void> Function()? onSearch;

  @override
  Future<Set<String>> search() async {
    searches++;
    await onSearch?.call();
    return agents.keys.toSet();
  }

  @override
  Future<bool> isAgent(String address, String fingerprint) async {
    checked.add(address);
    return agents[address] == fingerprint;
  }
}
