"""Lo que comparten los WebSocket: vigilar la sesión del usuario y ejecutar varias tareas a la vez."""

import asyncio
import sqlite3

from fastapi.concurrency import run_in_threadpool

from sysmote.api.deps import requiere_sesion

CIERRE_SIN_SESION = 4001


async def vigilar_sesion(
    authorization: str | None, connection: sqlite3.Connection, intervalo_segundos: float
) -> None:
    """Falla en cuanto la sesión del usuario se revoca o caduca con el WebSocket abierto."""
    while True:
        await asyncio.sleep(intervalo_segundos)
        await run_in_threadpool(requiere_sesion, authorization, connection)


async def hasta_que_una_termine(*corrutinas) -> None:
    """Ejecuta las corrutinas a la vez; cuando una falla, para las demás y lanza su error."""
    tareas = [asyncio.create_task(corrutina) for corrutina in corrutinas]
    try:
        terminadas, _ = await asyncio.wait(tareas, return_when=asyncio.FIRST_COMPLETED)
        for tarea in terminadas:
            tarea.result()
    finally:
        for tarea in tareas:
            tarea.cancel()
        await asyncio.gather(*tareas, return_exceptions=True)
