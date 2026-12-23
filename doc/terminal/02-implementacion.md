# Implementación

## 1. Agente

| Archivo (`agent/sysmote/`) | Qué hace |
|---|---|
| `api/terminal.py` | Las rutas y el WebSocket. Mientras hay una terminal enganchada mantiene tres tareas: enviar la salida, recibir teclas y tamaños, y vigilar que la sesión de usuario siga siendo válida |
| `services/terminal_service.py` | Crear, listar y cerrar, con el límite de seis |
| `services/ventana_service.py` | Elegir la terminal gráfica y abrir la ventana del PC |
| `repositories/tmux_repository.py` | Las órdenes de tmux: crear la sesión con sus opciones, listar y cerrar |
| `repositories/tmux_enganche.py` | El enganche en vivo, con el modo control de tmux |
| `cierre_ventana.py` | Lo ejecuta systemd, en otro proceso, cuando se cierra una ventana del PC |
| `models/terminal.py` | Los datos de las peticiones y el tamaño |

Solo los dos archivos `tmux_*` hablan con tmux.

### Crear una sesión

Se lanza `$SHELL -l` en la carpeta personal. tmux arranca con `systemd-run --user --scope`, fuera del grupo de procesos de `sysmote.service`. Si la petición trae un comando inicial, se escribe en el shell con `send-keys` en vez de lanzarlo directamente: así la sesión no desaparece al terminar el comando. La app no lo usa. Las acciones rápidas tienen su propia forma de ejecutarse ([`05-acciones-rapidas.md`](05-acciones-rapidas.md) §1).

| Opción de tmux | Para qué |
|---|---|
| `history-limit 10000` | Historial de cada sesión |
| `status off` y `prefix None` | Que la ventana del PC se comporte como una terminal normal |
| `mouse on` | Que la rueda recorra el historial en esa ventana |
| `fill-character " "` | Que lo que sobra de una ventana grande quede vacío y no lleno de puntos |

### Engancharse: el modo control

`tmux -C` entrega la salida del programa tal cual y contesta las órdenes por el mismo canal y en orden. Al engancharse, el agente fija el tamaño, pide en una sola orden el estado, el historial y la pantalla, y sigue con la salida en vivo. Como todo llega en orden, se sabe qué salida es anterior a la captura y cuál posterior: no se repite ni se pierde ninguna línea.

La captura de texto no incluye el estado del programa, así que se repone aparte: posición y visibilidad del cursor, pantalla alternativa, modo de las flechas, ratón y pegado entre corchetes. Las teclas se envían byte a byte (`send-keys -H`), sin interpretarlas.

### La ventana del PC

Se elige la terminal de `$TERMINAL` si está en la tabla; si no, la primera instalada, en este orden.

