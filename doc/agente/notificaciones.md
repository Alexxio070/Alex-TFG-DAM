# Notificaciones del agente

Cómo guarda el agente los avisos del PC, qué reglas los crean y cómo los consulta la app. Diseño general: `01-memoria-tecnica.md` §3 (Módulo G).

**Estado (29/12/2026):** hechos el historial, `sysmote notify` y las reglas de alerta. Los avisos de las acciones rápidas y la entrega al móvil (`/ws/events`) llegan en las siguientes partes de la fase 6. Hasta entonces los avisos se guardan, pero no llegan al móvil.

## `sysmote notify`

```bash
make && sysmote notify "Compilación terminada"
```

- Entrega el mensaje al agente en marcha por un socket Unix, `~/.local/share/sysmote/avisos.sock`. No pide sesión: el archivo es `0600` y su carpeta `0700`, así que solo lo puede usar el usuario del PC.
- El mensaje tiene entre 1 y 1000 caracteres, sin contar los espacios de los extremos.
- Si el aviso se guarda, no escribe nada y termina con código 0. Si no (agente parado, sin cuenta o mensaje no válido), dice el motivo y termina con código 1.
- **Protocolo:** el comando envía el mensaje en UTF-8 y cierra la escritura; el agente contesta `ok` o el motivo del rechazo. Si el mensaje no llega entero en 2 segundos, el agente corta.
- Si el agente anterior no se cerró bien, el nuevo sustituye su socket. Si hay otro agente en marcha, no se lo quita.
- Linux limita la ruta de un socket a 107 caracteres. Con una carpeta personal de ruta muy larga, el agente funciona pero `sysmote notify` no; lo avisa en su registro.

El código está en `agent/sysmote/socket_avisos.py` y lo arranca `Servidores` (`server.py`).

## Historial

Todas las rutas exigen sesión.

| Ruta | Qué hace |
|---|---|
| `GET /notificaciones` | Los últimos 200 avisos que cumplen los filtros, con el más reciente primero |
| `PATCH /notificaciones/{id}` | Con `{"leida": true}` o `{"leida": false}`, marca el aviso y lo devuelve |
| `DELETE /notificaciones/{id}` | Borra un aviso (`204`) |
| `DELETE /notificaciones` | Borra todo el historial (`204`) |

```json
{ "notificaciones": [ {
  "id": 7, "origen": "manual", "regla_id": null, "ejecucion_id": null,
  "titulo": "Aviso del PC", "mensaje": "Compilación terminada",
  "fecha": "2026-12-29T18:30:00+00:00", "leida": false
} ] }
```

Los filtros son opcionales y se combinan:

| Filtro | Valor |
|---|---|
| `origen` | `manual`, `regla` o `accion` |
| `leida` | `true` o `false` |
| `q` | Texto que aparece en el título o en el mensaje. No distingue mayúsculas, salvo en las letras con tilde y la `ñ` (límite de SQLite) |
| `desde`, `hasta` | Fecha ISO 8601 con zona horaria; los límites se incluyen |

Errores: `404 notificacion_desconocida` si el aviso ya no existe y `422 peticion_invalida` si un filtro no es válido.

## Reglas de alerta

Todas las rutas exigen sesión.

| Ruta | Qué hace |
|---|---|
| `GET /reglas` | Todas las reglas, activas o no: `{"reglas": [...]}` |
| `POST /reglas` | Crea una regla y la devuelve (`201`) |
| `PUT /reglas/{id}` | Sustituye todos sus datos y la devuelve; también sirve para activarla o desactivarla |
| `DELETE /reglas/{id}` | Borra la regla (`204`); sus avisos siguen en el historial |

```json
{
  "id": 1, "nombre": "CPU alta", "metrica": "cpu", "particion": null,
  "operador": "mayor", "umbral": 90, "duracion_seg": 120, "cooldown_seg": 600, "activa": true
}
```

| Campo | Valor |
|---|---|
| `nombre` | De 1 a 50 caracteres; es el título del aviso |
| `metrica` | `cpu`, `ram`, `temperatura` o `disco` |
| `particion` | El `id` de una partición de `GET /metrics`. Obligatoria en las reglas de disco y nula en las demás |
| `operador` | `mayor` o `menor`; el valor igual al umbral no cuenta |
| `umbral` | De 0 a 100 (porcentaje de uso), o de 0 a 150 °C en las de temperatura |
| `duracion_seg` | Cuánto tiene que cumplirse seguida antes de avisar: de 0 a 86400 |
| `cooldown_seg` | Tiempo mínimo entre dos avisos de la regla: de 60 a 86400 |
| `activa` | `true` si no se indica |

Errores: `404 regla_desconocida` y `422 peticion_invalida`.

### Cómo se comprueban

- El agente revisa las reglas cada 5 segundos, así que un aviso puede tardar ese tiempo de más y un pico más corto puede no verse. La CPU es la media de esos 5 segundos.
- Si la regla se sigue cumpliendo, el aviso se repite cada `cooldown_seg`. Si deja de cumplirse, la duración vuelve a contar desde cero, pero el tiempo entre avisos se respeta.
- Si no se puede medir (sin sensor de temperatura o con la partición desmontada), la regla no avisa.
- El seguimiento está solo en memoria: al editar una regla o reiniciar el agente empieza de cero, y puede avisar antes de que pase su `cooldown_seg`.
- El mensaje lleva lo medido y el límite, por ejemplo `CPU: 93,4 % (límite: más de 90 %)`. La temperatura va siempre en °C, aunque la app muestre °F.

La comprobación está en `services/vigilancia_service.py` y la arranca `Servidores` en un hilo propio: psutil calcula el uso de CPU respecto a la lectura anterior del mismo hilo.

## Base de datos

- **`notificacion`:** los `id` no se repiten aunque se vacíe el historial, porque el móvil pedirá los avisos posteriores al último que recibió. Al borrar una regla o una ejecución, sus avisos se conservan sin esa referencia.
- **`regla_alerta`:** una fila por regla. `particion` solo se rellena en las de disco.
