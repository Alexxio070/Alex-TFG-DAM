# Estructura del agente Python

Organización de `agent/sysmote/` y qué entra en cada carpeta, fase a fase.

```
agent/sysmote/
  api/            rutas de FastAPI, formato de errores y dependencia de sesión
  services/       lógica de negocio
  repositories/   acceso a datos (psutil, SQLite)
  models/         modelos Pydantic
  tui/            interfaz de terminal `sysmote` (Textual)
    app.py          la aplicación; arranca también los servidores si no hay ya un agente en marcha
    screens/        el panel, las ventanas (emparejar, servicio, base de datos) y los diálogos
    widgets/        las tarjetas del panel, la tabla de acciones y los formatos de texto
    estilo.py       tema y hoja de estilos
  cli.py          el comando `sysmote` (Typer): sin argumentos abre la TUI; `sysmote serve` ejecuta el agente sin ella y `sysmote notify` envía un aviso
  main.py         la app de FastAPI: reúne las rutas (importarla no arranca nada)
  database.py     conexión a SQLite (permisos 0700/0600, claves foráneas activas)
  schema.sql      esquema de SQLite, se aplica al abrir la base de datos; va dentro del paquete para que se instale con pip
  migraciones.py  cambios de esquema para las bases de datos que ya existen (la versión se guarda en `PRAGMA user_version`)
  rutas.py        dónde guarda el agente sus archivos (base de datos, certificado, clave iroh, config.toml, unidad de systemd)
  server.py       servidores del agente: HTTPS (USB/LAN), HTTP interno y túnel iroh (que reinicia si falla), en un hilo; también el socket de `sysmote notify`, el anuncio por mDNS y la vigilancia de las reglas
  cierre_ventana.py  lo ejecuta systemd al terminar la ventana del PC de una terminal
  fin_accion.py   lo ejecuta tmux al terminar el comando de una acción rápida
  socket_avisos.py  socket Unix por el que `sysmote notify` entrega sus avisos al agente
  anuncio_lan.py  anuncio del agente en la red local por mDNS
  iroh_tunnel.py  túnel iroh (fase 2): fuera de las capas, reenvía las conexiones iroh al puerto local del agente
agent/tests/      tests (ver tests.md)
```

Una petición recorre las capas en este orden: `api/` (traduce HTTP) → `services/` (decide) →
`repositories/` (lee y escribe SQLite) → `models/` (los datos que viajan entre capas). La TUI
llama directamente a `services/`, igual que la API.

**Nombres.** El código sigue el criterio con el que se escribió cada fase: la parte de métricas y la infraestructura (fase 1 y túnel iroh) usan nombres en inglés (`read_cpu_percent`, `get_metrics`), y el dominio de seguridad (fase 3) los usa en español (`registrar`, `obtener_por_hash`, `limite_service`). Los comentarios, los docstrings y los textos que ve el usuario van siempre en español. Las fases siguientes mantienen el idioma de su dominio.

## Qué entra en cada carpeta, por fase

| Fase | `api/` | `services/` | `repositories/` | `models/` | `tui/` |
|---|---|---|---|---|---|
| 1 | `GET /metrics` | métricas (`metrics_service`) | lectura del sistema con `psutil` (`metrics_repository`); los datos no se guardan | `Metrics`, `Partition` | TUI completa: banner, cuatro secciones fijas (Emparejamiento, Historial, Base de datos, Notas), la mayoría vacías o deshabilitadas hasta sus fases |
| 3 | `/estado`, `/registro`, `/login`, `/login/solicitud/{id}` (consultar y cancelar), `/logout`, `/desemparejar`, `/sesion`, `/capacidades`; protege `/metrics` | autenticación (`auth_service`), contraseñas con Argon2 (`password_service`), tokens (`token_service`), límite de intentos (`limite_service`), configuración (`config_service`), certificado TLS (`tls_service`), emparejamiento y QR (`pairing_service`) | `usuario`, `sesion`, `intento_login`, `solicitud_login`, `codigo_registro` | `Usuario`, `Sesion`, `IntentoLogin`, `SolicitudLogin`, `CodigoRegistro`, `RegistroRequest`, `LoginRequest` | emparejamiento (QR y código de registro), móvil conectado, contraseña, cierre de sesión, intentos fallidos y solicitud de login |
| 4 | — | servicio systemd de usuario, *linger* y dependencias del sistema (`servicio_service`) | — | — | ventana Servicio (instalar/quitar servicio, estado, *linger*) |
| 5 | `/terminales` y `WS /ws/terminal/{id}`; grupos, acciones, `PUT /orden`, ejecutar y `/ejecuciones` | terminal (`terminal_service`) y su ventana en el PC (`ventana_service`); cuadrícula (`cuadricula_service`), ejecución e historial (`ejecucion_service`), exportaciones (`exportacion_service`) y vista de las tablas (`tablas_service`) | sesiones de tmux (`tmux_repository`) y enganche en vivo (`tmux_enganche`); `grupo`, `accion_rapida`, `ejecucion`; lectura del esquema y las tablas (`esquema_repository`) | `terminal.py` y `accion.py` | últimas acciones, terminales abiertas y ventana Base de datos, con las tablas y su exportación |
| 6 | `/notificaciones` (historial con filtros), `/reglas` y `WS /ws/events` (`eventos.py`); `websockets.py`, lo que comparte con la terminal | historial y avisos (`notificacion_service`), reglas de alerta (`regla_service`) y su comprobación (`vigilancia_service`) | `notificacion`, `regla_alerta` | `notificacion.py`, `regla.py` | — |
| 7 | `/notas` | notas (`nota_service`) | `nota`; `busqueda.py`, el patrón de búsqueda que comparte con `notificacion` | `nota.py` | ventana «Notas», con la tecla `n` (el QR ya está desde la fase 3; el escáner es de la app) |
| 8 | listar, buscar, finalizar y congelar procesos | procesos (`psutil`, señales) | — | — | — |

