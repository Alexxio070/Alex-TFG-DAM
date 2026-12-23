# Pruebas de la terminal remota

## 1. Tests automáticos

| Archivo | Tests | Qué cubre |
|---|---|---|
| `agent/tests/test_terminal.py` | 21 | Rutas, WebSocket, reenganche y ventana del PC, con un tmux real en un servidor aparte |
| `App-movil/test/agent_terminal_repository_test.dart` | 9 | Las rutas y el WebSocket de la app contra un servidor local, a través de un *stream* de iroh simulado |
| `App-movil/test/terminal_viewmodel_test.dart` | 11 | El enganche de una pestaña: tamaño, cortes, segundo plano y teclas |
| `App-movil/test/terminal_text_filter_test.dart` | 2 | El filtro de títulos y las respuestas automáticas |
| `App-movil/test/terminal_widget_test.dart` | 15 | La pantalla: recuperar, abrir y cerrar pestañas, y avisos |

El detalle de cada uno está en [los tests del agente](../agente/tests.md) y [los de la app](../ui/tests.md). Los del agente nunca ven las terminales reales: cada test usa una carpeta temporal para el servidor de tmux.

## 2. Pruebas en el PC (23/12/2026)

Con el agente real en otros puertos y datos temporales. tmux 3.8a, kitty 0.51.1.

| Prueba | Resultado |
|---|---|
| Rechazo de una huella y de un token falsos, y de una terminal que no existe | Bien |
| Teclas, UTF-8 y cambio de tamaño con el repositorio HTTPS de la app | Bien |
| Cortar con un comando en marcha y volver | 3000 líneas, sin repetir ni perder ninguna (3 de 3 veces) |
| Crear la sesión, engancharse y recibir el primer texto, por HTTPS en el mismo PC | Entre 72 y 748 ms; el PC tenía otras tareas pesadas |
| Terminal quieta 62 s a través del túnel iroh, en el mismo PC | Sigue enganchada |
| `kill -9` al agente | Las sesiones siguen |
| Zsh, Bash y Fish como shell | Bien |

## 3. Pruebas en el móvil (23/12/2026)

Xiaomi Redmi 13C (Android 15) con el APK de *release*, hechas por el autor.

| Prueba | Red local | iroh con datos móviles |
|---|---|---|
| Shell real y `vim` | Bien | Bien |
| Comando largo: cerrar la app, esperar y volver | Bien | Bien |
| Modo avión 20 s con dos pestañas | Bien | — |
| Ventana en el PC, escribiendo desde los dos lados | Bien, tras quitar los puntos del relleno | — |
| `btop` | Arranca; para que quepa hay que configurarlo con menos paneles (`03-problemas-y-soluciones.md` §9) | — |

## 4. Sin probar

- Qué pasa con las terminales al cerrar la sesión del usuario en el PC, con *linger* y sin él.
- Que el teclado del móvil no pierda letras mientras se abre una terminal.
- La ventana del PC con Konsole, Alacritty, foot y GNOME Terminal.
- tmux 3.2, la versión mínima según su registro de cambios.
- La latencia al abrir una terminal desde el móvil, en red local y por relé: no se ha medido.
