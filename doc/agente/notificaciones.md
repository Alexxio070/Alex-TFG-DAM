# Notificaciones del agente

Cómo guarda el agente los avisos del PC, qué reglas los crean y cómo los consulta la app. Diseño general: `01-memoria-tecnica.md` §3 (Módulo G).

**Estado (30/12/2026):** completo en el agente y en la app. El agente tiene historial, `sysmote notify`, reglas de alerta, avisos de las acciones rápidas y envío al móvil (`/ws/events`). La app ya los recibe ([`../ui/segundo-plano.md`](../ui/segundo-plano.md)) y tiene su historial en la sección «Avisos» ([`../ui/interfaz-app.md`](../ui/interfaz-app.md) §6 bis), desde donde se gestionan las reglas. Probado el 30/12/2026 en un Xiaomi Redmi 13C, por iroh con datos móviles.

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

## Avisos de las acciones rápidas

`POST /acciones/{id}/ejecutar` admite `"notificar": true` (por defecto, `false`). Cuando el comando termina se guarda un aviso con el nombre de la acción como título y «Ha terminado bien» o «Ha fallado (código 3)» como mensaje. La app lo envía con el valor de «Notificar al terminar», de Ajustes.

- El aviso lo guarda `fin_accion`, un proceso aparte, así que no se pierde aunque el agente esté parado cuando el comando termine.
- Cancelar con Ctrl+C o cerrar la terminal a mitad no avisa: lo ha hecho el propio usuario.

## Envío al móvil: `WS /ws/events`

El token viaja en la cabecera `Authorization` del *handshake*, igual que en la terminal. El agente envía siempre el mismo mensaje:

```json
{ "ultimo": 9, "notificaciones": [ { "id": 9, "origen": "accion", "…": "…" } ] }
```

- `notificaciones` tiene avisos sin leer, del más antiguo al más reciente, con los mismos campos que en el historial. Como mucho, los 200 últimos.
- `ultimo` es el id que el móvil debe guardar. Al volver a conectar lo pasa en `?desde=9` y recibe lo que se perdió.
- **El primer mensaje llega siempre**, aunque no haya pendientes. Después llega uno cada vez que hay avisos nuevos, como mucho un segundo más tarde.
- **Sin `desde`** (la primera vez) no se envía el historial anterior, solo el valor de `ultimo`.
- Si `desde` es mayor que el último id que ha usado el agente, viene de otra base de datos y se envían todos los avisos sin leer.
- El agente descarta lo que envíe la app.

| Cierre | Motivo | Qué significa |
|---|---|---|
| 4001 | `no_autenticado`, `sesion_caducada` o `desemparejado` | La sesión ha terminado. El agente lo comprueba cada 30 segundos, no cada 5 como en la terminal, porque cada comprobación escribe en la base de datos y esta conexión está siempre abierta |

Cualquier otro cierre es un corte de red o una parada del agente: la app debe volver a conectar. Sin una sesión válida, el *handshake* responde `401`.

El código está en `api/eventos.py`; lo que comparte con la terminal, en `api/websockets.py`. El agente busca los avisos nuevos en la base de datos cada segundo, porque también los guardan otros procesos.

## Base de datos

- **`notificacion`:** los `id` no se repiten aunque se vacíe el historial, porque el móvil pedirá los avisos posteriores al último que recibió. Al borrar una regla o una ejecución, sus avisos se conservan sin esa referencia.
- **`regla_alerta`:** una fila por regla. `particion` solo se rellena en las de disco.
- **`ejecucion.notificar`:** si hay que avisar cuando termine. Se añadió con la migración 2 (esquema 3).
