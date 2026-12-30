# Acciones rápidas

La segunda parte de la fase 5: comandos guardados que se ejecutan con un toque. En la app se llaman **macros**; en el agente, `acciones`, y sus carpetas, `grupos`. Qué ofrecen y sus reglas están en `../documentos-generales-del-proyecto/01-memoria-tecnica.md` §3 (Módulo E); lo que ve el usuario, en [`../ui/interfaz-app.md`](../ui/interfaz-app.md) §3.

## 1. Cómo se ejecuta

Ejecutar una acción es abrir una terminal como las demás, pero con su comando en lugar de un shell que espera órdenes.

1. El agente apunta la ejecución en la tabla `ejecucion`, en curso.
2. Abre una sesión de tmux y ejecuta en ella `$SHELL -l -i -c "<comando>"`, para que valgan los alias y variables del usuario. Antes del comando limpia la pantalla, porque algunas configuraciones muestran un mensaje al arrancar.
3. Cuando el comando termina, tmux conserva la pantalla (`remain-on-exit`) y lanza `python -m sysmote.fin_accion <terminal>` (*hook* `pane-died`).
4. Ese proceso guarda el código de salida, los últimos 2000 caracteres de la salida y, si se pidió, el aviso. Después cierra la sesión, salvo si el comando ha fallado.

El paso 4 es un proceso aparte, así que el resultado se guarda aunque el agente se haya parado mientras tanto.

| Cómo acaba | Estado | Su terminal |
|---|---|---|
| Código 0 | `correcta` | Se cierra |
| Código 130 (Ctrl+C) | `cancelada` | Se cierra |
| Otro código, o una señal (128 más su número) | `error` | Se queda abierta |
| La terminal se cierra o el PC se apaga antes de acabar | `interrumpida` | Ya no existe |

tmux no avisa si la terminal se cierra a la fuerza: las interrumpidas se detectan al consultar el historial, cuando una ejecución en curso ya no tiene terminal. No cuentan los 5 primeros segundos, porque su terminal puede estar abriéndose.

## 2. Agente

| Archivo (`agent/sysmote/`) | Qué hace |
|---|---|
| `api/acciones.py` | Las rutas |
| `services/cuadricula_service.py` | Grupos, acciones y orden, con sus reglas |
| `services/ejecucion_service.py` | Ejecutar, apuntar el final y consultar el historial |
| `repositories/grupo_repository.py`, `accion_repository.py`, `ejecucion_repository.py` | Una tabla cada uno |
| `fin_accion.py` | Lo ejecuta tmux, en otro proceso, cuando acaba el comando |
| `models/accion.py` | Los datos de las peticiones y respuestas |

Todas las rutas exigen la sesión iniciada.

| Ruta | Petición | Respuesta |
|---|---|---|
| `GET /grupos` | — | `200 {"grupos": [{"id", "nombre", "color", "orden"}]}` |
| `POST /grupos` · `PUT /grupos/{id}` | `{"nombre", "color"}`, con el color de 0 a 5 | `201` · `200`, con el grupo |
| `DELETE /grupos/{id}?modo=` | `mover` deja sueltas sus acciones; `borrar` las borra | `204` |
| `GET /acciones` | — | `200 {"acciones": [{"id", "grupo_id", "nombre", "comando", "icono", "confirmar", "orden"}]}` |
| `POST /acciones` · `PUT /acciones/{id}` | `{"nombre", "comando", "icono", "confirmar"}`; el nombre, de 1 a 50 caracteres; el comando, de hasta 4000 y sin el carácter nulo; el icono, `volume`, `lock`, `moon` o `bolt` (por defecto) | `201` · `200`, con la acción |
| `DELETE /acciones/{id}` | — | `204`; borra también su historial |
| `PUT /orden` | `{"elementos": [{"tipo": "accion", "id": 1}, {"tipo": "grupo", "id": 2, "acciones": [3]}]}` | `204` |
| `POST /acciones/{id}/ejecutar` | `{"ventana": false, "notificar": false}`; `notificar` guarda un aviso cuando termine ([detalle](../agente/notificaciones.md)) | `201 {"id", "terminal", "ventana"}`: la ejecución y su terminal |
| `GET /ejecuciones?accion=` | La acción es opcional | `200 {"ejecuciones": [{"id", "accion_id", "accion", "terminal_id", "comando", "inicio", "fin", "estado", "codigo_salida"}]}`: las 200 últimas, sin la salida. En curso, `estado` es `en_curso` y `fin` es `null` |
| `GET /ejecuciones/{id}` | — | `200`, con los mismos datos y `salida` |
| `DELETE /ejecuciones/{id}` · `DELETE /ejecuciones?accion=` | — | `204` |

