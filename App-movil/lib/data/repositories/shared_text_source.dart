// Interfaz del texto que llega de otras apps.

/// Texto compartido con Sysmote desde el menú «Compartir» de Android.
abstract class SharedTextSource {
  /// El que esperaba al arrancar y los que lleguen después.
  Stream<String> get texts;
}
