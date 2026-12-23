"""Ventana opcional en el PC, conectada a la misma sesión que ve el móvil.

Cada ventana es una unidad temporal de systemd: así usa las variables de la sesión gráfica actual
aunque el agente arrancara antes que ella, y al cerrarse ejecuta `sysmote.cierre_ventana`.
"""

import os
import shutil
import socket
import subprocess
import sys

from sysmote.repositories import tmux_repository

# Cómo ejecuta un comando cada terminal, quedándose en marcha hasta que se cierra su ventana.
# Solo se ha probado kitty; las demás siguen su documentación.
EMULADORES = {
    "kitty": ("-o", "confirm_os_window_close=0"),
    "konsole": ("--nofork", "-e"),
    "alacritty": ("-e",),
    "foot": (),
    "gnome-terminal": ("--wait", "--"),
}


def _emulador() -> str | None:
    """Devuelve la terminal de `$TERMINAL` si se sabe lanzar, o la primera instalada."""
    preferido = os.path.basename(os.environ.get("TERMINAL", ""))
    candidatos = [preferido] if preferido in EMULADORES else []
    return next((e for e in [*candidatos, *EMULADORES] if shutil.which(e)), None)


def abrir(terminal_id: str) -> bool:
    """Abre una ventana conectada a la sesión. Devuelve `False` si no se ha podido lanzar."""
    emulador = _emulador()
    if emulador is None:
        return False
    # Sin influir en el tamaño: manda el móvil y, al salir, la ventana recupera el suyo.
    engancharse = tmux_repository.orden_tmux(
        "attach-session", "-f", "ignore-size", "-t", f"={terminal_id}"
    )
    al_cerrarse = f'ExecStopPost="{sys.executable}" -m sysmote.cierre_ventana {terminal_id}'
    orden = [
        *("systemd-run", "--user", "--quiet", "--collect"),
        *("--description=Ventana de Sysmote", "-p", al_cerrarse),
        *(emulador, *EMULADORES[emulador], *engancharse),
    ]
    return subprocess.run(orden, stdin=subprocess.DEVNULL, check=False).returncode == 0


def hay_escritorio() -> bool:
    """Indica si la sesión gráfica responde: el archivo de su socket puede quedar tras una caída."""
    if wayland := os.environ.get("WAYLAND_DISPLAY"):
        ruta = os.path.join(os.environ["XDG_RUNTIME_DIR"], wayland)
    else:
        pantalla = os.environ.get("DISPLAY", "").removeprefix(":").split(".")[0]
        ruta = f"/tmp/.X11-unix/X{pantalla}"
    with socket.socket(socket.AF_UNIX) as conexion:
        return conexion.connect_ex(ruta) == 0
