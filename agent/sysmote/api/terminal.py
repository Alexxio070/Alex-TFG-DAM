"""Rutas de la terminal remota. Exigen sesión: la protección se añade en `main.py`."""

import sqlite3

from fastapi import APIRouter, Depends, Header, Response, WebSocket, WebSocketDisconnect
from fastapi.concurrency import run_in_threadpool
from pydantic import ValidationError

from sysmote.api.deps import get_connection
from sysmote.api.websockets import CIERRE_SIN_SESION, hasta_que_una_termine, vigilar_sesion
from sysmote.models.terminal import NuevaTerminal, Tamano
from sysmote.repositories.tmux_enganche import Enganche, SesionTerminada
from sysmote.services import terminal_service
from sysmote.services.auth_error import AuthError

REVISION_SESION_SEGUNDOS = 5
CIERRE_TERMINAL_CERRADA = 4000
CIERRE_MENSAJE_INVALIDO = 1008
CIERRE_REENGANCHAR = 1012

router = APIRouter()


@router.post("/terminales", status_code=201)
def post_terminal(datos: NuevaTerminal) -> dict:
    """Abre una sesión de terminal en el PC, con el shell del usuario."""
    return terminal_service.crear(datos)


@router.get("/terminales")
def get_terminales() -> dict:
    """Lista las sesiones abiertas, para que la app restaure sus pestañas."""
    return {"terminales": terminal_service.listar()}


@router.delete("/terminales/{terminal_id}", status_code=204)
def delete_terminal(terminal_id: str) -> Response:
    """Cierra la sesión y su ventana en el PC."""
    terminal_service.cerrar(terminal_id)
    return Response(status_code=204)


async def _enviar_salida(websocket: WebSocket, enganche: Enganche) -> None:
    async for datos in enganche.salida():
        await websocket.send_bytes(datos)


async def _recibir(websocket: WebSocket, enganche: Enganche) -> None:
    while True:
        mensaje = await websocket.receive()
        if mensaje["type"] == "websocket.disconnect":
            raise WebSocketDisconnect(mensaje["code"])
        if mensaje.get("bytes") is not None:
            await enganche.teclear(mensaje["bytes"])
        else:
            tamano = Tamano.model_validate_json(mensaje["text"])
            await enganche.redimensionar(tamano.columnas, tamano.filas)


@router.websocket("/ws/terminal/{terminal_id}")
async def ws_terminal(
    websocket: WebSocket,
    terminal_id: str,
    authorization: str | None = Header(default=None),
    connection: sqlite3.Connection = Depends(get_connection),
) -> None:
    """Engancha la app a una sesión: repite su historial y sigue en vivo.

    La app envía primero su tamaño en un mensaje de texto. Después, los mensajes binarios son lo
    que se teclea y los de texto, cambios de tamaño. Al desconectar, la sesión sigue en el PC.
    """
    await run_in_threadpool(terminal_service.exigir, terminal_id)
    await websocket.accept()
    enganche = None
    try:
        tamano = Tamano.model_validate_json(await websocket.receive_text())
        enganche = await Enganche.abrir(terminal_id, tamano.columnas, tamano.filas)
        await hasta_que_una_termine(
            _enviar_salida(websocket, enganche),
            _recibir(websocket, enganche),
            vigilar_sesion(authorization, connection, REVISION_SESION_SEGUNDOS),
        )
    except WebSocketDisconnect:
        pass
    except (ValidationError, KeyError):
        await websocket.close(CIERRE_MENSAJE_INVALIDO, "mensaje_invalido")
    except AuthError as error:
        await websocket.close(CIERRE_SIN_SESION, error.codigo)
    except SesionTerminada:
        if await run_in_threadpool(terminal_service.existe, terminal_id):
            await websocket.close(CIERRE_REENGANCHAR, "reenganchar")
        else:
            await websocket.close(CIERRE_TERMINAL_CERRADA, "terminal_cerrada")
    finally:
        if enganche is not None:
            await enganche.soltar()
