# xterm.dart en la app

Documento breve sobre el paquete que dibuja la terminal remota. Versión usada: `xterm 4.0.0` (pub.dev, repositorio TerminalStudio/xterm.dart). La API descrita se ha comprobado leyendo el código fuente de esa versión (12/10/2026).

## Qué es

Un **emulador de terminal** para Flutter. Un shell no envía texto plano: envía secuencias de escape (colores, mover el cursor, borrar línea o pantalla, modo pantalla completa). El paquete las interpreta y pinta el resultado. Tiene dos piezas:

| Pieza | Qué hace |
|---|---|
| `Terminal` | El modelo: guarda la pantalla y el historial, interpreta lo que recibe y genera lo que se envía al shell. No tiene interfaz. |
| `TerminalView` | El widget que dibuja un `Terminal`, gestiona el teclado, la selección y el scroll. |

## Cómo se ha implementado

Hay dos niveles de `ViewModel`. `TerminalTabsViewModel` (uno, global) gestiona la lista de pestañas; cada pestaña es un `TerminalViewModel` independiente, con su propio `Terminal` de `xterm.dart` y su propio enganche (`TerminalLink`) a una sesión del agente. El `TerminalRepository` es uno solo para todas:

```
Teclado / teclas extra
        │  (texto o teclas)
        ▼
   Terminal.onOutput ──► TerminalViewModel ──► TerminalLink.send ──► WebSocket ──► agente (tmux)
                                                                                      │
   TerminalView ◄── Terminal.write ◄── TerminalViewModel ◄── TerminalLink.output ◄────┘

   TerminalTabsBar ──► TerminalTabsViewModel.addTab/selectTab/closeTab ──► crea/cierra TerminalViewModel
```

| Archivo (`App-movil/lib/`) | Responsabilidad |
|---|---|
| `features/terminal/terminal_tabs_viewmodel.dart` | Lista de pestañas: recuperar las sesiones abiertas en el PC, crear, seleccionar, cerrar (con límite de `kMaxTerminalTabs`), avisos, y soltar los enganches en segundo plano o al perder la sesión de usuario. |
| `features/terminal/terminal_viewmodel.dart` | Una pestaña: crea la sesión, se engancha, se vuelve a enganchar si se corta, envía el tamaño y gestiona CTRL y ALT pegajosos. |
| `features/terminal/terminal_text_filter.dart` | Quita los títulos de ventana de la salida y reconoce las respuestas automáticas de `xterm.dart` (ver «Lo que hay que filtrar»). |
| `features/terminal/terminal_view.dart` | Pantalla: barra de pestañas + `TerminalView` con el tema y la fuente, y la fila de teclas extra cuando hay teclado. |
| `features/terminal/widgets/terminal_tabs_bar.dart` | Barra de pestañas: un chip por pestaña (título + cerrar, con confirmación) y el botón «+» para abrir una nueva. |
| `features/terminal/widgets/extra_keys_bar.dart` | Fila ESC, TAB, CTRL, ALT, `-`, `/`, ↑, ↓ y ocultar teclado. |
| `data/repositories/terminal_repository.dart` | Interfaz: ver más abajo. |
| `data/agent_terminal_repository.dart` | Parte común de los dos transportes: rutas de `/terminales`, WebSocket y errores. |
| `data/http/http_terminal_repository.dart`, `data/iroh/iroh_terminal_repository.dart` | Solo deciden el `HttpClient`, la dirección y el tiempo de espera. |
| `data/iroh/iroh_socket.dart` | Da a un *stream* de iroh la forma de un `Socket`, para usar sobre él el cliente HTTP y el WebSocket de Dart. |

`TerminalTabsViewModel` se registra una sola vez en `app_providers.dart`, así que la lista de pestañas se conserva al cambiar de sección; cada `TerminalViewModel` vive mientras su pestaña está abierta, no más.

### Interfaz de `TerminalRepository`

```dart
abstract class TerminalRepository {
  Future<String> create({required bool window});  // abre una sesión y devuelve su identificador
  Future<List<String>> list();                    // las que siguen abiertas en el PC
  Future<void> close(String id);                  // cierra la sesión y lo que se ejecute en ella
  Future<TerminalLink> attach(String id, {required int columns, required int rows});
}

abstract class TerminalLink {
  Stream<String> get output;                      // pantalla con historial y después salida en vivo
  void send(String data);
  void resize(int columns, int rows);
  void detach();                                  // suelta el enganche; la sesión sigue
}
```

`output` termina sin error si solo se ha cortado la conexión (la pestaña se vuelve a enganchar), con `TerminalClosedException` si la sesión ya no existe (la pestaña se cierra) y con la excepción de sesión que toque si el agente ya no acepta el token. Las rutas, los mensajes y los códigos de cierre están en [`../agente/terminal-sesiones-tmux.md`](../agente/terminal-sesiones-tmux.md) §3.

### Enganche y reenganche

