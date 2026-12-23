# Terminal del agente: sesiones persistentes con tmux

Decisión del 14/10/2026. Sustituye al diseño inicial, en el que el PTY de la terminal estaba ligado a la conexión del móvil (se cerraba al desconectar).

> **Estado (23/12/2026):** implementado en el agente; la app sigue con el shell simulado. Lo que se indica como probado lo está con tmux 3.8a y kitty 0.51.1, en un solo PC.

## 1. Principio

**La sesión es del agente, no de la conexión.** La app solo envía un mensaje al agente del tipo «abre una terminal y ejecuta este comando». El agente crea la sesión y la app se engancha a ella para ver la salida en tiempo real y teclear. Si la app se cierra, pasa a segundo plano, se limpia de recientes o se pierde la cobertura, **la sesión y el comando siguen en el PC**.

## 2. Arquitectura

```
App (xterm.dart)  ◄── WebSocket ──►  Agente  ◄── tmux -C (modo control) ──►  Sesión de tmux  ◄── tmux attach ──►  Ventana del PC
                                                                              (shell $SHELL -l)                   (opcional)
```

| Pieza | Qué hace | Qué aporta |
|---|---|---|
| **Sesión de tmux** | Contiene el shell del usuario y lo que ejecute. Es independiente de cualquier ventana o conexión | Que el comando sobreviva a la app, a la red y al cierre de ventanas; es la pieza clave |
| **Ventana del PC** (opcional) | Terminal gráfica del usuario conectada a la misma sesión | Que al volver al PC se vea lo ocurrido, con su fuente, colores y atajos |
| **Enganche del agente** (`tmux_enganche.py`) | Un cliente de tmux en modo control, conectado al WebSocket | Que la app reciba la salida en tiempo real y pueda teclear |
| **Historial** | Al engancharse, el agente captura la pantalla y hasta 10 000 líneas (`capture-pane`) y sigue con la salida en vivo | Que la app recupere lo que se perdió, sin repetir ni saltarse líneas |
| **Orden inicial** | Se abre el shell y se le envía el comando con `send-keys`, no se lanza directamente | Que la sesión **no desaparezca al terminar el comando**: se ve la salida y se puede seguir escribiendo; y que funcione `sudo` pidiendo contraseña |

### Por qué el modo control

Con `tmux attach` en un PTY, que era el diseño inicial, el prototipo repitió 23 líneas de 6000 al reengancharse, y tmux usa la pantalla alternativa, que dejaría la app sin historial con scroll. En modo control, tmux contesta las órdenes por el mismo canal que la salida y en orden, así que se sabe qué va antes y qué después de la captura.

Consecuencia para la app: algunos programas (`vim`) preguntan datos a la terminal y tmux ya les contesta. `xterm.dart` también lo hace, y su respuesta aparecería escrita en el shell: la app debe descartar las suyas.

## 3. API

Todas las rutas requieren el token de sesión, igual que el resto de la API. Los errores siguen el formato del [contrato](contrato-api-fase3.md) §4.

| Ruta | Petición | Respuesta |
|---|---|---|
| `POST /terminales` | `{"comando": "...", "ventana": false}`, los dos opcionales | `201 {"id": "3f9a1c02", "ventana": false}`; `ventana` dice si se ha lanzado la ventana en el PC |
| `GET /terminales` | — | `200 {"terminales": [{"id": "...", "creada": "2026-12-23T20:00:39+01:00"}]}`, de la más antigua a la más nueva |
| `DELETE /terminales/{id}` | — | `204`; cierra la sesión, lo que se ejecute en ella y su ventana |
| `WS /ws/terminal/{id}` | Token en la cabecera `Authorization` del *handshake* | Engancha: envía la pantalla con su historial y sigue en vivo |

| Error | Código HTTP | Cuándo |
|---|---|---|
| `terminal_desconocida` | 404 | La sesión no existe o ya se cerró |
| `demasiadas_terminales` | 409 | Ya hay 6 abiertas, el mismo límite que las pestañas de la app |
| `terminal_fallida` | 500 | tmux no ha podido abrirla |
| `tmux_no_disponible` | 503 | Falta `tmux` (o `systemd-run`) en el PC |

### Mensajes del WebSocket

| Sentido | Tipo | Contenido |
|---|---|---|
| App → agente | Texto | Tamaño: `{"columnas": 50, "filas": 25}`. Obligatorio como primer mensaje; después, en cada cambio |
| App → agente | Binario | Lo que se teclea |
| Agente → app | Binario | La salida. Un carácter UTF-8 puede llegar partido entre dos mensajes |

