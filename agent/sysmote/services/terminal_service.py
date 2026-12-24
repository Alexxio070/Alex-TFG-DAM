"""Terminal remota: decide cuándo se abre, se lista y se cierra una sesión.

La sesión es del PC, no de la conexión del móvil: sigue en marcha aunque la app se cierre o el
agente se reinicie. Nada de lo que se teclea se guarda ni se registra.
"""

import secrets

from sysmote.models.terminal import NuevaTerminal, Terminal
from sysmote.repositories import tmux_repository
from sysmote.repositories.terminal_error import TerminalError
from sysmote.services import ventana_service

MAXIMO_TERMINALES = 6
"""El mismo límite que las pestañas de la app."""


def nuevo_id() -> str:
    """Devuelve un identificador para otra sesión, si cabe."""
    if len(tmux_repository.listar()) >= MAXIMO_TERMINALES:
        raise TerminalError(
            "demasiadas_terminales", f"Ya hay {MAXIMO_TERMINALES} terminales abiertas en el PC"
        )
    return secrets.token_hex(4)


def crear(datos: NuevaTerminal) -> dict:
    """Abre una sesión, con su comando inicial y su ventana en el PC si se piden.

    Returns:
        El `id` de la sesión y `ventana`: si se ha lanzado la ventana. Que no se pueda abrir no
        impide usar la terminal desde el móvil.
    """
    terminal_id = nuevo_id()
    tmux_repository.crear(terminal_id)
    if datos.comando is not None:
        tmux_repository.escribir_comando(terminal_id, datos.comando)
    ventana = datos.ventana and ventana_service.abrir(terminal_id)
    return {"id": terminal_id, "ventana": ventana}


def listar() -> list[Terminal]:
    """Devuelve las sesiones abiertas por el agente, de la más antigua a la más nueva."""
    return tmux_repository.listar()


def existe(terminal_id: str) -> bool:
    """Indica si la sesión sigue abierta."""
    return any(terminal.id == terminal_id for terminal in tmux_repository.listar())


def exigir(terminal_id: str) -> None:
    """Lanza `terminal_desconocida` si la sesión no existe o ya se ha cerrado."""
    if not existe(terminal_id):
        raise TerminalError("terminal_desconocida", "Esa terminal ya no está abierta en el PC")


def cerrar(terminal_id: str) -> None:
    """Cierra la sesión, lo que se ejecute en ella y su ventana en el PC."""
    exigir(terminal_id)
    tmux_repository.cerrar(terminal_id)


def cerrar_todas() -> None:
    """Cierra todas las sesiones abiertas por el agente y lo que se ejecute en ellas."""
    tmux_repository.cerrar_todas()