- **Hace falta el tamaño:** una pestaña se engancha cuando `TerminalView` la dibuja por primera vez y se saben sus filas y columnas. Las pestañas recuperadas que aún no se han mirado no gastan conexión.
- **Al engancharse se empieza con un `Terminal` nuevo**, porque el agente reenvía la pantalla con todo su historial.
- **Si se corta**, la pantalla se conserva y se reintenta al cabo de 1, 2, 4 y 8 s, y después cada 8 s. Un *ping* cada 10 s detecta las conexiones muertas.
- **En segundo plano** se suelta el enganche; al volver se recupera.
- **Lo tecleado** mientras se abre la sesión se guarda y se envía en orden; durante un corte se descarta, para que no se ejecute más tarde a ciegas.
- **Los cambios de tamaño** se envían 100 ms después del último: abrir el teclado produce muchos seguidos.

### Lo que hay que filtrar

- **Títulos de ventana:** dentro de tmux, zsh con algunas configuraciones envía el título como `ESC k título ESC \`. `xterm.dart` 4.0.0 no conoce esa secuencia y escribiría el título junto al prompt (comprobado el 23/12/2026).
- **Respuestas automáticas:** algunos programas (`vim`) preguntan el tipo de terminal o la posición del cursor. tmux ya contesta; la respuesta de `xterm.dart` se escribiría en el shell, así que no se envía.

## Cómo se usa en el código

Crear el terminal y conectarlo al enganche:

```dart
final terminal = Terminal(maxLines: 10000, onOutput: _onTerminalOutput, onResize: _onResize);

link.output.listen((text) => terminal.write(withoutTitles(text)));   // lo que responde el PC
```

Enviar teclas desde la fila extra:

```dart
terminal.keyInput(TerminalKey.escape);   // teclas especiales
terminal.textInput('-');                 // texto
```

Dibujarlo, con el tema y la fuente de la app:

```dart
TerminalView(
  vm.terminal,
  focusNode: _focus,
  theme: _theme,                         // fondo #0D0F12, texto #E6E8EB, ANSI
  deleteDetection: true,                 // borrar con el teclado de Android
  textStyle: TerminalStyle(fontSize: 13, height: 1.5), // fontFamily por defecto: 'monospace'
)
```

CTRL y ALT pegajosos: el `ViewModel` intercepta el siguiente carácter en `onOutput` y lo transforma (CTRL + `c` envía `\x03`; ALT antepone `ESC`) antes de enviarlo.

## Qué se gana usándolo

- **Terminal real, no una lista de líneas:** colores ANSI, cursor, borrado de línea y pantalla, y líneas que se parten, todo interpretado.
- **Programas a pantalla completa** (`vim`, `nano`, `htop`, `less`) gracias al buffer alternativo.
- **Selección** (mantener pulsado), historial con scroll y caracteres anchos o unicode, incluidos. **Copiar y pegar** solo vienen con atajos de teclado físico (Ctrl+Shift+C y Ctrl+V); el paquete no muestra menú de copiar/pegar en el móvil, así que hay que programarlo con `TerminalController` (selección) y `Clipboard` (como hace el ejemplo oficial del paquete).
- **Teclado correcto:** `keyInput` genera las secuencias que espera el shell (flechas, Ctrl, Alt, Esc).
- **Tamaño dinámico:** `TerminalView` (con `autoResize`, activo por defecto) calcula filas y columnas y redimensiona el `Terminal`, que avisa con `Terminal.onResize(columnas, filas, anchoPx, altoPx)`, que se envía al agente.
- **Cambiar el origen de datos no toca la pantalla:** la UI solo ve `Terminal`; el repositorio puede ir por HTTPS o por iroh.

## Límites y pendientes

- El cursor **no parpadea** en esta versión. Decisión del 15/10/2026: se descarta implementarlo; no compensa el esfuerzo de montar un parpadeo por fuera del paquete.
- **Fuente de la terminal: la del sistema, no una empaquetada (decisión del 15/10/2026).** No se pasa `fontFamily`, así que `xterm.dart` usa su valor por defecto, `'monospace'`, que en Android resuelve a la fuente monoespaciada del propio dispositivo (verificado en el código fuente del paquete, `lib/src/ui/terminal_text_style.dart`). Se descarta tanto JetBrains Mono como una Nerd Font.
  - **Conflicto con el espejo de la sesión:** el diseño de la terminal (`../agente/terminal-sesiones-tmux.md`) hace que la app y la ventana del PC muestren la misma sesión de tmux. El *contenido* es idéntico, pero el *aspecto* ya no: la ventana del PC usa la fuente que tenga configurada el usuario ahí (posiblemente una Nerd Font, con los iconos de prompts como Starship), y la app usa la fuente del sistema Android, que normalmente no es una Nerd Font. Los iconos de prompt que se vean bien en el PC pueden salir como cuadros en la app. Es una discrepancia visual aceptada, no un error.
- Es una dependencia de terceros. Estado consultado el 12/10/2026: la 4.0.0 (27/02/2024) es la última versión en pub.dev y el paquete no está marcado como discontinuado; requiere Flutter ≥ 3.19. El repositorio no está archivado y su último push es del 19/06/2025.
