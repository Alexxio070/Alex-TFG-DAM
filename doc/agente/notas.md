# Notas del agente

Cómo guarda el agente las notas del espacio compartido y cómo se consultan. Diseño general: `01-memoria-tecnica.md` §3 (Módulo F).

**Estado (30/12/2026):** hecho en el agente y en la TUI ([`tui.md`](tui.md), «Notas»). Falta conectar la pantalla de la app, que todavía muestra datos simulados.

## Rutas

Todas exigen sesión.

| Ruta | Qué hace |
|---|---|
| `GET /notas` | Todas las notas, con la última modificada primero. Con `?q=`, solo las que contienen ese texto |
| `POST /notas` | Crea una nota con origen `movil` y la devuelve (`201`) |
| `PUT /notas/{id}` | Cambia su contenido y la devuelve |
| `DELETE /notas/{id}` | Borra la nota (`204`) |

El cuerpo de `POST` y `PUT` es `{"contenido": "…"}`: de 1 a 10 000 caracteres, sin contar los espacios de los extremos, que se quitan.

```json
{ "notas": [ {
  "id": 3, "tipo": "enlace", "contenido": "Ver https://ejemplo.com", "origen": "movil",
  "creado_en": "2026-12-30T18:30:00+00:00", "actualizado_en": "2026-12-30T18:30:00+00:00"
} ] }
```

- **`tipo`:** `texto` o `enlace`. Lo calcula el agente cada vez que se guarda la nota, con la misma regla que la app usa para mostrar los enlaces (`note_links.dart`): un prefijo `http://`, `https://` o `www.` seguido de algo más que puntuación. Los dos tests deben usar los mismos casos.
- **`origen`:** `movil` o `pc`, según dónde se creó. No cambia al editarla.
- **Búsqueda:** no distingue mayúsculas, salvo en las letras con tilde y la `ñ` (límite de SQLite).
- **Ediciones a la vez:** se guarda el último cambio.

Errores: `404 nota_desconocida` si la nota ya no existe y `422 peticion_invalida` si el contenido no es válido.

## Código

`api/notas.py` → `services/nota_service.py` → `repositories/nota_repository.py`, con la tabla `nota`. La TUI usa el mismo servicio, con origen `pc`. La tabla no necesita migración: `schema.sql` la crea al abrir una base de datos que ya existía.
