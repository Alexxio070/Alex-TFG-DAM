"""Diálogos modales de la TUI. Se manejan con las flechas, Intro y Esc."""

from typing import ClassVar

from textual.app import ComposeResult
from textual.binding import BindingType
from textual.containers import Horizontal, Vertical
from textual.screen import ModalScreen
from textual.widgets import Button, Input, Static

from sysmote.models.auth import SolicitudLogin
from sysmote.services import auth_service
from sysmote.services.auth_error import AuthError


class ConfirmScreen(ModalScreen[bool]):
    """Pide confirmación; devuelve `True` si se acepta. El foco empieza en Cancelar.

    Args:
        pregunta: qué se va a hacer y qué consecuencias tiene.
        aceptar: texto del botón que lo hace.
    """

    AUTO_FOCUS = "#no"
    BINDINGS: ClassVar[list[BindingType]] = [
        ("escape", "dismiss(False)", "Cancelar"),
        ("left", "app.focus_previous", ""),
        ("right", "app.focus_next", ""),
    ]

    def __init__(self, pregunta: str, aceptar: str, cancelar: str = "Cancelar") -> None:
        super().__init__()
        self._pregunta = pregunta
        self._aceptar = aceptar
        self._cancelar = cancelar

    def compose(self) -> ComposeResult:
        with Vertical(id="dialog", classes="ventana"):
            yield Static(self._pregunta, id="pregunta", markup=False)
            with Horizontal(classes="botones"):
                yield Button(self._cancelar, id="no")
                yield Button(self._aceptar, id="yes", variant="error")

    def on_button_pressed(self, event: Button.Pressed) -> None:
        self.dismiss(event.button.id == "yes")


class LoginRequestScreen(ConfirmScreen):
    """Pregunta si sustituir la sesión abierta por la del móvil que pide entrar.

    Aparece sin que se haya pulsado nada, así que no tiene atajos de letra y el foco empieza en No:
    una tecla suelta no puede dejar entrar a nadie.

    Args:
        activa: dispositivo de la sesión que ya está abierta.
        solicitud: el login que espera respuesta.
    """

    def __init__(self, activa: str, solicitud: SolicitudLogin) -> None:
        super().__init__(
            f"{solicitud.dispositivo} quiere entrar.\n\n"
            f"¿Cerrar la sesión de {activa} y dejarlo pasar?",
            "Sí, dejar entrar",
            f"No, mantener {activa}",
        )
        self.solicitud_id = solicitud.id


class ChangePasswordScreen(ModalScreen[bool]):
    """Pide la contraseña nueva dos veces y la cambia; devuelve `True` si se cambió."""

    BINDINGS: ClassVar[list[BindingType]] = [("escape", "dismiss(False)", "Cancelar")]

    def compose(self) -> ComposeResult:
        with Vertical(id="dialog", classes="ventana") as ventana:
            ventana.border_title = "Cambiar contraseña"
            yield Input(placeholder="Contraseña nueva", password=True, id="new-password")
            yield Input(placeholder="Repite la contraseña", password=True, id="confirm-password")
            yield Static(
                "Se cerrarán la sesión y las terminales. Intro para cambiarla.",
                id="dialog-error",
                markup=False,
            )

    def on_input_submitted(self, event: Input.Submitted) -> None:
        if event.input.id == "new-password":
            self.query_one("#confirm-password", Input).focus()
            return
        nueva = self.query_one("#new-password", Input).value
        if nueva != event.value:
            self._mostrar_error("Las contraseñas no coinciden")
            return
        try:
            auth_service.cambiar_contrasena(self.app.connection, nueva)
        except AuthError as error:
            self._mostrar_error("\n".join(error.extra["motivos"]))
            return
        self.dismiss(True)

    def _mostrar_error(self, texto: str) -> None:
        self.query_one("#dialog-error", Static).update(texto)
