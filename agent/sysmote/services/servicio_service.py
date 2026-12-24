"""Servicio systemd de usuario que mantiene el agente en marcha sin la TUI (nunca root ni sudo)."""

import os
import shutil
import socket
import subprocess
import sys

from sysmote import rutas

NOMBRE = "sysmote.service"
PUERTO_INTERNO = 8444
TERMINALES = (
    "kitty",
    "konsole",
    "alacritty",
    "foot",
    "wezterm",
    "ghostty",
    "gnome-terminal",
    "kgx",
    "ptyxis",
    "xfce4-terminal",
    "xterm",
)

_UNIDAD = """\
[Unit]
Description=Agente de Sysmote

[Service]
ExecStart="{ejecutable}" serve
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
"""


class ServicioError(Exception):
    """No se ha podido gestionar el servicio; el mensaje se muestra al usuario."""


def _ejecutar(*orden: str) -> subprocess.CompletedProcess[str]:
    # stdin cerrado: ninguna orden puede quedarse esperando al teclado, que es de la TUI.
    try:
        return subprocess.run(
            orden, stdin=subprocess.DEVNULL, capture_output=True, text=True, check=False
        )
    except FileNotFoundError as error:
        raise ServicioError(f"No se encuentra «{orden[0]}»: hace falta systemd.") from error


def _exigir(*orden: str) -> None:
    resultado = _ejecutar(*orden)
    if resultado.returncode != 0:
        raise ServicioError(f"Falló «{' '.join(orden)}»: {resultado.stderr.strip()}")


def _systemctl(*argumentos: str) -> None:
    _exigir("systemctl", "--user", *argumentos)


def texto_unidad(ejecutable: str) -> str:
    """Devuelve el contenido de la unidad systemd que ejecuta `<ejecutable> serve`."""
    return _UNIDAD.format(ejecutable=ejecutable)


def _ruta_ejecutable() -> str:
    # El comando con el que se abrió la TUI: vale para pipx y para un entorno virtual sin PATH.
    ruta = shutil.which(sys.argv[0])
    if ruta is None:
        raise ServicioError("No se encuentra el comando «sysmote»: abre la TUI con él.")
    return os.path.abspath(ruta)


def instalado() -> bool:
    """Indica si la unidad del servicio está escrita en la carpeta de systemd del usuario."""
    return rutas.UNIDAD_PATH.exists()


def instalar() -> None:
    """Escribe la unidad, la activa para los próximos arranques y la pone en marcha."""
    unidad = texto_unidad(_ruta_ejecutable())
    rutas.UNIDAD_PATH.parent.mkdir(parents=True, exist_ok=True)
    rutas.UNIDAD_PATH.write_text(unidad, encoding="utf-8")
    _systemctl("daemon-reload")
    _systemctl("enable", "--now", NOMBRE)


def quitar() -> None:
    """Para el servicio, lo desactiva y borra su unidad. No borra la cuenta ni otros datos."""
    _systemctl("disable", "--now", NOMBRE)
    rutas.UNIDAD_PATH.unlink(missing_ok=True)
    _systemctl("daemon-reload")


def estado() -> dict[str, str]:
    """Devuelve lo que dice systemd: `activo` (`active`, `failed`…) y `arranque` (`enabled`…)."""
    return {
        "activo": _ejecutar("systemctl", "--user", "is-active", NOMBRE).stdout.strip(),
        "arranque": _ejecutar("systemctl", "--user", "is-enabled", NOMBRE).stdout.strip(),
    }


def linger_activo() -> bool:
    """Indica si los servicios del usuario arrancan con el PC, sin iniciar sesión."""
    orden = ("loginctl", "show-user", str(os.getuid()), "--property=Linger", "--value")
    return _ejecutar(*orden).stdout.strip() == "yes"


def resumen() -> dict:
    """Todo lo que la TUI muestra del servicio: `instalado`, `activo`, `arranque` y `linger`."""
    return {"instalado": instalado(), **estado(), "linger": linger_activo()}


def cambiar_linger(activar: bool) -> None:
    """Activa o desactiva el linger del usuario; para uno mismo no hace falta contraseña."""
    accion = "enable-linger" if activar else "disable-linger"
    _exigir("loginctl", "--no-ask-password", accion, str(os.getuid()))


def agente_en_marcha() -> bool:
    """Indica si ya hay un agente (el servicio u otra TUI) escuchando en el puerto interno."""
    with socket.socket() as conexion:
        conexion.settimeout(1)
        return conexion.connect_ex(("127.0.0.1", PUERTO_INTERNO)) == 0


def dependencias_que_faltan() -> list[str]:
    """Devuelve las dependencias del sistema sin instalar: `tmux` y una terminal gráfica."""
    faltan = [] if shutil.which("tmux") else ["tmux"]
    if not any(shutil.which(terminal) for terminal in TERMINALES):
        faltan.append("una terminal gráfica (kitty, Konsole…)")
    return faltan
