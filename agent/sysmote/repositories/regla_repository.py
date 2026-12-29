"""Acceso a la tabla `regla_alerta`."""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.regla import DatosRegla, Regla

_COLUMNS = "id, nombre, metrica, particion, operador, umbral, duracion_seg, cooldown_seg, activa"


def _to_regla(row: tuple) -> Regla:
    return Regla(
        id=row[0],
        nombre=row[1],
        metrica=row[2],
        particion=row[3],
        operador=row[4],
        umbral=row[5],
        duracion_seg=row[6],
        cooldown_seg=row[7],
        activa=row[8],
    )


def listar(connection: sqlite3.Connection) -> list[Regla]:
    """Devuelve todas las reglas, de la más antigua a la más reciente."""
    rows = connection.execute(f"SELECT {_COLUMNS} FROM regla_alerta ORDER BY id")
    return [_to_regla(row) for row in rows]


def obtener(connection: sqlite3.Connection, regla_id: int) -> Regla | None:
    """Busca una regla por su id."""
    row = connection.execute(
        f"SELECT {_COLUMNS} FROM regla_alerta WHERE id = ?", (regla_id,)
    ).fetchone()
    return _to_regla(row) if row else None


def crear(connection: sqlite3.Connection, usuario_id: int, datos: DatosRegla) -> int:
    """Crea una regla y devuelve su id."""
    cursor = connection.execute(
        "INSERT INTO regla_alerta (usuario_id, nombre, metrica, particion, operador, umbral, "
        "duracion_seg, cooldown_seg, activa, creado_en) "
        "VALUES (:usuario_id, :nombre, :metrica, :particion, :operador, :umbral, "
        ":duracion_seg, :cooldown_seg, :activa, :creado_en)",
        {
            **datos.model_dump(),
            "usuario_id": usuario_id,
            "creado_en": datetime.now(UTC).isoformat(),
        },
    )
    connection.commit()
    return cursor.lastrowid


def actualizar(connection: sqlite3.Connection, regla_id: int, datos: DatosRegla) -> None:
    """Sustituye los datos de la regla."""
    connection.execute(
        "UPDATE regla_alerta SET nombre = :nombre, metrica = :metrica, particion = :particion, "
        "operador = :operador, umbral = :umbral, duracion_seg = :duracion_seg, "
        "cooldown_seg = :cooldown_seg, activa = :activa WHERE id = :id",
        {**datos.model_dump(), "id": regla_id},
    )
    connection.commit()


def eliminar(connection: sqlite3.Connection, regla_id: int) -> None:
    """Borra la regla; sus avisos se conservan."""
    connection.execute("DELETE FROM regla_alerta WHERE id = ?", (regla_id,))
    connection.commit()
