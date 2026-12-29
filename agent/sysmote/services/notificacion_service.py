"""Crear avisos y gestionar su historial."""

import sqlite3

from sysmote.models.notificacion import FiltroNotificaciones, Notificacion, Novedades
from sysmote.models.regla import Regla
from sysmote.repositories import notificacion_repository, usuario_repository
from sysmote.services.notificacion_error import NotificacionError

MAXIMO_MENSAJE = 1000
TITULO_MANUAL = "Aviso del PC"


def crear_manual(connection: sqlite3.Connection, mensaje: str) -> None:
    """Guarda el aviso de `sysmote notify`."""
    mensaje = mensaje.strip()
    if not mensaje:
        raise NotificacionError("mensaje_invalido", "El mensaje está vacío")
    if len(mensaje) > MAXIMO_MENSAJE:
        raise NotificacionError(
            "mensaje_invalido", f"El mensaje no puede pasar de {MAXIMO_MENSAJE} caracteres"
        )
    cuenta = usuario_repository.obtener_primero(connection)
    if cuenta is None:
        raise NotificacionError("sin_cuenta", "El agente aún no tiene cuenta: regístrala en la app")
    notificacion_repository.crear(connection, cuenta.id, "manual", TITULO_MANUAL, mensaje)


def crear_de_regla(connection: sqlite3.Connection, regla: Regla, mensaje: str) -> None:
    """Guarda el aviso de una regla de alerta, con su nombre como título."""
    cuenta = usuario_repository.obtener_primero(connection)
    notificacion_repository.crear(connection, cuenta.id, "regla", regla.nombre, mensaje, regla.id)


def crear_de_ejecucion(
    connection: sqlite3.Connection, ejecucion_id: int, accion: str, mensaje: str
) -> None:
    """Guarda el aviso de una acción rápida que ha terminado, con su nombre como título."""
    cuenta = usuario_repository.obtener_primero(connection)
    notificacion_repository.crear(
        connection, cuenta.id, "accion", accion, mensaje, ejecucion_id=ejecucion_id
    )


def novedades(connection: sqlite3.Connection, desde: int) -> Novedades:
    """Devuelve los avisos sin leer posteriores al `desde`."""
    ultimo = notificacion_repository.ultimo_id(connection)
    return Novedades(
        ultimo=ultimo,
        notificaciones=notificacion_repository.sin_leer_entre(connection, desde, ultimo),
    )


def pendientes(connection: sqlite3.Connection, desde: int | None) -> Novedades:
    """Devuelve lo que se perdió un móvil cuyo último aviso es `desde`; nada si es la primera vez."""
    ultimo = notificacion_repository.ultimo_id(connection)
    if desde is None:
        return Novedades(ultimo=ultimo, notificaciones=[])
    # Un id que este agente aún no ha usado viene de otra base de datos: todo es nuevo.
    return novedades(connection, desde if desde <= ultimo else 0)


def listar(connection: sqlite3.Connection, filtro: FiltroNotificaciones) -> list[Notificacion]:
    """Devuelve el historial que cumple el filtro, con lo más reciente primero."""
    return notificacion_repository.listar(connection, filtro)


def _exigir(connection: sqlite3.Connection, notificacion_id: int) -> Notificacion:
    notificacion = notificacion_repository.obtener(connection, notificacion_id)
    if notificacion is None:
        raise NotificacionError("notificacion_desconocida", "Ese aviso ya no está en el historial")
    return notificacion


def marcar(connection: sqlite3.Connection, notificacion_id: int, leida: bool) -> Notificacion:
    """Marca un aviso como leído o sin leer y lo devuelve."""
    _exigir(connection, notificacion_id)
    notificacion_repository.marcar(connection, notificacion_id, leida)
    return _exigir(connection, notificacion_id)


def eliminar(connection: sqlite3.Connection, notificacion_id: int) -> None:
    """Borra un aviso del historial."""
    _exigir(connection, notificacion_id)
    notificacion_repository.eliminar(connection, notificacion_id)


def vaciar(connection: sqlite3.Connection) -> None:
    """Borra todo el historial."""
    notificacion_repository.vaciar(connection)
