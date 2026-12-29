"""Acceso a la tabla `notificacion`: el historial de avisos del PC."""

import sqlite3
from datetime import UTC, datetime

from sysmote.models.notificacion import FiltroNotificaciones, Notificacion, Origen

MAXIMO_LISTADO = 200

_COLUMNS = "id, origen, regla_id, ejecucion_id, titulo, mensaje, fecha, leida"


def _to_notificacion(row: tuple) -> Notificacion:
    return Notificacion(
        id=row[0],
        origen=row[1],
        regla_id=row[2],
        ejecucion_id=row[3],
        titulo=row[4],
        mensaje=row[5],
        fecha=row[6],
        leida=row[7],
    )


def _en_utc(fecha: datetime | None) -> str | None:
    # Las fechas se guardan en UTC y se comparan como texto.
    return fecha.astimezone(UTC).isoformat() if fecha else None


def _patron(busqueda: str | None) -> str | None:
    """Convierte la búsqueda en un patrón de LIKE que toma `%` y `_` como texto normal."""
    if busqueda is None:
        return None
    for caracter in ("\\", "%", "_"):
        busqueda = busqueda.replace(caracter, f"\\{caracter}")
    return f"%{busqueda}%"


def crear(
    connection: sqlite3.Connection,
    usuario_id: int,
    origen: Origen,
    titulo: str,
    mensaje: str,
    regla_id: int | None = None,
    ejecucion_id: int | None = None,
) -> None:
    """Guarda un aviso sin leer."""
    connection.execute(
        "INSERT INTO notificacion (usuario_id, origen, regla_id, ejecucion_id, titulo, mensaje, fecha) "
        "VALUES (?, ?, ?, ?, ?, ?, ?)",
        (
            usuario_id,
            origen,
            regla_id,
            ejecucion_id,
            titulo,
            mensaje,
            datetime.now(UTC).isoformat(),
        ),
    )
    connection.commit()


def listar(connection: sqlite3.Connection, filtro: FiltroNotificaciones) -> list[Notificacion]:
    """Devuelve los últimos avisos que cumplen el filtro, con el más reciente primero."""
    rows = connection.execute(
        f"SELECT {_COLUMNS} FROM notificacion "
        "WHERE (:origen IS NULL OR origen = :origen) "
        "AND (:leida IS NULL OR leida = :leida) "
        "AND (:patron IS NULL OR titulo LIKE :patron ESCAPE '\\' "
        "OR mensaje LIKE :patron ESCAPE '\\') "
        "AND (:desde IS NULL OR fecha >= :desde) "
        "AND (:hasta IS NULL OR fecha <= :hasta) "
        "ORDER BY id DESC LIMIT :maximo",
        {
            "origen": filtro.origen,
            "leida": filtro.leida,
            "patron": _patron(filtro.q),
            "desde": _en_utc(filtro.desde),
            "hasta": _en_utc(filtro.hasta),
            "maximo": MAXIMO_LISTADO,
        },
    )
    return [_to_notificacion(row) for row in rows]


def ultimo_id(connection: sqlite3.Connection) -> int:
    """Devuelve el id del último aviso creado, aunque ya se haya borrado, o 0 si no ha habido ninguno."""
    row = connection.execute(
        "SELECT seq FROM sqlite_sequence WHERE name = 'notificacion'"
    ).fetchone()
    return row[0] if row else 0


def sin_leer_entre(connection: sqlite3.Connection, desde: int, hasta: int) -> list[Notificacion]:
    """Devuelve los últimos avisos sin leer posteriores a `desde` y hasta `hasta`, por orden de llegada."""
    rows = connection.execute(
        f"SELECT {_COLUMNS} FROM notificacion WHERE id > ? AND id <= ? AND leida = 0 "
        "ORDER BY id DESC LIMIT ?",
        (desde, hasta, MAXIMO_LISTADO),
    ).fetchall()
    return [_to_notificacion(row) for row in reversed(rows)]


def obtener(connection: sqlite3.Connection, notificacion_id: int) -> Notificacion | None:
    """Busca un aviso por su id."""
    row = connection.execute(
        f"SELECT {_COLUMNS} FROM notificacion WHERE id = ?", (notificacion_id,)
    ).fetchone()
    return _to_notificacion(row) if row else None


def marcar(connection: sqlite3.Connection, notificacion_id: int, leida: bool) -> None:
    """Marca un aviso como leído o sin leer."""
    connection.execute("UPDATE notificacion SET leida = ? WHERE id = ?", (leida, notificacion_id))
    connection.commit()


def eliminar(connection: sqlite3.Connection, notificacion_id: int) -> None:
    """Borra un aviso."""
    connection.execute("DELETE FROM notificacion WHERE id = ?", (notificacion_id,))
    connection.commit()


def vaciar(connection: sqlite3.Connection) -> None:
    """Borra todos los avisos."""
    connection.execute("DELETE FROM notificacion")
    connection.commit()
