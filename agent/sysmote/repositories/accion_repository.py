"""Acceso a la tabla `accion_rapida`: los comandos guardados.

Ninguna función confirma los cambios: lo hace el servicio, que agrupa varias en una transacción.
"""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.accion import Accion, DatosAccion

_COLUMNS = "id, grupo_id, nombre, comando, icono, confirmar, orden"


def _to_accion(row: tuple) -> Accion:
    return Accion(
        id=row[0],
        grupo_id=row[1],
        nombre=row[2],
        comando=row[3],
        icono=row[4],
        confirmar=bool(row[5]),
        orden=row[6],
    )


def listar(connection: sqlite3.Connection) -> list[Accion]:
    """Devuelve todas las acciones, sueltas y en carpetas, por su posición."""
    rows = connection.execute(f"SELECT {_COLUMNS} FROM accion_rapida ORDER BY orden")
    return [_to_accion(row) for row in rows]


def obtener(connection: sqlite3.Connection, accion_id: int) -> Accion | None:
    """Busca una acción por su id."""
    row = connection.execute(
        f"SELECT {_COLUMNS} FROM accion_rapida WHERE id = ?", (accion_id,)
    ).fetchone()
    return _to_accion(row) if row else None


def crear(connection: sqlite3.Connection, usuario_id: int, datos: DatosAccion, orden: int) -> int:
    """Crea una acción suelta y devuelve su id."""
    ahora = datetime.now(UTC).isoformat()
    cursor = connection.execute(
        "INSERT INTO accion_rapida (usuario_id, nombre, comando, icono, confirmar, orden, "
        "creado_en, actualizado_en) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
        (
            usuario_id,
            datos.nombre,
            datos.comando,
            datos.icono,
            datos.confirmar,
            orden,
            ahora,
            ahora,
        ),
    )
    return cursor.lastrowid


def actualizar(connection: sqlite3.Connection, accion_id: int, datos: DatosAccion) -> None:
    """Cambia los datos de la acción, pero no su sitio."""
    connection.execute(
        "UPDATE accion_rapida SET nombre = ?, comando = ?, icono = ?, confirmar = ?, "
        "actualizado_en = ? WHERE id = ?",
        (
            datos.nombre,
            datos.comando,
            datos.icono,
            datos.confirmar,
            datetime.now(UTC).isoformat(),
            accion_id,
        ),
    )


def colocar(
    connection: sqlite3.Connection, accion_id: int, grupo_id: int | None, orden: int
) -> None:
    """Pone la acción en una carpeta (o suelta) y en una posición."""
    connection.execute(
        "UPDATE accion_rapida SET grupo_id = ?, orden = ? WHERE id = ?",
        (grupo_id, orden, accion_id),
    )


def eliminar(connection: sqlite3.Connection, accion_id: int) -> None:
    """Borra la acción y su historial."""
    connection.execute("DELETE FROM accion_rapida WHERE id = ?", (accion_id,))
