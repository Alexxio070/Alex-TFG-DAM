# Documentación de la terminal remota y las acciones rápidas

Todo lo específico de la fase 5: la **terminal remota** y las **acciones rápidas**, que se ejecutan en ella (`../documentos-generales-del-proyecto/04-plan-de-fases.md`). Qué es, cómo se ha implementado, qué problemas dio y cómo se solucionaron, y qué pruebas hay.

**Estado (23/12/2026):** la terminal está implementada en el agente y en la app, y probada en un móvil físico por red local y por iroh con datos móviles. Lo que falta por probar está en `04-pruebas.md`. Las acciones rápidas también están implementadas y probadas en el móvil por las dos vías (24/12/2026; `05-acciones-rapidas.md` §5).

## Documentos de esta carpeta

| Documento | Contenido |
|---|---|
| [`01-que-es-y-como-funciona.md`](01-que-es-y-como-funciona.md) | La idea, las piezas, el ciclo de vida de una sesión, qué hace falta en el PC, los límites y la evolución prevista |
| [`02-implementacion.md`](02-implementacion.md) | El agente (tmux en modo control, API y WebSocket, ventana del PC), la app (repositorios, enganche y pestañas) y el paso por iroh |
| [`03-problemas-y-soluciones.md`](03-problemas-y-soluciones.md) | Los fallos encontrados en los prototipos, en la implementación y en el móvil, y cómo se arreglaron |
| [`04-pruebas.md`](04-pruebas.md) | Qué cubre cada test automático, las pruebas a mano y lo que falta |
| [`05-acciones-rapidas.md`](05-acciones-rapidas.md) | Cómo se ejecuta una acción, su API, la app, los problemas y las pruebas |

## Dónde está el resto sobre la terminal

| Tema | Dónde |
|---|---|
| Por qué tmux y qué alternativas se descartaron | `../documentos-generales-del-proyecto/02-necesidades-tecnologicas.md` §2.2 y §2.5 |
| Decisiones y su fecha | `../documentos-generales-del-proyecto/07-resumen-decisiones-y-contexto.md` §3.3 y §3.12 |
| Objetivos y pendientes de la fase | `../documentos-generales-del-proyecto/04-plan-de-fases.md`, fase 5 |
| Pantalla, textos y ajustes | [`../ui/interfaz-app.md`](../ui/interfaz-app.md) §3, §5 y §7 |
| `xterm.dart`: el paquete que dibuja la terminal | [`../ui/xterm-dart.md`](../ui/xterm-dart.md) |
| Túnel iroh | [`../iroh/`](../iroh/README.md) |
