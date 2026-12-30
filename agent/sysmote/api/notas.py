"""Rutas de las notas. Exigen sesión: la protección se añade en `main.py`."""

import sqlite3

from fastapi import APIRouter, Depends, Response

from sysmote.api.deps import get_connection, requiere_sesion
from sysmote.models.auth import Sesion
from sysmote.models.nota import DatosNota, Nota
from sysmote.services import nota_service

router = APIRouter()


@router.get("/notas")
def get_notas(
    q: str | None = None, connection: sqlite3.Connection = Depends(get_connection)
) -> dict:
    """Lista las notas que contienen `q`, o todas."""
    return {"notas": nota_service.listar(connection, q)}


@router.post("/notas", status_code=201)
def post_nota(
    datos: DatosNota,
    sesion: Sesion = Depends(requiere_sesion),
    connection: sqlite3.Connection = Depends(get_connection),
) -> Nota:
    """Crea una nota desde el móvil."""
    return nota_service.crear(connection, sesion.usuario_id, datos, "movil")


@router.put("/notas/{nota_id}")
def put_nota(
    nota_id: int, datos: DatosNota, connection: sqlite3.Connection = Depends(get_connection)
) -> Nota:
    """Cambia el contenido de una nota."""
    return nota_service.editar(connection, nota_id, datos)


@router.delete("/notas/{nota_id}", status_code=204)
def delete_nota(nota_id: int, connection: sqlite3.Connection = Depends(get_connection)) -> Response:
    """Borra una nota."""
    nota_service.eliminar(connection, nota_id)
    return Response(status_code=204)
