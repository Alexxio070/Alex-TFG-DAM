"""Tabla de las últimas acciones rápidas ejecutadas."""

from rich.text import Text
from textual.widgets import DataTable

from sysmote.models.accion import Ejecucion
from sysmote.tui.estilo import GRIS
from sysmote.tui.widgets.formato import (
    AVISO,
    BIEN,
    MAL,
    duracion,
    hora_o_dia,
    segundos_desde,
    una_linea,
)

COLUMNAS = 5
COLORES = {"en_curso": AVISO, "correcta": BIEN, "error": MAL, "cancelada": GRIS}


class AccionesTable(DataTable):
    """Cuándo, resultado, nombre y comando de cada ejecución, con lo más reciente arriba."""

    DEFAULT_CSS = """
    AccionesTable { background: transparent; scrollbar-size-horizontal: 0; }
    AccionesTable:focus { background-tint: transparent; }
    AccionesTable > .datatable--cursor, AccionesTable:focus > .datatable--cursor {
        background: $primary 20%;
        text-style: none;
    }
    """

    def __init__(self, **kwargs) -> None:
        super().__init__(
            cursor_type="row",
            show_header=False,
            cursor_foreground_priority="renderable",
            **kwargs,
        )
        self._mostradas: list[tuple[str, ...]] = []

    def on_mount(self) -> None:
        # Sin título: la cabecera no se ve, pero su texto ensancharía la columna del punto.
        self.add_columns(*[""] * COLUMNAS)

    def mostrar(self, ejecuciones: list[Ejecucion]) -> None:
        """Pone estas ejecuciones; solo redibuja si ha cambiado algo."""
        filas = [
            (
                hora_o_dia(e.inicio),
                COLORES.get(e.estado, MAL),
                e.accion,
                _resultado(e),
                una_linea(e.comando),
            )
            for e in ejecuciones
        ]
        if filas == self._mostradas:
            return
        self._mostradas = filas
        self.clear()
        for cuando, color, accion, resultado, comando in filas:
            # Con Text, los corchetes de un comando no se interpretan como formato.
            self.add_row(
                Text(cuando, GRIS), Text("●", color), Text(accion), resultado, Text(comando)
            )


def _resultado(ejecucion: Ejecucion) -> str:
    match ejecucion.estado:
        case "correcta":
            return duracion(segundos_desde(ejecucion.inicio, ejecucion.fin))
        case "error":
            return f"error {ejecucion.codigo_salida}"
        case "en_curso":
            return "en curso"
        case estado:
            return estado
