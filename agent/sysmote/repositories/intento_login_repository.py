"""Acceso a la tabla `intento_login`: el registro de intentos de login que usa el límite de intentos."""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.auth import IntentoLogin

_COLUMNAS = "id, usuario_id, nombre_usuario, origen, fecha, exito"


def _to_intento(row: tuple) -> IntentoLogin:
    return IntentoLogin(
        id=row[0],
        usuario_id=row[1],
        nombre_usuario=row[2],
        origen=row[3],
        fecha=row[4],
        exito=bool(row[5]),
    )


def registrar(
    connection: sqlite3.Connection,
    usuario_id: int | None,
    nombre_usuario: str,
    origen: str,
    exito: bool,
) -> IntentoLogin:
    """Guarda un intento con la fecha actual. `usuario_id` es `None` si el usuario no existe."""
    fecha = datetime.now(UTC).isoformat()
    cursor = connection.execute(
        "INSERT INTO intento_login (usuario_id, nombre_usuario, origen, fecha, exito) VALUES (?, ?, ?, ?, ?)",
        (usuario_id, nombre_usuario, origen, fecha, int(exito)),
    )
    connection.commit()
    return IntentoLogin(
        id=cursor.lastrowid,
        usuario_id=usuario_id,
        nombre_usuario=nombre_usuario,
        origen=origen,
        fecha=fecha,
        exito=exito,
    )


def listar_de_usuario(connection: sqlite3.Connection, nombre_usuario: str) -> list[IntentoLogin]:
    """Devuelve los intentos con ese nombre de usuario, del más antiguo al más reciente."""
    rows = connection.execute(
        f"SELECT {_COLUMNAS} FROM intento_login WHERE nombre_usuario = ? ORDER BY fecha ASC",
        (nombre_usuario,),
    ).fetchall()
    return [_to_intento(row) for row in rows]


def listar_ultimos(connection: sqlite3.Connection, maximo: int) -> list[IntentoLogin]:
    """Devuelve los últimos intentos de cualquier usuario, del más reciente al más antiguo."""
    rows = connection.execute(
        f"SELECT {_COLUMNAS} FROM intento_login ORDER BY id DESC LIMIT ?", (maximo,)
    ).fetchall()
    return [_to_intento(row) for row in rows]


def borrar_de_usuario(connection: sqlite3.Connection, nombre_usuario: str) -> None:
    """Borra los intentos de ese nombre de usuario (reinicio manual desde la TUI)."""
    connection.execute("DELETE FROM intento_login WHERE nombre_usuario = ?", (nombre_usuario,))
    connection.commit()
