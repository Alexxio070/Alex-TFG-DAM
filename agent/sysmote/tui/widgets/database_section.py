"""Sección «Base de datos»: navegador en vivo de las tablas de schema.sql."""

from textual.app import ComposeResult
from textual.containers import Horizontal, Vertical, VerticalScroll
from textual.widgets import Button, Static

from sysmote.services import exportacion_service


class DatabaseSection(Vertical):
    """Lista de tablas con scroll, y los botones de exportación debajo."""

    def compose(self) -> ComposeResult:
        with VerticalScroll(id="db-scroll"):
            # TODO: una tabla por cada tabla de schema.sql (nombre, columnas,
            # filas), separadas por un divisor, leídas con sqlite_master y
            # PRAGMA table_info. La base de datos ya existe; falta la vista.
            yield Static("Sin tablas todavía.")

        with Horizontal(id="export-buttons"):
            yield Button("Exportar datos", id="export-data")
            yield Button("Exportar estructura", id="export-schema")

    def on_button_pressed(self, event: Button.Pressed) -> None:
        if event.button.id == "export-data":
            exportar = exportacion_service.exportar_datos
        else:
            exportar = exportacion_service.exportar_estructura
        try:
            ruta = exportar(self.app.connection)
        except FileExistsError:
            self.notify("Ya lo has exportado en este minuto.", severity="warning")
        except OSError as error:
            self.notify(f"No se ha podido exportar: {error}", severity="error", markup=False)
        else:
            self.notify(f"Exportado en {ruta}", markup=False)
