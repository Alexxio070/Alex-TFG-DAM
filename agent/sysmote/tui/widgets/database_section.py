"""Sección «Base de datos»: las tablas con su contenido, y los botones para exportarlas."""

from collections.abc import Iterable

from rich.text import Text
from textual.app import ComposeResult
from textual.containers import Horizontal, Vertical, VerticalScroll
from textual.widget import Widget
from textual.widgets import Button, DataTable, Rule, Static

from sysmote.services import exportacion_service, tablas_service
from sysmote.tui.widgets.formato import una_linea

ANCHO_CELDA = 40


class DatabaseSection(Vertical):
    """Lista de tablas con scroll, y los botones de exportación debajo."""

    DEFAULT_CSS = """
    DatabaseSection DataTable, DatabaseSection #export-buttons { height: auto; }
    DatabaseSection .db-name { text-style: bold; color: $accent; }
    DatabaseSection .db-data { margin-top: 1; }
    """

    def compose(self) -> ComposeResult:
        yield VerticalScroll(id="db-scroll")
        with Horizontal(id="export-buttons"):
            yield Button("Exportar datos", id="export-data")
            yield Button("Exportar estructura", id="export-schema")

    async def on_show(self) -> None:
        """Lee las tablas al entrar; no se refrescan solas para no mover lo que se está leyendo."""
        lista = self.query_one("#db-scroll")
        await lista.remove_children()
        for numero, tabla in enumerate(tablas_service.listar(self.app.connection)):
            if numero:
                await lista.mount(Rule(line_style="heavy"))
            await lista.mount_all(_widgets(tabla))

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


def _widgets(tabla: dict) -> Iterable[Widget]:
    total, filas = tabla["total"], tabla["filas"]
    yield Static(
        f"{tabla['nombre']} · {total} {'fila' if total == 1 else 'filas'}", classes="db-name"
    )
    yield Static("Columnas")
    yield _rejilla(
        ["Columna", "Tipo", "Clave primaria", "No nulo", "Por defecto"],
        [
            [
                columna["nombre"],
                columna["tipo"],
                "Sí" if columna["clave_primaria"] else "",
                "Sí" if columna["no_nulo"] else "",
                columna["por_defecto"] or "",
            ]
            for columna in tabla["columnas"]
        ],
    )
    recortada = f" (las {len(filas)} últimas)" if total > len(filas) else ""
    yield Static(f"Datos{recortada}", classes="db-data")
    if filas:
        yield _rejilla(list(filas[0]), [list(fila.values()) for fila in filas])
    else:
        yield Static("Sin filas.")


def _rejilla(cabecera: list[str], filas: list[list]) -> DataTable:
    """Tabla solo para leer: sin cursor ni foco, las flechas mueven la lista entera."""
    rejilla = DataTable(zebra_stripes=True, cursor_type="none")
    rejilla.can_focus = False
    rejilla.add_columns(*cabecera)
    for fila in filas:
        rejilla.add_row(*(_celda(valor) for valor in fila))
    return rejilla


def _celda(valor: object) -> Text:
    # Con Text, los corchetes de un comando no se interpretan como formato.
    texto = Text(una_linea("NULL" if valor is None else str(valor)))
    texto.truncate(ANCHO_CELDA, overflow="ellipsis")
    return texto
