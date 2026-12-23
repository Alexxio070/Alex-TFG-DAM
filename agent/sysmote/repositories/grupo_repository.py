"""Acceso a la tabla `grupo`: las carpetas de la cuadrícula.

Ninguna función confirma los cambios: lo hace el servicio, que agrupa varias en una transacción.
"""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.accion import DatosGrupo, Grupo

_COLUMNS = "id, nombre, color, orden"


def _to_grupo(row: tuple) -> Grupo:
    return Grupo(id=row[0], nombre=row[1], color=row[2], orden=row[3])


def listar(connection: sqlite3.Connection) -> list[Grupo]:
    """Devuelve las carpetas en el orden de la cuadrícula."""
    rows = connection.execute(f"SELECT {_COLUMNS} FROM grupo ORDER BY orden")
    return [_to_grupo(row) for row in rows]


def obtener(connection: sqlite3.Connection, grupo_id: int) -> Grupo | None:
    """Busca una carpeta por su id."""
    row = connection.execute(f"SELECT {_COLUMNS} FROM grupo WHERE id = ?", (grupo_id,)).fetchone()
    return _to_grupo(row) if row else None


def crear(connection: sqlite3.Connection, usuario_id: int, datos: DatosGrupo, orden: int) -> int:
    """Crea una carpeta vacía y devuelve su id."""
    cursor = connection.execute(
        "INSERT INTO grupo (usuario_id, nombre, color, orden, creado_en) VALUES (?, ?, ?, ?, ?)",
        (usuario_id, datos.nombre, datos.color, orden, datetime.now(UTC).isoformat()),
    )
    return cursor.lastrowid


def actualizar(connection: sqlite3.Connection, grupo_id: int, datos: DatosGrupo) -> None:
    """Cambia el nombre y el color."""
    connection.execute(
        "UPDATE grupo SET nombre = ?, color = ? WHERE id = ?", (datos.nombre, datos.color, grupo_id)
    )


def colocar(connection: sqlite3.Connection, grupo_id: int, orden: int) -> None:
    """Cambia la posición en la cuadrícula."""
    connection.execute("UPDATE grupo SET orden = ? WHERE id = ?", (orden, grupo_id))


def eliminar(connection: sqlite3.Connection, grupo_id: int) -> None:
    """Borra la carpeta, con las acciones que contenga y su historial."""
    connection.execute("DELETE FROM grupo WHERE id = ?", (grupo_id,))
