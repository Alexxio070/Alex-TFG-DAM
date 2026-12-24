"""Ejecutar una acción rápida y llevar su historial.

Ejecutarla es abrir una terminal con su comando. Al terminar, tmux lanza `sysmote.fin_accion` en
otro proceso, así que el final queda apuntado aunque el agente se haya reiniciado mientras tanto.
"""

import sqlite3
import sys
from datetime import UTC, datetime, timedelta

from sysmote.models.accion import Ejecucion, EjecucionConSalida
from sysmote.repositories import ejecucion_repository, tmux_repository
from sysmote.repositories.terminal_error import TerminalError
from sysmote.services import cuadricula_service, terminal_service, ventana_service
from sysmote.services.accion_error import AccionError

MAXIMO_SALIDA = 2000
"""Caracteres que se guardan del final de la salida."""

MARGEN_APERTURA = timedelta(seconds=5)
"""Tiempo desde el inicio en el que la terminal puede no estar abierta todavía."""

_CODIGO_CTRL_C = 130


def ejecutar(connection: sqlite3.Connection, accion_id: int, ventana: bool) -> dict:
    """Abre una terminal con el comando de la acción y apunta la ejecución en el historial.

    Returns:
        El `id` de la ejecución, el de su `terminal` y `ventana`: si se ha lanzado la del PC.
    """
    accion = cuadricula_service.exigir_accion(connection, accion_id)
    with terminal_service.reservar_id() as terminal_id:
        # Se apunta antes de abrirla: un comando instantáneo puede terminar enseguida.
        ejecucion_id = ejecucion_repository.crear(connection, accion, terminal_id)
        al_terminar = [sys.executable, "-m", "sysmote.fin_accion", terminal_id]
        try:
            tmux_repository.crear_con_comando(terminal_id, accion.comando, al_terminar)
        except TerminalError:
            ejecucion_repository.eliminar(connection, ejecucion_id)
            tmux_repository.cerrar(terminal_id)
            raise
    abierta = ventana and ventana_service.abrir(terminal_id)
    return {"id": ejecucion_id, "terminal": terminal_id, "ventana": abierta}


def terminar(connection: sqlite3.Connection, terminal_id: str) -> None:
    """Apunta el resultado y cierra la terminal, salvo que haya fallado: así se puede leer el error."""
    codigo, salida = tmux_repository.resultado(terminal_id)
    estado = {0: "correcta", _CODIGO_CTRL_C: "cancelada"}.get(codigo, "error")
    ejecucion_repository.terminar(connection, terminal_id, estado, codigo, salida[-MAXIMO_SALIDA:])
    if estado != "error":
        tmux_repository.cerrar(terminal_id)


def _marcar_interrumpidas(connection: sqlite3.Connection) -> None:
    """Pone al día las que perdieron su terminal: tmux no avisa si se cierra o se apaga el PC."""
    limite = (datetime.now(UTC) - MARGEN_APERTURA).isoformat()
    for terminal_id in ejecucion_repository.terminales_en_curso(connection, limite):
        if not terminal_service.existe(terminal_id):
            ejecucion_repository.interrumpir(connection, terminal_id)


def listar(connection: sqlite3.Connection, accion_id: int | None) -> list[Ejecucion]:
    """Devuelve el historial, de una acción o de todas, con lo más reciente primero."""
    _marcar_interrumpidas(connection)
    return ejecucion_repository.listar(connection, accion_id)


def obtener(connection: sqlite3.Connection, ejecucion_id: int) -> EjecucionConSalida:
    """Devuelve una ejecución con su salida."""
    _marcar_interrumpidas(connection)
    ejecucion = ejecucion_repository.obtener(connection, ejecucion_id)
    if ejecucion is None:
        raise AccionError("ejecucion_desconocida", "Esa ejecución ya no está en el historial")
    return ejecucion


def eliminar(connection: sqlite3.Connection, ejecucion_id: int) -> None:
    """Borra una ejecución del historial."""
    obtener(connection, ejecucion_id)
    ejecucion_repository.eliminar(connection, ejecucion_id)


def vaciar(connection: sqlite3.Connection, accion_id: int | None) -> None:
    """Borra el historial de una acción o de todas."""
    ejecucion_repository.vaciar(connection, accion_id)
