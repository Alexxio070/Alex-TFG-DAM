"""Acceso a la tabla `nota`."""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.nota import Nota, OrigenNota, TipoNota
from sysmote.repositories.busqueda import patron

_COLUMNS = "id, tipo, contenido, origen, creado_en, actualizado_en"


def _to_nota(row: tuple) -> Nota:
    return Nota(
        id=row[0],
        tipo=row[1],
        contenido=row[2],
        origen=row[3],
        creado_en=row[4],
        actualizado_en=row[5],
    )


def listar(connection: sqlite3.Connection, busqueda: str | None) -> list[Nota]:
    """Devuelve las notas que contienen `busqueda`, o todas, con la última modificada primero."""
    rows = connection.execute(
        f"SELECT {_COLUMNS} FROM nota "
        "WHERE (:patron IS NULL OR contenido LIKE :patron ESCAPE '\\') "
        "ORDER BY actualizado_en DESC, id DESC",
        {"patron": patron(busqueda)},
    )
    return [_to_nota(row) for row in rows]


def obtener(connection: sqlite3.Connection, nota_id: int) -> Nota | None:
    """Busca una nota por su id."""
    row = connection.execute(f"SELECT {_COLUMNS} FROM nota WHERE id = ?", (nota_id,)).fetchone()
    return _to_nota(row) if row else None


def crear(
    connection: sqlite3.Connection,
    usuario_id: int,
    tipo: TipoNota,
    contenido: str,
    origen: OrigenNota,
) -> int:
    """Crea una nota y devuelve su id."""
    ahora = datetime.now(UTC).isoformat()
    cursor = connection.execute(
        "INSERT INTO nota (usuario_id, tipo, contenido, origen, creado_en, actualizado_en) "
        "VALUES (?, ?, ?, ?, ?, ?)",
        (usuario_id, tipo, contenido, origen, ahora, ahora),
    )
    connection.commit()
    return cursor.lastrowid


def actualizar(
    connection: sqlite3.Connection, nota_id: int, tipo: TipoNota, contenido: str
) -> None:
    """Cambia el contenido de la nota y su tipo."""
    connection.execute(
        "UPDATE nota SET tipo = ?, contenido = ?, actualizado_en = ? WHERE id = ?",
        (tipo, contenido, datetime.now(UTC).isoformat(), nota_id),
    )
    connection.commit()


def eliminar(connection: sqlite3.Connection, nota_id: int) -> None:
    """Borra la nota."""
    connection.execute("DELETE FROM nota WHERE id = ?", (nota_id,))
    connection.commit()
