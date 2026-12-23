"""Sección «Historial»: las ejecuciones de las acciones rápidas."""

from rich.text import Text
from textual.app import ComposeResult
from textual.containers import Container
from textual.widgets import DataTable

from sysmote.services import ejecucion_service
from sysmote.tui.widgets.formato import fecha_local

POLL_SEGUNDOS = 1


class HistorySection(Container):
    """Tabla fecha/hora, origen y comando, con lo más reciente primero."""

    def compose(self) -> ComposeResult:
        yield DataTable(id="history-table", zebra_stripes=True, cursor_type="row")

    def on_mount(self) -> None:
        self._mostradas: list[int] = []
        self.query_one(DataTable).add_columns("Fecha y hora", "Origen", "Comando")
        self.set_interval(POLL_SEGUNDOS, self.refrescar)

    def on_show(self) -> None:
        self.refrescar()

    def refrescar(self) -> None:
        """Vuelve a leer el historial, si se está viendo; solo redibuja si ha cambiado."""
        if not self.display:
            return
        ejecuciones = ejecucion_service.listar(self.app.connection, None)
        ids = [ejecucion.id for ejecucion in ejecuciones]
        if ids == self._mostradas:
            return
        self._mostradas = ids
        tabla = self.query_one(DataTable)
        tabla.clear()
        for ejecucion in ejecuciones:
            # Con Text, los corchetes de un comando no se interpretan como formato.
            comando = Text(" ⏎ ".join(ejecucion.comando.splitlines()))
            tabla.add_row(fecha_local(ejecucion.inicio), "MACRO", comando)
