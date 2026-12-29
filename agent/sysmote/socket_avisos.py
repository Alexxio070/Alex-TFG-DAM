"""Socket Unix por el que `sysmote notify` entrega sus avisos al agente.

Solo lo puede usar el usuario del agente: el archivo es 0600 y está en su carpeta de datos (0700).
El cliente envía el mensaje, cierra la escritura y recibe `ok` o el motivo del rechazo.
"""

import asyncio
import logging
import os
import socket
from contextlib import closing

from sysmote import database, rutas
from sysmote.services import notificacion_service
from sysmote.services.notificacion_error import NotificacionError

ACEPTADO = "ok"
ESPERA_MENSAJE_SEGUNDOS = 2
ESPERA_RESPUESTA_SEGUNDOS = 10

logger = logging.getLogger(__name__)


def enviar(mensaje: str) -> str:
    """Entrega el mensaje al agente en marcha y devuelve su respuesta.

    Raises:
        OSError: si el agente no está en marcha o no contesta.
    """
    with socket.socket(socket.AF_UNIX) as cliente:
        cliente.settimeout(ESPERA_RESPUESTA_SEGUNDOS)
        cliente.connect(str(rutas.SOCKET_PATH))
        cliente.sendall(mensaje.encode(errors="replace"))
        cliente.shutdown(socket.SHUT_WR)
        with cliente.makefile(encoding="utf-8") as respuesta:
            return respuesta.read()


def _guardar(mensaje: str) -> str:
    with closing(database.connect()) as connection:
        try:
            notificacion_service.crear_manual(connection, mensaje)
        except NotificacionError as error:
            return error.mensaje
    return ACEPTADO


async def _atender(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        datos = await asyncio.wait_for(reader.read(), ESPERA_MENSAJE_SEGUNDOS)
        respuesta = await asyncio.to_thread(_guardar, datos.decode(errors="replace"))
        writer.write(respuesta.encode())
        await writer.drain()
    except Exception as error:  # noqa: BLE001
        # Un aviso que falla no debe impedir los siguientes.
        logger.warning("No se ha podido guardar un aviso: %s", error)
    finally:
        writer.close()


def _en_uso() -> bool:
    with socket.socket(socket.AF_UNIX) as prueba:
        try:
            prueba.connect(str(rutas.SOCKET_PATH))
        except (FileNotFoundError, ConnectionRefusedError):
            return False
    return True


async def servir() -> None:
    """Atiende los avisos hasta que se cancela.

    Raises:
        RuntimeError: si ya los atiende otro agente.
    """
    if _en_uso():
        raise RuntimeError("otro agente ya atiende los avisos")
    rutas.SOCKET_PATH.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Sustituye el archivo que haya dejado un agente que no se cerró bien.
    servidor = await asyncio.start_unix_server(_atender, rutas.SOCKET_PATH)
    os.chmod(rutas.SOCKET_PATH, 0o600)
    try:
        async with servidor:
            await servidor.serve_forever()
    finally:
        rutas.SOCKET_PATH.unlink(missing_ok=True)
