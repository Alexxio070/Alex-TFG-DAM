// Contrato para buscar el PC en la red local.

/// Busca agentes que se anuncian en la red local. Cualquiera puede anunciarse: solo aporta la
/// dirección, y quien la use tiene que comprobar la huella del certificado.
abstract class AgentFinder {
  /// Direcciones `ip:puerto` anunciadas; vacío si no hay ninguna o no se puede buscar.
  Future<Set<String>> search();

  /// Si en [address] responde el PC cuyo certificado tiene la huella [fingerprint].
  Future<bool> isAgent(String address, String fingerprint);
}
