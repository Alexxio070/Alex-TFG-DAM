# Documentación del agente (Python)

El **agente** es el programa que corre en el PC Linux del usuario y hace todo el trabajo: abre las terminales, mide el sistema, ejecuta acciones y guarda los datos. La app del móvil es solo el cliente que lo muestra y le manda órdenes.

**Estado:** ver `04-plan-de-fases.md` (fases 0 a 7 cerradas; de la 4 a la 7, con pruebas pendientes).

## Stack (resumen)

| Pieza | Tecnología |
|---|---|
| Lenguaje y servidor | Python 3.11+, FastAPI + Uvicorn, asyncio |
| Ejecución | Servicio de usuario de systemd (nunca root ni sudo) |
| Datos | SQLite con patrón repository, sin ORM (`schema.sql`) |
| Sistema | `psutil` (métricas), `systemctl --user` y `loginctl` (servicio y *linger*) |
| Terminal | **tmux** (3.2 o posterior) para las sesiones, con su modo control para el enganche en vivo |
| Acceso desde fuera | iroh (P2P, sin VPN ni abrir puertos) |

Fuente de verdad del stack: `../documentos-generales-del-proyecto/02-necesidades-tecnologicas.md`.

## Documentos de esta carpeta

| Documento | Contenido |
|---|---|
| [`tui.md`](tui.md) | Especificación de la TUI del agente (`sysmote`): el panel de una sola vista, las teclas, las ventanas, el comportamiento y los colores |
| [`contrato-api-fase3.md`](contrato-api-fase3.md) | El contrato de la API: login, registro, sesión, errores, emparejamiento, QR y `GET /metrics` |
| [`notificaciones.md`](notificaciones.md) | El historial de notificaciones, las reglas de alerta, los avisos de las acciones, el envío al móvil y `sysmote notify` |
| [`notas.md`](notas.md) | Las notas del espacio compartido: rutas, campos y errores |
| [`estructura.md`](estructura.md) | Organización de `agent/sysmote/` (`api/`, `services/`, `repositories/`, `models/`, `tui/`) y qué entra en cada carpeta, fase a fase |
| [`tests.md`](tests.md) | Los tests del agente (`agent/tests/`): qué prueba cada archivo y para qué sirve |

## Dónde está el resto sobre el agente

Para no duplicar, el resto del diseño del agente sigue en los documentos generales:

| Tema | Dónde |
|---|---|
| Módulos funcionales (terminal, métricas, procesos, acciones, notas…) | `01-memoria-tecnica.md`, §3 |
| Base de datos y esquema | `01-memoria-tecnica.md`, §6 |
| API REST y WebSocket | `01-memoria-tecnica.md`, §3 (rutas de cada módulo) |
| Seguridad | `01-memoria-tecnica.md`, §5 |
| Terminal remota y acciones rápidas (tmux, API, ventana del PC) | [`../terminal/`](../terminal/README.md) |
| Acceso remoto con iroh (túnel del agente, `iroh_tunnel.py`) | [`../iroh/`](../iroh/README.md) |
| Instalación y servicio systemd | `01-memoria-tecnica.md`, §8 · `02-necesidades-tecnologicas.md`, §7 |
| Fases de implementación | `04-plan-de-fases.md` |

## Implementación actual

- **API:** las rutas de seguridad están en el contrato de la fase 3 ([`contrato-api-fase3.md`](contrato-api-fase3.md)), y `GET /metrics` exige sesión. `/docs` está desactivado. Las rutas de la terminal están en [`../terminal/02-implementacion.md`](../terminal/02-implementacion.md) §2, y las de las acciones rápidas, en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md) §2. Las del historial de notificaciones, las reglas de alerta y `/ws/events`, en [`notificaciones.md`](notificaciones.md), y las de las notas, en [`notas.md`](notas.md). Solo faltan las de procesos, que llegan en la fase 8.
- **Servicio:** `sysmote serve` y la ventana Servicio de la TUI, descritos en [`estructura.md`](estructura.md) y [`tui.md`](tui.md).
- **Seguridad:** descrita en [`estructura.md`](estructura.md) y [`tui.md`](tui.md); las tablas, en `agent/sysmote/schema.sql`. Cada archivo del código empieza con un comentario que explica su papel.
