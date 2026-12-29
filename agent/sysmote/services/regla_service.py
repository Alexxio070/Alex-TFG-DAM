"""Gestión de las reglas de alerta. De comprobarlas se encarga `vigilancia_service`."""

import sqlite3

from sysmote.models.regla import DatosRegla, Regla
from sysmote.repositories import regla_repository
from sysmote.services.notificacion_error import NotificacionError


def _exigir(connection: sqlite3.Connection, regla_id: int) -> Regla:
    regla = regla_repository.obtener(connection, regla_id)
    if regla is None:
        raise NotificacionError("regla_desconocida", "Esa regla ya no existe")
    return regla


def listar(connection: sqlite3.Connection) -> list[Regla]:
    """Devuelve todas las reglas, activas o no."""
    return regla_repository.listar(connection)


def crear(connection: sqlite3.Connection, usuario_id: int, datos: DatosRegla) -> Regla:
    """Crea una regla y la devuelve."""
    return _exigir(connection, regla_repository.crear(connection, usuario_id, datos))


def editar(connection: sqlite3.Connection, regla_id: int, datos: DatosRegla) -> Regla:
    """Sustituye los datos de una regla y la devuelve."""
    _exigir(connection, regla_id)
    regla_repository.actualizar(connection, regla_id, datos)
    return _exigir(connection, regla_id)


def eliminar(connection: sqlite3.Connection, regla_id: int) -> None:
    """Borra una regla."""
    _exigir(connection, regla_id)
    regla_repository.eliminar(connection, regla_id)
