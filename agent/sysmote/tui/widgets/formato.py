"""Textos, fechas y colores que comparten las pantallas de la TUI."""

import re
from datetime import datetime

from textual.content import Content

from sysmote.tui.estilo import GRIS, TEMA

ETIQUETAS_SERVIDORES = {"https": "HTTPS (USB/LAN)", "interno": "HTTP interno", "iroh": "iroh"}
BIEN, AVISO, MAL = TEMA.success, TEMA.warning, TEMA.error
ANCHO_ETIQUETA = 9


def sin_control(texto: str) -> str:
    """Quita los caracteres de control, salvo el tabulador y el salto de línea.

    El texto llega del móvil: una secuencia de escape daría órdenes a la terminal del PC.
    """
    return re.sub(r"[^\t\n\x20-\x7e\xa0-\U0010ffff]", "", texto)


def una_linea(texto: str) -> str:
    """Junta en una sola las líneas de un texto, separadas por ` ⏎ `."""
    return sin_control(" ⏎ ".join(texto.splitlines()))


def hora_local(iso: str) -> str:
    """Convierte una fecha ISO 8601 (guardada en UTC) a `hh:mm:ss` en la hora local."""
    return datetime.fromisoformat(iso).astimezone().strftime("%H:%M:%S")


def dia_y_hora(iso: str) -> str:
    """Convierte una fecha ISO 8601 a `dd/mm hh:mm` en la hora local."""
    return datetime.fromisoformat(iso).astimezone().strftime("%d/%m %H:%M")


def hora_o_dia(iso: str) -> str:
    """Devuelve `hh:mm` si la fecha es de hoy y `dd/mm` si no; siempre ocupa 5 caracteres."""
    fecha = datetime.fromisoformat(iso).astimezone()
    es_hoy = fecha.date() == datetime.now().astimezone().date()
    return fecha.strftime("%H:%M" if es_hoy else "%d/%m")


def duracion(segundos: float) -> str:
    """Resume una duración en su unidad mayor: `5 s`, `12 min`, `3 h` o `2 d`."""
    segundos = max(0, int(segundos))
    for unidad, tamano in (("d", 86400), ("h", 3600), ("min", 60)):
        if segundos >= tamano:
            return f"{segundos // tamano} {unidad}"
    return f"{segundos} s"


def segundos_desde(iso: str, hasta: str | None = None) -> float:
    """Segundos entre una fecha ISO 8601 y otra, o hasta ahora."""
    desde = datetime.fromisoformat(iso).astimezone()
    fin = datetime.fromisoformat(hasta) if hasta else datetime.now().astimezone()
    return (fin - desde).total_seconds()


def punto(color: str) -> tuple[str, str]:
    """El `●` de estado, para componerlo con `Content.assemble`."""
    return ("●", color)


def lineas(filas: list[Content]) -> Content:
    """Une varias líneas en un solo contenido."""
    return Content("\n").join(filas)


def dato(etiqueta: str, *partes: str | tuple[str, str]) -> Content:
    """Una línea `etiqueta  valor`, con la etiqueta en gris y los valores alineados."""
    return Content.assemble((etiqueta.ljust(ANCHO_ETIQUETA), GRIS), *partes)