| Código de cierre | Motivo | Qué debe hacer la app |
|---|---|---|
| 4000 | `terminal_cerrada`: `exit`, `DELETE` o ventana del PC cerrada | Cerrar la pestaña |
| 4001 | El código de sesión del contrato (`no_autenticado`, `sesion_caducada`, `desemparejado`) | Lo mismo que con un 401 |
| 1008 | `mensaje_invalido` | Es un error de la app |
| 1012 y cualquier otro corte | El agente se reinicia o se perdió la red | Reengancharse: la sesión sigue |

El agente revisa cada 5 s que la sesión del usuario siga siendo válida: «Cerrar todas las sesiones» corta también las terminales ya enganchadas, sin cerrarlas. Uvicorn envía un *ping* cada 20 s y corta si no hay respuesta en otros 20 s; ese *ping* evita además que el túnel iroh corte una terminal quieta (`idle_timeout`, 60 s).

## 4. Ciclo de vida

| Evento | Qué ocurre |
|---|---|
| La app se abre sin sesiones activas | Muestra una **terminal vacía**; no se crea nada en el PC |
| El usuario toca la terminal o pulsa la primera tecla, sin sesión activa | La app pide crear una sesión (sin orden) y guarda las teclas hasta estar enganchada (siguiente fila) |
| La app pide crear una sesión | El agente crea la sesión de tmux, envía el comando (si lo hay) y abre la ventana en el PC (si la app la pide y hay sesión gráfica) |
| La app se cierra, va a segundo plano, se limpia de recientes o pierde red | **Nada**: la sesión sigue |
| La app vuelve a abrirse | Se reengancha a la sesión y recibe el historial |
| El usuario escribe `exit` (o Ctrl+D) | El shell termina; la sesión se cierra; se cierran la ventana del PC y la de la app |
| El usuario cierra la ventana **en la app** | La app envía `DELETE`; el agente cierra la sesión y la ventana del PC |
| El usuario cierra la ventana **en el PC** | **La sesión termina** (decisión del 14/10/2026). Si lo que termina es el escritorio, la sesión sigue |
| Pasa el tiempo sin clientes | **Nada**: no hay caducidad por inactividad |
| Se reinicia el agente | **Nada**: tmux arranca con `systemd-run --user --scope`, fuera del grupo de `sysmote.service`. Probado con unidades temporales (reinicio y `kill -9`) y con `kill -9` al agente real |
| Se cierra la sesión del usuario en el PC | **Sin probar.** Sin *linger*, systemd debería terminar también las sesiones de tmux |

No hay un comando `close`: `exit` y cerrar la ventana en la app bastan.

### Estado inicial: sin sesiones

**Decisión del 14/10/2026** (revisada el mismo día: primero se pensó crear la sesión con la primera orden y se cambió a la primera tecla).

Si no hay ninguna sesión activa, la app dibuja una **terminal vacía** con un **mensaje genérico** (por ejemplo, «Toca para abrir una terminal»). El primer toque sobre esa zona **cuenta como el disparador**: es lo que normalmente abre el teclado, y aquí además hace desaparecer el mensaje y pide crear la sesión; cualquier tecla que se pulse justo después se trata igual. En cuanto la sesión está lista, el mensaje genérico se sustituye por el **prompt real** del shell. Cuando se cierra la última pestaña, la app vuelve a la terminal vacía con el mensaje genérico.

Qué aporta:
- **Shell real desde el primer momento** tras ese primer toque o tecla: prompt, autocompletado con Tab e historial con ↑/↓, igual que en cualquier terminal.
- **No hay una sesión «principal» permanente:** el PC no acumula terminales que nadie ha pedido.

Qué implica:
- **Hay un retraso** entre el primer toque y que la sesión esté lista (crear la sesión, abrir la ventana del PC y engancharse); estimado en 200 ms–1 s en LAN y hasta 1,5–2 s en WAN por relé (sin verificar; a medir en la fase 5). Mientras tanto se mantiene el mensaje genérico o un indicador de carga, y las teclas que lleguen en ese intervalo se guardan y se envían en orden al estar enganchada, para no perder ninguna.
- **Aviso obligatorio:** como un simple toque o tecla ya abre una ventana en el PC, aunque el usuario no llegue a ejecutar nada, el mensaje genérico debe decirlo explícitamente (por ejemplo, «Toca para abrir una terminal en tu PC»), para que no sea una sorpresa. Para quitar esa terminal, se cierra la pestaña o se escribe `exit`.
- Qué cuenta exactamente como el toque o tecla que dispara la creación queda por afinar (ver sección 9): por ejemplo, si un toque accidental al hacer scroll debería contar.

