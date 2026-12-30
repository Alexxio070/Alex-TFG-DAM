"""Ventana «Notas»: las del espacio compartido con el móvil, y el diálogo para añadir una."""

from typing import ClassVar

from pydantic import ValidationError
from textual.app import ComposeResult
from textual.binding import BindingType
from textual.containers import Vertical, VerticalScroll
from textual.content import Content
from textual.screen import ModalScreen
from textual.widgets import Footer, Static, TextArea

from sysmote.models.nota import MAXIMO_CONTENIDO, DatosNota, Nota
from sysmote.services import nota_service
from sysmote.tui.estilo import GRIS
from sysmote.tui.widgets.formato import dia_y_hora, sin_control

ORIGENES = {"movil": "móvil", "pc": "PC"}


class NotesScreen(ModalScreen[None]):
    """Lista de notas con scroll, la última modificada primero. Se leen al entrar y al añadir una."""

    BINDINGS: ClassVar[list[BindingType]] = [
        ("escape,n", "dismiss", "Cerrar"),
        ("a", "anadir", "Añadir"),
    ]

    CSS = """
    #notas { width: 90; }
    """

    def compose(self) -> ComposeResult:
        with VerticalScroll(id="notas", classes="ventana") as ventana:
            ventana.border_title = "Notas"
            yield Static(id="lista-notas", markup=False)
        yield Footer()

    def on_mount(self) -> None:
        self._leer()

    def action_anadir(self) -> None:
        self.app.push_screen(NewNoteScreen(), self._anadida)

    def _anadida(self, guardada: bool | None) -> None:
        if guardada:
            self._leer()
            self.query_one("#notas").scroll_home(animate=False)

    def _leer(self) -> None:
        notas = nota_service.listar(self.app.connection)
        self.query_one("#lista-notas", Static).update(
            Content("\n\n").join(_nota(nota) for nota in notas)
            if notas
            else "Aún no hay notas. Pulsa a para dejar una y verla en el móvil."
        )


class NewNoteScreen(ModalScreen[bool]):
    """Pide el texto de una nota y la guarda; devuelve `True` si se guardó."""

    BINDINGS: ClassVar[list[BindingType]] = [
        ("escape", "dismiss(False)", "Cancelar"),
        ("ctrl+s", "guardar", "Guardar"),
    ]

    CSS = """
    #texto-nota { height: 10; }
    """

    def compose(self) -> ComposeResult:
        with Vertical(id="dialog", classes="ventana") as ventana:
            ventana.border_title = "Nueva nota"
            yield TextArea(id="texto-nota")
            yield Static("", id="dialog-error", markup=False)
        yield Footer()

    def action_guardar(self) -> None:
        try:
            datos = DatosNota(contenido=self.query_one("#texto-nota", TextArea).text)
        except ValidationError:
            self.query_one("#dialog-error", Static).update(
                f"La nota debe tener entre 1 y {MAXIMO_CONTENIDO} caracteres."
            )
            return
        nota_service.crear_desde_pc(self.app.connection, datos)
        self.dismiss(True)


def _nota(nota: Nota) -> Content:
    cabecera = f"{dia_y_hora(nota.actualizado_en)} · {ORIGENES[nota.origen]}"
    return Content.assemble((cabecera, GRIS), "\n", sin_control(nota.contenido))