Cada fase solo añade un archivo en la capa que le toca; las carpetas vacías de la fase 1 (`repositories/` sobre todo) se van llenando a partir de la fase 3, cuando aparece la primera tabla. La estructura y el comportamiento completos de la TUI están en [`tui.md`](tui.md).

**Fase 7 (mDNS).** `anuncio_lan.py` también queda fuera de las capas. Lo arranca `Servidores` y publica `_sysmote._tcp` con el nombre «Sysmote», la IP, el puerto y la versión de la API (`v`), solo por la interfaz de la red local. Cada 10 segundos mira si ha cambiado la IP. Si falla, lo registra y lo reintenta. Se desactiva con `anuncio = false` en la sección `[red]` de `config.toml`.

**Fase 6 (notificaciones).** `socket_avisos.py` queda fuera de las capas, como `iroh_tunnel.py`: tiene el lado del agente, que `Servidores` arranca con el resto, y el del comando `sysmote notify`. Si no puede abrir el socket lo registra y el agente sigue. `vigilancia_service` comprueba las reglas en su propio hilo, que también arranca `Servidores`. Detalle en [`notificaciones.md`](notificaciones.md).

**Fase 5 (terminal).** Solo `tmux_repository.py` y `tmux_enganche.py` hablan con tmux; `ventana_service.py` lanza la ventana del PC. `cierre_ventana.py` queda fuera de las capas: lo ejecuta systemd, en otro proceso, cuando esa ventana termina. Detalle en [`../terminal/02-implementacion.md`](../terminal/02-implementacion.md).

**Fase 5 (acciones rápidas).** Se ejecutan en una sesión de terminal. `fin_accion.py` también queda fuera de las capas: tmux lo lanza en otro proceso cuando acaba el comando, y así el resultado se guarda aunque el agente se haya parado. Detalle en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md).

**Fase 4 (servicio).** `cli.py` queda fuera de las capas: es el punto de entrada. `sysmote serve` arranca los mismos `Servidores` que la TUI y espera a `SIGTERM` o Ctrl+C; si el HTTPS o el HTTP interno no pueden abrir su puerto, termina con error y systemd lo vuelve a intentar a los 5 segundos. Toda la lógica del servicio está en `services/servicio_service.py`, el único sitio que llama a `systemctl --user` y `loginctl`.

**Fase 3 (seguridad).** `server.py`, `database.py` y `rutas.py` también quedan fuera de las capas: arrancan y paran los servidores, abren la conexión a SQLite y dicen dónde está cada archivo. El comando `sysmote` abre la TUI y arranca por debajo los servidores (HTTPS en el 8443, HTTP interno en `127.0.0.1:8444` y el túnel iroh que reenvía a ese puerto); al salir de la TUI se paran. Los servicios no importan nada de `tui/` ni de `api/`: la TUI y la API los llaman, y se comunican entre sí solo a través de SQLite. `server.py` arranca `iroh_tunnel.py` con la clave de `rutas.IROH_KEY_PATH`.

**Fase 2 (iroh).** `iroh_tunnel.py` vive directamente en `agent/sysmote/`, fuera de las capas, porque no es parte de la API ni toca datos: acepta conexiones iroh y copia los bytes de cada flujo al puerto local donde escucha FastAPI, sin mirarlos. Lo arranca `sysmote.server.Servidores` junto a los servidores HTTPS e interno, desde la TUI o desde `sysmote serve`, y lo reinicia si falla. Detalle en `doc/iroh/`.