`PUT /orden` lleva la cuadrícula completa: si no coincide con lo que hay guardado (otro cambio se adelantó), se rechaza y la app vuelve a cargarla.

La cuadrícula admite 40 elementos. Al crear una carpeta se admite uno más, para poder agrupar dos acciones con la cuadrícula llena.

| Error | Código HTTP |
|---|---|
| `accion_desconocida`, `grupo_desconocido`, `ejecucion_desconocida` | 404 |
| `nombre_repetido`, `cuadricula_llena`, `cuadricula_cambiada`, `demasiadas_terminales` | 409 |
| `peticion_invalida` | 422 |
| `terminal_fallida` | 500 |
| `tmux_no_disponible` | 503 |

## 3. App

| Archivo (`App-movil/lib/`) | Qué hace |
|---|---|
| `data/repositories/macro_repository.dart` | La interfaz |
| `data/agent_macro_repository.dart` | Las rutas del agente, por la conexión elegida en Ajustes |
| `features/home/home_viewmodel.dart` | La cuadrícula. Los gestos se ven al momento y se guardan de uno en uno; si el agente rechaza uno, avisa y recarga |
| `features/home/run_macro.dart` | Ejecutar: confirmación, espera, hoja de resultado o terminal |
| `features/home/macro_detail_view.dart` | La ficha |
| `features/home/run_history_view.dart` y su ViewModel | El historial y el detalle de una ejecución |
| `features/home/power_command.dart` | Detectar un comando que apaga o reinicia el PC |

Tras lanzar una macro, la app espera medio segundo y pregunta cómo va. Si ha terminado bien, enseña la salida; si no, abre su terminal.

## 4. Problemas y soluciones

| Problema | Solución |
|---|---|
| `systemd-run` cambiaba los `$` del comando (`$$`, `${VAR}`) | La sesión se abre con un programa cualquiera y tmux lo sustituye por el comando (`respawn-pane`) |
| El mensaje de bienvenida de la shell se mezclaba con la salida | Se limpia la pantalla justo antes del comando |
| La salida se guarda a 80 columnas, más ancha que el móvil, y al partirla se rompían las tablas | La app no parte las líneas: se desplazan a los lados |
| Una carga lenta podía deshacer en pantalla lo que se acababa de mover | Si hay un cambio más reciente, la carga se descarta |

## 5. Pruebas

Los tests están en [`../agente/tests.md`](../agente/tests.md) (`test_acciones.py` y `test_ejecuciones.py`) y [`../ui/tests.md`](../ui/tests.md).

| Prueba a mano (23 y 24/12/2026) | Resultado |
|---|---|
| 100 acciones instantáneas en el agente | Cada una queda en el historial una vez |
| Comandos con Zsh, Bash y Fish en el PC | Bien |
| El código de la app contra un agente real, por HTTPS en el mismo PC: crear, mover, agrupar, ejecutar (rápida, lenta y con error), historial y borrado | Bien |
| En un Xiaomi Redmi 13C, hechas por el autor (24/12/2026): macros lentas y con error, carpetas, ficha e historial, y macros por iroh con datos móviles | Bien |

**Sin probar:** otra versión de tmux que la 3.8a.
