"""Datos de emparejamiento que muestra la TUI: dirección, identificador iroh, URI y código QR."""

import socket
from urllib.parse import urlencode

import qrcode

from sysmote import rutas
from sysmote.iroh_tunnel import load_or_create_secret_key

PUERTO_HTTPS = 8443
_BLOQUES = {(True, True): "█", (True, False): "▀", (False, True): "▄", (False, False): " "}


def ip_lan() -> str | None:
    """Devuelve la IP del PC en la red local, o `None` si no hay red.

    Conectar un socket UDP no envía ningún paquete: solo sirve para que el sistema elija la
    interfaz de salida y así saber la IP local.
    """
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as conexion:
        try:
            conexion.connect(("10.254.254.254", 1))
            return conexion.getsockname()[0]
        except OSError:
            return None


def direccion_lan() -> str:
    """Devuelve `ip:8443` con la IP del PC en la red local, o `127.0.0.1` si no hay red."""
    return f"{ip_lan() or '127.0.0.1'}:{PUERTO_HTTPS}"


def identificador_iroh() -> str:
    """Devuelve el identificador iroh del agente, creando su clave si todavía no existe."""
    return str(load_or_create_secret_key(rutas.IROH_KEY_PATH).public())


def uri_emparejamiento(
    direccion: str, huella: str, codigo: str | None = None, iroh: str | None = None
) -> str:
    """Construye el URI del QR (contrato, §6): `sysmote://emparejar?v=1&dir=…&huella=…[&iroh=…][&codigo=…]`.

    Sin `codigo` es el QR de volver a emparejar.
    """
    parametros = {"v": 1, "dir": direccion, "huella": huella}
    if iroh:
        parametros["iroh"] = iroh
    if codigo:
        parametros["codigo"] = codigo
    return "sysmote://emparejar?" + urlencode(parametros, safe=":")


def qr_texto(contenido: str) -> str:
    """Dibuja el QR de `contenido` con caracteres de bloque para mostrarlo en la terminal.

    Cada carácter representa dos módulos del QR, uno encima del otro (`▀`, `▄`, `█` o espacio).
    """
    qr = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_L, border=2)
    qr.add_data(contenido)
    qr.make(fit=True)
    matriz = qr.get_matrix()
    if len(matriz) % 2:
        matriz.append([False] * len(matriz[0]))
    filas = zip(matriz[::2], matriz[1::2])
    return "\n".join(
        "".join(_BLOQUES[par] for par in zip(arriba, abajo)) for arriba, abajo in filas
    )
