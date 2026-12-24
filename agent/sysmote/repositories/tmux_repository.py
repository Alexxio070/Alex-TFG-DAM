"""Sesiones de terminal sobre tmux: crearlas, listarlas y cerrarlas.

Usa un servidor de tmux propio (`-L sysmote`) y sin el `~/.tmux.conf` del usuario, así que nunca
ve ni toca las demás sesiones de tmux del PC. El enganche en vivo está en `tmux_enganche.py`.
"""

import contextlib
import os
import shlex
import subprocess
from datetime import datetime
from pathlib import Path

from sysmote.models.terminal import Terminal
from sysmote.repositories.terminal_error import TerminalError

SOCKET = "sysmote"
LINEAS_HISTORIAL = 10_000

# Sin prefijo ni barra de estado, la ventana del PC se comporta como una terminal normal; con el
# ratón activado, su rueda recorre el historial. Si es más grande que el móvil, lo que sobra queda
# vacío en vez de lleno de puntos (tmux sin `fill-character` lo ignora gracias a `-q`).
_OPCIONES = {
    "history-limit": str(LINEAS_HISTORIAL),
    "status": "off",
    "prefix": "None",
    "mouse": "on",
    "fill-character": " ",
}

# Pantalla e historial. Vale igual en sh, bash, zsh y fish.
_LIMPIAR_PANTALLA = r"printf '\033[H\033[2J\033[3J'"


def orden_tmux(*argumentos: str) -> list[str]:
    """Devuelve la orden completa de tmux contra el servidor propio del agente."""
    return ["tmux", "-L", SOCKET, "-f", "/dev/null", *argumentos]


def _ejecutar(orden: list[str]) -> subprocess.CompletedProcess[str]:
    try:
        return subprocess.run(
            orden, stdin=subprocess.DEVNULL, capture_output=True, text=True, check=False
        )
    except FileNotFoundError as error:
        raise TerminalError(
            "tmux_no_disponible", f"Falta «{orden[0]}» en el PC: hace falta para la terminal"
        ) from error


def _exigir(orden: list[str]) -> None:
    resultado = _ejecutar(orden)
    if resultado.returncode != 0:
        raise TerminalError(
            "terminal_fallida", f"tmux no pudo abrir la terminal: {resultado.stderr.strip()}"
        )


def _abrir(terminal_id: str, *programa: str) -> None:
    """Abre una sesión con ese programa en la carpeta personal del usuario.

    tmux arranca fuera del grupo de `sysmote.service` (`systemd-run --scope`): si no, systemd lo
    mataría con todas las sesiones al reiniciar el servicio.
    """
    opciones = [
        parte
        for nombre, valor in _OPCIONES.items()
        for parte in ("set-option", "-gq", nombre, valor, ";")
    ]
    _exigir(
        [
            *("systemd-run", "--user", "--scope", "--quiet", "--collect"),
            "--description=Terminal de Sysmote",
            *orden_tmux(*opciones, "new-session", "-d", "-s", terminal_id),
            *("-c", str(Path.home()), "-e", "COLORTERM=truecolor", *programa),
        ]
    )


def _shell() -> str:
    return os.environ.get("SHELL", "/bin/sh")


def crear(terminal_id: str) -> None:
    """Abre una sesión con el shell del usuario en modo login."""
    _abrir(terminal_id, _shell(), "-l")


def crear_con_comando(terminal_id: str, comando: str, al_terminar: list[str]) -> None:
    """Abre una sesión que solo ejecuta ese comando y, cuando acaba, lanza `al_terminar`.

    La sesión no se cierra sola: conserva la pantalla hasta que alguien la cierre. El shell carga
    la configuración del usuario, para que valgan sus alias, y después se limpia lo que haya
    mostrado al arrancar.
    """
    # `systemd-run` cambiaría los `$` del comando, así que la sesión se abre con un programa
    # cualquiera y es tmux quien lo sustituye por el comando.
    _abrir(terminal_id, "cat")
    panel = f"={terminal_id}:"
    # El salto de línea final evita que tmux tome un `;` al final del comando por suyo.
    orden = f"{_LIMPIAR_PANTALLA}\n{comando}\n"
    _exigir(
        orden_tmux(
            *("set-option", "-p", "-t", panel, "remain-on-exit", "on", ";"),
            *("set-option", "-p", "-q", "-t", panel, "remain-on-exit-format", "", ";"),
            *("set-hook", "-p", "-t", panel, "pane-died"),
            *(f"run-shell -b {shlex.quote(shlex.join(al_terminar))}", ";"),
            *("respawn-pane", "-k", "-t", panel, _shell(), "-l", "-i", "-c", orden),
        )
    )


def resultado(terminal_id: str) -> tuple[int, str]:
    """Devuelve el código de salida del comando que ha terminado y todo lo que mostró.

    Si lo mató una señal, el código es 128 más su número, como en el shell.
    """
    panel = f"={terminal_id}:"
    formato = "#{?pane_dead_signal,#{e|+:128,#{pane_dead_signal}},#{pane_dead_status}}"
    codigo = _ejecutar(orden_tmux("display-message", "-p", "-t", panel, formato)).stdout
    salida = _ejecutar(orden_tmux("capture-pane", "-p", "-J", "-S", "-", "-t", panel)).stdout
    return int(codigo), salida.lstrip("\n").rstrip()


def escribir_comando(terminal_id: str, comando: str) -> None:
    """Teclea el comando en el shell y pulsa Intro: al terminar, el shell sigue abierto."""
    destino = f"={terminal_id}:"
    _exigir(orden_tmux("send-keys", "-t", destino, "-l", "--", comando))
    _exigir(orden_tmux("send-keys", "-t", destino, "Enter"))


def listar() -> list[Terminal]:
    """Devuelve las sesiones abiertas, de la más antigua a la más nueva."""
    # Sin ninguna sesión no hay servidor de tmux y la orden falla: es una lista vacía.
    salida = _ejecutar(orden_tmux("list-sessions", "-F", "#{session_created} #{session_name}"))
    sesiones = [linea.split(" ", 1) for linea in salida.stdout.splitlines()]
    return [
        Terminal(id=nombre, creada=datetime.fromtimestamp(int(creada)).astimezone().isoformat())
        for creada, nombre in sorted(sesiones, key=lambda sesion: int(sesion[0]))
    ]


def cerrar(terminal_id: str) -> None:
    """Cierra la sesión y lo que se esté ejecutando en ella; si ya no existe, no hace nada."""
    _ejecutar(orden_tmux("kill-session", "-t", f"={terminal_id}"))


def cerrar_todas() -> None:
    """Cierra todas las sesiones; si no hay ninguna o falta tmux, no hace nada."""
    with contextlib.suppress(TerminalError):
        _ejecutar(orden_tmux("kill-server"))
