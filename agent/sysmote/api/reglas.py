"""Rutas de las reglas de alerta. Exigen sesión: la protección se añade en `main.py`."""

import sqlite3

from fastapi import APIRouter, Depends, Response

from sysmote.api.deps import get_connection, requiere_sesion
from sysmote.models.auth import Sesion
from sysmote.models.regla import DatosRegla, Regla
from sysmote.services import regla_service

router = APIRouter()


@router.get("/reglas")
def get_reglas(connection: sqlite3.Connection = Depends(get_connection)) -> dict:
    """Lista todas las reglas, activas o no."""
    return {"reglas": regla_service.listar(connection)}


@router.post("/reglas", status_code=201)
def post_regla(
    datos: DatosRegla,
    sesion: Sesion = Depends(requiere_sesion),
    connection: sqlite3.Connection = Depends(get_connection),
) -> Regla:
    """Crea una regla."""
    return regla_service.crear(connection, sesion.usuario_id, datos)


@router.put("/reglas/{regla_id}")
def put_regla(
    regla_id: int, datos: DatosRegla, connection: sqlite3.Connection = Depends(get_connection)
) -> Regla:
    """Sustituye los datos de una regla; también sirve para activarla o desactivarla."""
    return regla_service.editar(connection, regla_id, datos)


@router.delete("/reglas/{regla_id}", status_code=204)
def delete_regla(
    regla_id: int, connection: sqlite3.Connection = Depends(get_connection)
) -> Response:
    """Borra una regla; sus avisos siguen en el historial."""
    regla_service.eliminar(connection, regla_id)
    return Response(status_code=204)
