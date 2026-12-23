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
    screens/        pantalla principal y diálogos modales
    widgets/        una sección o subpestaña por archivo (Dispositivo, Seguridad, Historial…)
    sections.py     cambio de sección con una barra de botones
  cli.py          el comando `sysmote` (Typer): sin argumentos abre la TUI; `sysmote serve` ejecuta el agente sin ella
  main.py         la app de FastAPI: reúne las rutas (importarla no arranca nada)
  database.py     conexión a SQLite (permisos 0700/0600, claves foráneas activas)
  schema.sql      esquema de SQLite, se aplica al abrir la base de datos; va dentro del paquete para que se instale con pip
  migraciones.py  cambios de esquema para las bases de datos que ya existen (la versión se guarda en `PRAGMA user_version`)
  rutas.py        dónde guarda el agente sus archivos (base de datos, certificado, clave iroh, config.toml, unidad de systemd)
  server.py       servidores del agente: HTTPS (USB/LAN), HTTP interno y túnel iroh (que reinicia si falla), en un hilo
  cierre_ventana.py  lo ejecuta systemd al terminar la ventana del PC de una terminal
  fin_accion.py   lo ejecuta tmux al terminar el comando de una acción rápida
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
| 1 | `GET /metrics` | métricas (llama a `psutil`) | — (datos en vivo, no se guardan) | `Metrics`, `Partition` | TUI completa: banner, cuatro secciones fijas (Emparejamiento, Historial, Base de datos, Notas), la mayoría vacías o deshabilitadas hasta sus fases |
| 3 | `/estado`, `/registro`, `/login`, `/login/solicitud/{id}`, `/logout`, `/desemparejar`, `/sesion`, `/capacidades`; protege `/metrics` | autenticación (`auth_service`), contraseñas con Argon2 (`password_service`), tokens (`token_service`), límite de intentos (`limite_service`), configuración (`config_service`), certificado TLS (`tls_service`), emparejamiento y QR (`pairing_service`) | `usuario`, `sesion`, `intento_login`, `solicitud_login`, `codigo_registro` | `Usuario`, `Sesion`, `IntentoLogin`, `SolicitudLogin`, `CodigoRegistro`, `RegistroRequest`, `LoginRequest` | activa las subpestañas Seguridad (configuración inicial, cambiar contraseña, cerrar sesiones, reiniciar intentos, solicitud de login) y Dispositivo (QR de emparejamiento, sesión activa, desemparejar) |
| 4 | — | servicio systemd de usuario, *linger* y dependencias del sistema (`servicio_service`) | — | — | activa la subpestaña Servicio de Emparejamiento (instalar/quitar servicio, estado, *linger*) |
| 5 | `/terminales` y `WS /ws/terminal/{id}`; grupos, acciones, `PUT /orden`, ejecutar y `/ejecuciones` | terminal (`terminal_service`) y su ventana en el PC (`ventana_service`); cuadrícula (`cuadricula_service`), ejecución e historial (`ejecucion_service`) exportaciones (`exportacion_service`) y vista de las tablas (`tablas_service`) | sesiones de tmux (`tmux_repository`) y enganche en vivo (`tmux_enganche`); `grupo`, `accion_rapida`, `ejecucion`; lectura del esquema y las tablas (`esquema_repository`) | `terminal.py` y `accion.py` | activa Historial (acciones rápidas) y Base de datos, con las tablas y su exportación (la terminal es de la app; la TUI no tiene botón propio para ella) |
| 6 | notificaciones/reglas de alerta | notificaciones | reglas de notificación | `NotificationRule` | — |
| 7 | listar, buscar, finalizar y congelar procesos | procesos (`psutil`, señales) | — | — | — |
| 8 | espacio de notas | notas | `nota` | `Nota` | activa Notas (el QR de Dispositivo ya está desde la fase 3; en la fase 8 llega el escáner en la app) |

Cada fase solo añade un archivo en la capa que le toca; las carpetas vacías de la fase 1 (`repositories/` sobre todo) se van llenando a partir de la fase 3, cuando aparece la primera tabla. La estructura y el comportamiento completos de la TUI están en [`tui.md`](tui.md).

**Fase 5 (terminal).** Solo `tmux_repository.py` y `tmux_enganche.py` hablan con tmux; `ventana_service.py` lanza la ventana del PC. `cierre_ventana.py` queda fuera de las capas: lo ejecuta systemd, en otro proceso, cuando esa ventana termina. Detalle en [`../terminal/02-implementacion.md`](../terminal/02-implementacion.md).

**Fase 5 (acciones rápidas).** Se ejecutan en una sesión de terminal. `fin_accion.py` también queda fuera de las capas: tmux lo lanza en otro proceso cuando acaba el comando, y así el resultado se guarda aunque el agente se haya parado. Detalle en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md).

**Fase 4 (servicio).** `cli.py` queda fuera de las capas: es el punto de entrada. `sysmote serve` arranca los mismos `Servidores` que la TUI y espera a `SIGTERM` o Ctrl+C; si el HTTPS o el HTTP interno no pueden abrir su puerto, termina con error y systemd lo vuelve a intentar a los 5 segundos. Toda la lógica del servicio está en `services/servicio_service.py`, el único sitio que llama a `systemctl --user` y `loginctl`.

**Fase 3 (seguridad).** `server.py`, `database.py` y `rutas.py` también quedan fuera de las capas: arrancan y paran los servidores, abren la conexión a SQLite y dicen dónde está cada archivo. El comando `sysmote` abre la TUI y arranca por debajo los servidores (HTTPS en el 8443, HTTP interno en `127.0.0.1:8444` y el túnel iroh que reenvía a ese puerto); al salir de la TUI se paran. Los servicios no importan nada de `tui/` ni de `api/`: la TUI y la API los llaman, y se comunican entre sí solo a través de SQLite. `server.py` arranca `iroh_tunnel.py` con la clave de `rutas.IROH_KEY_PATH`.

**Fase 2 (iroh).** `iroh_tunnel.py` vive directamente en `agent/sysmote/`, fuera de las capas, porque no es parte de la API ni toca datos: acepta conexiones iroh y copia los bytes de cada flujo al puerto local donde escucha FastAPI, sin mirarlos. Lo arranca `sysmote.server.Servidores` junto a los servidores HTTPS e interno, desde la TUI o desde `sysmote serve`, y lo reinicia si falla. Detalle en `doc/iroh/`.