## 5. Qué pasa en cada caso

| Caso | Resultado |
|---|---|
| Comando largo y cierras la app | Sigue; al volver ves la salida |
| `sudo pacman -Syu` / `sudo apt upgrade` y pierdes cobertura | Termina; no queda a medias por culpa del móvil |
| Lanzas un servidor en primer plano (`npm run dev`) y cierras la app | Sigue en marcha mientras no cierres la sesión |
| Vuelves al PC | Ves la ventana con todo lo ocurrido |
| Se pierde la red a medias y el móvil no cierra el socket | El agente lo detecta con *keepalive*; la sesión sigue |

## 6. Requisitos en el PC

| Requisito | Para qué | Si falta |
|---|---|---|
| `tmux` 3.2 o posterior | Sesiones persistentes. La 3.2, según su registro de cambios, añade `ignore-size`, que usa la ventana del PC | No hay terminal: el agente responde `tmux_no_disponible` y la app debe avisar |
| Sesión gráfica iniciada y variables `WAYLAND_DISPLAY`/`DISPLAY` | Abrir la ventana del PC | La sesión funciona igual, solo en la app |
| Un emulador de terminal | La ventana del PC | Igual que arriba |

`pipx` no instala `tmux`: se instala con el gestor de paquetes de la distribución. La TUI debería comprobarlo al arrancar y avisar.

## 7. Qué terminal se abre

Orden de búsqueda: variable `$TERMINAL`, si es una de la tabla → la primera instalada, en el orden de la tabla. Ni el valor `terminal` de `config.toml` ni `xdg-terminal-exec`, previstos en el diseño inicial, están implementados.

