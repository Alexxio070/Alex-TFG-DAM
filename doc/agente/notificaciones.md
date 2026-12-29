# Notificaciones del agente

Cómo guarda el agente los avisos del PC y cómo los consulta la app. Diseño general: `01-memoria-tecnica.md` §3 (Módulo G).

**Estado (29/12/2026):** hechos el historial y `sysmote notify`. Las reglas de alerta, los avisos de las acciones rápidas y la entrega al móvil (`/ws/events`) llegan en las siguientes partes de la fase 6. Hasta entonces los avisos se guardan, pero no llegan al móvil.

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

## Base de datos

- **`notificacion`:** los `id` no se repiten aunque se vacíe el historial, porque el móvil pedirá los avisos posteriores al último que recibió. Al borrar una regla o una ejecución, sus avisos se conservan sin esa referencia.
- **`regla_alerta`:** la tabla ya existe, porque `notificacion` la referencia, pero todavía no se usa.
