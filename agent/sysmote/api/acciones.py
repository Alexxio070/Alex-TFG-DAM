"""Rutas de las acciones rápidas. Exigen sesión: la protección se añade en `main.py`."""

import sqlite3
from typing import Literal

from fastapi import APIRouter, Depends, Response

from sysmote.api.deps import get_connection, requiere_sesion
from sysmote.models.accion import (
    Accion,
    DatosAccion,
    DatosGrupo,
    EjecucionConSalida,
    Grupo,
    NuevaEjecucion,
    Orden,
)
from sysmote.models.auth import Sesion
from sysmote.services import cuadricula_service, ejecucion_service

router = APIRouter()


@router.get("/grupos")
def get_grupos(connection: sqlite3.Connection = Depends(get_connection)) -> dict:
    """Lista las carpetas en el orden de la cuadrícula."""
    return {"grupos": cuadricula_service.listar_grupos(connection)}


@router.post("/grupos", status_code=201)
def post_grupo(
    datos: DatosGrupo,
    sesion: Sesion = Depends(requiere_sesion),
    connection: sqlite3.Connection = Depends(get_connection),
) -> Grupo:
    """Crea una carpeta vacía; las acciones se meten en ella con `PUT /orden`."""
    return cuadricula_service.crear_grupo(connection, sesion.usuario_id, datos)


@router.put("/grupos/{grupo_id}")
def put_grupo(
    grupo_id: int, datos: DatosGrupo, connection: sqlite3.Connection = Depends(get_connection)
) -> Grupo:
    """Cambia el nombre y el color de una carpeta."""
    return cuadricula_service.editar_grupo(connection, grupo_id, datos)


@router.delete("/grupos/{grupo_id}", status_code=204)
def delete_grupo(
    grupo_id: int,
    modo: Literal["mover", "borrar"],
    connection: sqlite3.Connection = Depends(get_connection),
) -> Response:
    """Borra una carpeta y, según `modo`, deja sueltas sus acciones o las borra también."""
    cuadricula_service.eliminar_grupo(connection, grupo_id, mover=modo == "mover")
    return Response(status_code=204)


@router.get("/acciones")
def get_acciones(connection: sqlite3.Connection = Depends(get_connection)) -> dict:
    """Lista todas las acciones, sueltas y en carpetas."""
    return {"acciones": cuadricula_service.listar_acciones(connection)}


@router.post("/acciones", status_code=201)
def post_accion(
    datos: DatosAccion,
    sesion: Sesion = Depends(requiere_sesion),
    connection: sqlite3.Connection = Depends(get_connection),
) -> Accion:
    """Crea una acción suelta al final de la cuadrícula."""
    return cuadricula_service.crear_accion(connection, sesion.usuario_id, datos)


@router.put("/acciones/{accion_id}")
def put_accion(
    accion_id: int, datos: DatosAccion, connection: sqlite3.Connection = Depends(get_connection)
) -> Accion:
    """Cambia los datos de una acción, pero no su sitio."""
    return cuadricula_service.editar_accion(connection, accion_id, datos)


@router.delete("/acciones/{accion_id}", status_code=204)
def delete_accion(
    accion_id: int, connection: sqlite3.Connection = Depends(get_connection)
) -> Response:
    """Borra una acción y su historial."""
    cuadricula_service.eliminar_accion(connection, accion_id)
    return Response(status_code=204)


@router.put("/orden", status_code=204)
def put_orden(orden: Orden, connection: sqlite3.Connection = Depends(get_connection)) -> Response:
    """Guarda la cuadrícula completa: el orden y el contenido de cada carpeta."""
    cuadricula_service.ordenar(connection, orden.elementos)
    return Response(status_code=204)


@router.post("/acciones/{accion_id}/ejecutar", status_code=201)
def post_ejecutar(
    accion_id: int, datos: NuevaEjecucion, connection: sqlite3.Connection = Depends(get_connection)
) -> dict:
    """Abre una terminal con el comando de la acción."""
    return ejecucion_service.ejecutar(connection, accion_id, datos.ventana)


@router.get("/ejecuciones")
def get_ejecuciones(
    accion: int | None = None, connection: sqlite3.Connection = Depends(get_connection)
) -> dict:
    """Lista las últimas ejecuciones, de una acción o de todas, sin su salida."""
    return {"ejecuciones": ejecucion_service.listar(connection, accion)}


@router.get("/ejecuciones/{ejecucion_id}")
def get_ejecucion(
    ejecucion_id: int, connection: sqlite3.Connection = Depends(get_connection)
) -> EjecucionConSalida:
    """Devuelve una ejecución con el final de su salida."""
    return ejecucion_service.obtener(connection, ejecucion_id)


@router.delete("/ejecuciones/{ejecucion_id}", status_code=204)
def delete_ejecucion(
    ejecucion_id: int, connection: sqlite3.Connection = Depends(get_connection)
) -> Response:
    """Borra una ejecución del historial."""
    ejecucion_service.eliminar(connection, ejecucion_id)
    return Response(status_code=204)


@router.delete("/ejecuciones", status_code=204)
def delete_ejecuciones(
    accion: int | None = None, connection: sqlite3.Connection = Depends(get_connection)
) -> Response:
    """Borra el historial de una acción o de todas."""
    ejecucion_service.vaciar(connection, accion)
    return Response(status_code=204)
