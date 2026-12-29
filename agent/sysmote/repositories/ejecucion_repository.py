"""Acceso a la tabla `ejecucion`: el historial de las acciones rápidas."""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.accion import Accion, Ejecucion, EjecucionConSalida

MAXIMO_LISTADO = 200

_COLUMNS = (
    "e.id, e.accion_id, a.nombre, e.terminal_id, e.comando, e.inicio, e.fin, e.estado, "
    "e.codigo_salida"
)
_TABLAS = "ejecucion e JOIN accion_rapida a ON a.id = e.accion_id"


def _campos(row: tuple) -> dict:
    return {
        "id": row[0],
        "accion_id": row[1],
        "accion": row[2],
        "terminal_id": row[3],
        "comando": row[4],
        "inicio": row[5],
        "fin": row[6],
        "estado": row[7],
        "codigo_salida": row[8],
    }


def crear(
    connection: sqlite3.Connection, accion: Accion, terminal_id: str, notificar: bool = False
) -> int:
    """Apunta una ejecución en curso y devuelve su id."""
    cursor = connection.execute(
        "INSERT INTO ejecucion (accion_id, terminal_id, comando, inicio, notificar) "
        "VALUES (?, ?, ?, ?, ?)",
        (accion.id, terminal_id, accion.comando, datetime.now(UTC).isoformat(), notificar),
    )
    connection.commit()
    return cursor.lastrowid


def terminar(
    connection: sqlite3.Connection, terminal_id: str, estado: str, codigo_salida: int, salida: str
) -> None:
    """Apunta cómo ha acabado la ejecución de esa terminal."""
    connection.execute(
        "UPDATE ejecucion SET fin = ?, estado = ?, codigo_salida = ?, salida = ? "
        "WHERE terminal_id = ?",
        (datetime.now(UTC).isoformat(), estado, codigo_salida, salida, terminal_id),
    )
    connection.commit()


def por_notificar(connection: sqlite3.Connection, terminal_id: str) -> tuple[int, str] | None:
    """Devuelve el id de la ejecución y el nombre de su acción, si se pidió avisar al terminar."""
    return connection.execute(
        f"SELECT e.id, a.nombre FROM {_TABLAS} WHERE e.terminal_id = ? AND e.notificar",
        (terminal_id,),
    ).fetchone()


def terminales_en_curso(connection: sqlite3.Connection, hasta: str) -> list[str]:
    """Devuelve las terminales de las ejecuciones que constan en curso, iniciadas como tarde en `hasta`."""
    rows = connection.execute(
        "SELECT terminal_id FROM ejecucion WHERE estado = 'en_curso' AND inicio <= ?", (hasta,)
    )
    return [row[0] for row in rows]


def interrumpir(connection: sqlite3.Connection, terminal_id: str) -> None:
    """Marca la ejecución como interrumpida, salvo que haya terminado mientras tanto."""
    connection.execute(
        "UPDATE ejecucion SET estado = 'interrumpida' "
        "WHERE terminal_id = ? AND estado = 'en_curso'",
        (terminal_id,),
    )
    connection.commit()


def listar(connection: sqlite3.Connection, accion_id: int | None) -> list[Ejecucion]:
    """Devuelve las últimas ejecuciones, de una acción o de todas, con la más reciente primero."""
    rows = connection.execute(
        f"SELECT {_COLUMNS} FROM {_TABLAS} WHERE ? IS NULL OR e.accion_id = ? "
        "ORDER BY e.id DESC LIMIT ?",
        (accion_id, accion_id, MAXIMO_LISTADO),
    )
    return [Ejecucion(**_campos(row)) for row in rows]


def obtener(connection: sqlite3.Connection, ejecucion_id: int) -> EjecucionConSalida | None:
    """Busca una ejecución por su id, con su salida."""
    row = connection.execute(
        f"SELECT {_COLUMNS}, e.salida FROM {_TABLAS} WHERE e.id = ?", (ejecucion_id,)
    ).fetchone()
    return EjecucionConSalida(**_campos(row), salida=row[9]) if row else None


def eliminar(connection: sqlite3.Connection, ejecucion_id: int) -> None:
    """Borra una ejecución del historial."""
    connection.execute("DELETE FROM ejecucion WHERE id = ?", (ejecucion_id,))
    connection.commit()


def vaciar(connection: sqlite3.Connection, accion_id: int | None) -> None:
    """Borra el historial de una acción o de todas."""
    connection.execute(
        "DELETE FROM ejecucion WHERE ? IS NULL OR accion_id = ?", (accion_id, accion_id)
    )
    connection.commit()
