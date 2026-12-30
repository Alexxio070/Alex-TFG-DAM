"""Lo que comparten los WebSocket: vigilar la sesión del usuario y ejecutar varias tareas a la vez."""

import asyncio
import sqlite3

import anyio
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
    """Ejecuta las corrutinas a la vez; cuando una termina, para las demás y lanza su error si falló.

    Con AnyIO, y no con `Task.cancel()`, para esperar a las consultas que siguen en su hilo: al
    volver se cierra la conexión a SQLite que usan, y cerrarla a media consulta tira el proceso.
    """

    async def ejecutar(corrutina) -> None:
        await corrutina
        grupo.cancel_scope.cancel()

    try:
        async with anyio.create_task_group() as grupo:
            for corrutina in corrutinas:
                grupo.start_soon(ejecutar, corrutina)
    except ExceptionGroup as errores:
        raise errores.exceptions[0] from None
