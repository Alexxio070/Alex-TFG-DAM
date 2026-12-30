"""WebSocket por el que el móvil recibe los avisos. Exige sesión: la protección se añade en `main.py`."""

import asyncio
import sqlite3
from typing import Annotated

from fastapi import APIRouter, Depends, Header, Query, WebSocket, WebSocketDisconnect
from fastapi.concurrency import run_in_threadpool

from sysmote.api.deps import get_connection
from sysmote.api.websockets import CIERRE_SIN_SESION, hasta_que_una_termine, vigilar_sesion
from sysmote.services import notificacion_service
from sysmote.services.auth_error import AuthError

INTERVALO_SEGUNDOS = 1
# Cada comprobación escribe en la base de datos, y esta conexión puede durar días.
REVISION_SESION_SEGUNDOS = 30

router = APIRouter()


async def _enviar_novedades(
    websocket: WebSocket, connection: sqlite3.Connection, desde: int | None
) -> None:
    """Envía los avisos pendientes, aunque no haya ninguno, y después los nuevos."""
    # Se consulta la base de datos porque también escriben en ella otros procesos (`fin_accion`).
    novedades = await run_in_threadpool(notificacion_service.pendientes, connection, desde)
    await websocket.send_text(novedades.model_dump_json())
    while True:
        await asyncio.sleep(INTERVALO_SEGUNDOS)
        novedades = await run_in_threadpool(
            notificacion_service.novedades, connection, novedades.ultimo
        )
        if novedades.notificaciones:
            await websocket.send_text(novedades.model_dump_json())


async def _esperar_desconexion(websocket: WebSocket) -> None:
    """Descarta lo que envíe la app, que aquí solo escucha."""
    while (mensaje := await websocket.receive())["type"] != "websocket.disconnect":
        pass
    raise WebSocketDisconnect(mensaje["code"])


@router.websocket("/ws/events")
async def ws_events(
    websocket: WebSocket,
    desde: Annotated[int | None, Query(ge=0)] = None,
    authorization: str | None = Header(default=None),
    connection: sqlite3.Connection = Depends(get_connection),
    # Otra conexión: la sesión se comprueba a la vez que se buscan avisos.
    connection_sesion: sqlite3.Connection = Depends(get_connection, use_cache=False),
) -> None:
    """Envía los avisos posteriores a `desde`, el último que recibió el móvil, y sigue en vivo.

    Sin `desde` solo se envían los que lleguen a partir de ahora.
    """
    await websocket.accept()
    try:
        await hasta_que_una_termine(
            _enviar_novedades(websocket, connection, desde),
            _esperar_desconexion(websocket),
            vigilar_sesion(authorization, connection_sesion, REVISION_SESION_SEGUNDOS),
        )
    except WebSocketDisconnect:
        pass
    except AuthError as error:
        await websocket.close(CIERRE_SIN_SESION, error.codigo)