| Emulador | Cómo ejecuta la orden | Comprobado |
|---|---|---|
| kitty | `kitty -o confirm_os_window_close=0 <orden>` | Probado (0.51.1) |
| Konsole | `konsole --nofork -e <orden>` | Solo en su [manual](https://invent.kde.org/utilities/konsole/-/blob/master/doc/manual/index.docbook) (KDE Gear 24.05) |
| Alacritty | `alacritty -e <orden>` | Solo en su [manual](https://alacritty.org/cmd-alacritty.html) |
| foot | `foot <orden>` | Solo en su [manual](https://man.archlinux.org/man/foot.1.en) (1.29.0) |
| GNOME Terminal | `gnome-terminal --wait -- <orden>` | Solo en su [manual](https://man.archlinux.org/man/gnome-terminal.1.en) (3.60.0) |

Manuales consultados el 23/12/2026.

Cada ventana es una unidad temporal de systemd (`systemd-run --user`), que recibe las variables del escritorio actual aunque el agente arrancara antes que él. Se engancha con `ignore-size`, para no influir en el tamaño. Al terminar, systemd ejecuta `cierre_ventana.py`, que cierra la sesión solo si la ventana terminó bien y el escritorio sigue respondiendo. El emulador tiene que seguir en marcha mientras su ventana esté abierta: uno que se desvincule al arrancar cerraría la sesión enseguida.

## 2. API

Todas las rutas exigen el token de sesión. Los errores siguen el formato del [contrato](../agente/contrato-api-fase3.md) §4.

| Ruta | Petición | Respuesta |
|---|---|---|
| `POST /terminales` | `{"comando": "...", "ventana": false}`, los dos opcionales | `201 {"id": "3f9a1c02", "ventana": false}`; `ventana` dice si se ha lanzado la ventana en el PC |
| `GET /terminales` | — | `200 {"terminales": [{"id": "...", "creada": "2026-12-23T20:00:39+01:00"}]}`, de la más antigua a la más nueva |
| `DELETE /terminales/{id}` | — | `204`; cierra la sesión, lo que se ejecute en ella y su ventana |
| `WS /ws/terminal/{id}` | Token en la cabecera `Authorization` del *handshake* | Engancha: envía la pantalla con su historial y sigue en vivo |

| Error | Código HTTP | Cuándo |
|---|---|---|
| `terminal_desconocida` | 404 | La sesión no existe o ya se cerró |
| `demasiadas_terminales` | 409 | Ya hay seis abiertas |
| `terminal_fallida` | 500 | tmux no ha podido abrirla |
| `tmux_no_disponible` | 503 | Falta `tmux` (o `systemd-run`) en el PC |

### Mensajes del WebSocket

| Sentido | Tipo | Contenido |
|---|---|---|
| App → agente | Texto | Tamaño: `{"columnas": 50, "filas": 25}` (de 2 a 500 y de 2 a 300). Obligatorio como primer mensaje; después, en cada cambio |
| App → agente | Binario | Lo que se teclea |
| Agente → app | Binario | La salida. Un carácter UTF-8 puede llegar partido entre dos mensajes |

| Código de cierre | Motivo | Qué hace la app |
|---|---|---|
| 4000 | `terminal_cerrada`: `exit`, `DELETE` o ventana del PC cerrada | Cierra la pestaña |
| 4001 | El código de sesión del contrato (`no_autenticado`, `sesion_caducada`, `desemparejado`) | Lo mismo que con un 401 |
| 1008 | `mensaje_invalido` | Reintenta; sería un error de la app |
| 1012 y cualquier otro corte | `reenganchar`: tmux ha soltado el enganche, o el agente se reinicia o se pierde la red | Se vuelve a enganchar |

El agente revisa cada 5 s la sesión de usuario. Uvicorn envía un *ping* cada 20 s y la app otro cada 10 s: detectan las conexiones muertas y evitan que el túnel iroh corte una terminal quieta (60 s de inactividad).

## 3. App

| Archivo (`App-movil/lib/`) | Qué hace |
|---|---|
| `data/repositories/terminal_repository.dart` | La interfaz: `create`, `list`, `close` y `attach`, que devuelve un `TerminalLink` |
| `data/agent_terminal_repository.dart` | La implementación: rutas y WebSocket |
| `data/agent_api.dart` | Peticiones al agente y sus errores, común a la terminal y las macros. `main.dart` elige una de las dos siguientes según el modo de Ajustes |
| `data/http/http_agent_api.dart` | Red local: HTTPS con la huella fijada; espera hasta 3 s |
| `data/iroh/iroh_agent_api.dart` | iroh: el mismo protocolo sobre un *stream*; espera hasta 8 s |
| `data/iroh/iroh_socket.dart` | Da a un *stream* de iroh la forma de un `Socket` |
| `features/terminal/terminal_tabs_viewmodel.dart` | Las pestañas: recuperar, abrir, cerrar, avisos y segundo plano |
| `features/terminal/terminal_viewmodel.dart` | Una pestaña: su enganche, los reintentos, el tamaño y las teclas |
| `features/terminal/terminal_text_filter.dart` | Quita los títulos de ventana y descarta las respuestas automáticas |

El cliente HTTP y el WebSocket son los de Dart (`dart:io`), sin paquetes nuevos. Estados de una pestaña: `opening`, `ready`, `reconnecting` y `closed`. Los reintentos esperan 1, 2, 4 y 8 s, y después cada 8 s. El detalle del enganche y de los filtros está en [`../ui/xterm-dart.md`](../ui/xterm-dart.md), y lo que ve el usuario, en [`../ui/interfaz-app.md`](../ui/interfaz-app.md) §5.

## 4. El paso por iroh

`HttpClient` de Dart permite decidir de dónde sale su conexión (`connectionFactory`). `IrohConnection.openSocket()` abre un *stream* en la conexión iroh compartida y lo entrega como un `Socket`, así que las peticiones y el WebSocket funcionan igual que en la red local, sin reimplementar el protocolo.

Cada terminal enganchada ocupa un *stream*. Por eso el túnel del agente admite 16 por conexión, y no 8.