| Emulador | Cómo ejecuta un comando | Comprobado |
|---|---|---|
| kitty | `kitty -o confirm_os_window_close=0 <orden>` | Probado (0.51.1) |
| Konsole | `konsole --nofork -e <orden>` | Solo en su [manual](https://invent.kde.org/utilities/konsole/-/blob/master/doc/manual/index.docbook) (KDE Gear 24.05) |
| Alacritty | `alacritty -e <orden>` | Solo en su [manual](https://alacritty.org/cmd-alacritty.html) |
| foot | `foot <orden>` | Solo en su [manual](https://man.archlinux.org/man/foot.1.en) (1.29.0) |
| GNOME Terminal | `gnome-terminal --wait -- <orden>` | Solo en su [manual](https://man.archlinux.org/man/gnome-terminal.1.en) (3.60.0) |

Manuales consultados el 23/12/2026.

La ventana es una unidad temporal de systemd (`systemd-run --user`): así recibe las variables de la sesión gráfica actual aunque el agente arrancara antes que ella. Al terminar, systemd ejecuta `sysmote.cierre_ventana`, que cierra la sesión solo si la ventana terminó bien y el escritorio sigue respondiendo. El emulador tiene que seguir en marcha mientras su ventana esté abierta: uno que se desvincule al arrancar cerraría la sesión enseguida.

## 8. Límites conocidos

- **Un solo tamaño:** la terminal tiene una única cuadrícula de filas y columnas. Manda el móvil: la ventana del PC no influye mientras esté enganchado y, cuando sale, recupera su tamaño. Si la ventana es más grande, tmux marca el borde y el resto queda vacío.
- **Historial limitado** a 10 000 líneas por sesión.
- **Dependencia del sistema:** tmux. Ver la evolución a largo plazo (sección 11).
- **Una ventana del PC por sesión, como mucho.** Con varias pestañas en la app (sección 10, ya implementadas en la app), cada una puede tener la suya.

## 9. Pendientes

### Prototipos (hechos el 23/12/2026)

1. **Cierre al cerrar la ventana del PC:** resuelto con la unidad de systemd de la ventana (sección 7). Un gancho de tmux también sirve, pero no distingue la caída del escritorio.
2. **Historial sin duplicados:** resuelto con el modo control (sección 2).
3. **Ventana:** probada con kitty. **Falta Konsole**, que no está instalado en el PC de pruebas.
4. **Versión mínima de tmux:** 3.2, según el registro de cambios; solo se ha ejecutado la 3.8a.
5. **Supervivencia al reinicio del agente:** resuelta con `systemd-run --user --scope`.

### Decisiones abiertas

- **Qué cuenta como disparador:** el toque sobre la terminal vacía y cualquier tecla que genere entrada (letras, Intro, Tab, flechas, Esc) deberían contar; los modificadores solos (CTRL, ALT) y el botón de ocultar teclado, no. Confirmar que un toque de scroll accidental no dispara la creación.
- **Texto exacto del mensaje genérico** y del aviso de que se abrirá una ventana en el PC.
- **Indicador de carga** mientras se crea la sesión (spinner, mensaje «Abriendo terminal…») y cuánto tiempo se guardan las teclas si la creación tarda más de lo normal o falla.

## 10. Varias terminales: pestañas en la app

**Estado (19/10/2026): implementado en la app.** Diseño final en
`doc/ui/interfaz-app.md` §5. Lo que sigue en esta sección es el diseño
previo a esa implementación; se conserva como referencia del lado del
agente (la API ya lo soportaba sin cambios, ver "Lo que no cambia en el
diseño" más abajo).

**La idea:** en la app se pueden abrir varias terminales a la vez, **como las pestañas de un navegador**. Cada pestaña es una terminal independiente, con sus propios comandos en ejecución.

| Término | Significado |
|---|---|
| **Pestaña** | Una terminal en la app |
| Sesión | La sesión de tmux que hay detrás (una por pestaña) |
| Ventana del PC | La ventana de la terminal gráfica (kitty, Konsole…) conectada a esa sesión (una por pestaña) |

### Comportamiento (como en un navegador)

- **Barra de pestañas** en la parte superior de la pantalla Terminal, con desplazamiento horizontal si hay muchas, y un botón **«+»** que abre una pestaña nueva: nueva sesión y nueva ventana en el PC.
- **Cambiar de pestaña no corta nada.** A diferencia de un navegador, todas las pestañas siguen ejecutando sus comandos en el PC, estén o no en pantalla.
- **Cerrar una pestaña** (×) cierra su sesión y su ventana en el PC. Así no se acumulan terminales abiertas cuando el usuario vuelve al PC.
- **Cerrar la ventana en el PC o terminar con `exit`** hace que la pestaña desaparezca de la app.
- **Al volver a abrir la app**, se restauran como pestañas las sesiones que la app tenía abiertas al cerrarse, consultando `GET /terminales`: solo las suyas, no cualquier otra sesión de tmux que exista en el PC. Si alguna ya no existe (se cerró desde el PC, o el agente se reinició sin sobrevivir), esa pestaña simplemente no se restaura.
- **Cada pestaña es independiente:** su directorio, sus variables y sus procesos no se comparten con las demás.

### Lo que no cambia en el diseño
- La API ya soporta varias sesiones (`POST`, `GET` y `DELETE /terminales`, con identificador por sesión).
- Cada pestaña usa su propia instancia de `Terminal` de `xterm.dart` en la app.

### Pendiente de definir

**Resuelto (19/10/2026):** todas las dudas de esta tabla quedaron cerradas al
implementar las pestañas en la app. Los valores concretos (título de pestaña,
límite, indicador de actividad, etc.) están en `doc/ui/interfaz-app.md`
§5, no se repiten aquí.

### Impacto en la app y en la interfaz
- `TerminalRepository` gana: listar sesiones, crear y cerrar. `TerminalViewModel` mantiene una lista de pestañas, cada una con su propio `Terminal`.
- Interfaz de la barra de pestañas especificada e implementada: ver `doc/ui/interfaz-app.md` §5.

## 11. Evolución a muy largo plazo: cliente propio, sin tmux

Para **eliminar la dependencia de tmux**, el agente podría sustituirlo por un gestor de sesiones propio:

- PTY propio del agente para cada sesión y buffer circular de salida (en lugar de `capture-pane`);
- un cliente del propio agente (`sysmote attach <id>`) que ejecuta la ventana del PC;
- reenganche por identificador de sesión.

**Qué se ganaría:** ninguna dependencia nueva en el PC y control total del comportamiento.
**Qué cuesta:** más código y mantenimiento, y reimplementar lo que tmux ya hace. Además, las sesiones no sobrevivirían a un reinicio del agente salvo que se diseñe expresamente.

Se descarta para el TFG por plazo y se deja como posibilidad futura. También figura en `../documentos-generales-del-proyecto/06-ideas-de-futuro.md`.
