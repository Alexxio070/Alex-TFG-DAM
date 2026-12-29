"""Rutas del historial de notificaciones. Exigen sesión: la protección se añade en `main.py`."""

import sqlite3
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Response

from sysmote.api.deps import get_connection
from sysmote.models.notificacion import CambioNotificacion, FiltroNotificaciones, Notificacion
from sysmote.services import notificacion_service

router = APIRouter()


@router.get("/notificaciones")
def get_notificaciones(
    filtro: Annotated[FiltroNotificaciones, Query()],
    connection: sqlite3.Connection = Depends(get_connection),
) -> dict:
    """Lista los últimos avisos que cumplen todos los filtros recibidos."""
    return {"notificaciones": notificacion_service.listar(connection, filtro)}


@router.patch("/notificaciones/{notificacion_id}")
def patch_notificacion(
    notificacion_id: int,
    cambio: CambioNotificacion,
    connection: sqlite3.Connection = Depends(get_connection),
) -> Notificacion:
    """Marca un aviso como leído o sin leer."""
    return notificacion_service.marcar(connection, notificacion_id, cambio.leida)


@router.delete("/notificaciones/{notificacion_id}", status_code=204)
def delete_notificacion(
    notificacion_id: int, connection: sqlite3.Connection = Depends(get_connection)
) -> Response:
    """Borra un aviso."""
    notificacion_service.eliminar(connection, notificacion_id)
    return Response(status_code=204)


@router.delete("/notificaciones", status_code=204)
def delete_notificaciones(connection: sqlite3.Connection = Depends(get_connection)) -> Response:
    """Borra todos los avisos."""
    notificacion_service.vaciar(connection)
    return Response(status_code=204)
