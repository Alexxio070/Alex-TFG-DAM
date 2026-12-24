"""Ventana Servicio: instalar, quitar y consultar el servicio systemd de usuario."""

import asyncio
from typing import ClassVar

from textual.app import ComposeResult
from textual.binding import BindingType
from textual.containers import Horizontal, VerticalScroll
from textual.screen import ModalScreen
from textual.widgets import Button, Footer, Static, Switch

from sysmote.services import servicio_service
from sysmote.services.servicio_service import ServicioError
from sysmote.tui.screens.dialogs import ConfirmScreen

EXPLICACION = (
    "El servicio mantiene el agente en marcha sin tener la TUI abierta: arranca cuando inicias "
    "sesión en el PC y se para al cerrarla."
)
EXPLICACION_LINGER = (
    "Arrancar sin iniciar sesión (linger, opcional): el agente arranca al encender el PC y sigue "
    "activo al cerrar sesión. Hace falta para conectar tras un reinicio remoto. Afecta a todos "
    "tus servicios de usuario, no solo a Sysmote."
)
AVISO_QUITAR = (
    "¿Quitar el servicio? El agente se parará y la app no podrá conectar.\n\n"
    "La app no recibe ningún aviso y seguirá guardando este equipo. Si quieres que lo olvide, "
    "cancela y pulsa antes «Desemparejar» en los Ajustes de la app."
)
ESTADOS = {
    "active": "en marcha",
    "activating": "arrancando",
    "inactive": "parado",
    "failed": "ha fallado",
}


class ServiceScreen(ModalScreen[None]):
    """Situación del servicio, sus botones, el interruptor de linger y el resultado de la última acción."""

    BINDINGS: ClassVar[list[BindingType]] = [("escape,s", "cerrar", "Cerrar")]

    CSS = """
    #servicio { width: 90; }
    #service-state { margin-top: 1; }
    #linger-row { height: auto; margin-top: 1; }
    #linger { margin-right: 2; }
    #linger-text { width: 1fr; }
    #service-info { margin-top: 1; }
    """

    def __init__(self) -> None:
        super().__init__()
        self._ocupado = False

    def compose(self) -> ComposeResult:
        with VerticalScroll(id="servicio", classes="ventana", can_focus=False) as ventana:
            ventana.border_title = "Servicio"
            yield Static(EXPLICACION)
            yield Static("", id="service-state", markup=False)
            with Horizontal(classes="botones"):
                yield Button("Instalar servicio", id="install-service", disabled=True)
                yield Button("Quitar servicio", id="remove-service", variant="error", disabled=True)
            with Horizontal(id="linger-row"):
                yield Switch(id="linger", disabled=True)
                yield Static(EXPLICACION_LINGER, id="linger-text")
            yield Static("", id="service-info", markup=False)
        yield Footer()

    def on_mount(self) -> None:
        self.run_worker(self._refrescar())

    def action_cerrar(self) -> None:
        # Cerrar la ventana cancelaría la instalación a medias, con los servidores ya parados.
        if not self._ocupado:
            self.dismiss()

    async def _refrescar(self) -> None:
        interruptor = self.query_one("#linger", Switch)
        try:
            servicio = await asyncio.to_thread(servicio_service.resumen)
        except ServicioError as error:
            self._mostrar(str(error))
            return
        finally:
            self._ocupado = False
        with interruptor.prevent(Switch.Changed):
            interruptor.value = servicio["linger"]
        interruptor.disabled = False
        self.query_one("#install-service", Button).disabled = servicio["instalado"]
        self.query_one("#remove-service", Button).disabled = not servicio["instalado"]
        self.query_one("#service-state", Static).update("\n".join(self._situacion(servicio)))

    def _situacion(self, servicio: dict) -> list[str]:
        responde = "responde" if servicio_service.agente_en_marcha() else "no responde"
        if not servicio["instalado"]:
            return ["Servicio: no instalado", f"Agente: {responde}", *self._dependencias()]
        return [
            f"Servicio: {ESTADOS.get(servicio['activo'], servicio['activo'])}",
            f"Arranque automático: {'sí' if servicio['arranque'] == 'enabled' else 'no'}",
            f"Agente: {responde}",
            *self._dependencias(),
        ]

    def on_button_pressed(self, event: Button.Pressed) -> None:
        match event.button.id:
            case "install-service":
                self.run_worker(self._instalar())
            case "remove-service":
                self.app.push_screen(
                    ConfirmScreen(AVISO_QUITAR, "Quitar servicio"),
                    lambda quitar: self.run_worker(self._quitar()) if quitar else None,
                )

    def on_switch_changed(self, event: Switch.Changed) -> None:
        self.run_worker(self._cambiar_linger(event.value))

    async def _instalar(self) -> None:
        self._bloquear("Instalando el servicio…")
        # Los puertos son fijos: la TUI suelta los suyos antes de que el servicio los abra.
        servidores, self.app.servidores = self.app.servidores, None
        if servidores is not None:
            await asyncio.to_thread(servidores.detener)
        try:
            await asyncio.to_thread(servicio_service.instalar)
            texto = "Servicio instalado. Ya puedes cerrar la TUI."
        except ServicioError as error:
            texto = f"{error}\nVuelve a abrir «sysmote» para arrancar los servidores."
        self._mostrar(texto)
        await self._refrescar()

    async def _quitar(self) -> None:
        self._bloquear("Quitando el servicio…")
        try:
            await asyncio.to_thread(servicio_service.quitar)
            self._mostrar(
                "Servicio quitado. Vuelve a abrir «sysmote» para usar el agente desde la TUI."
            )
        except ServicioError as error:
            self._mostrar(str(error))
        await self._refrescar()

    async def _cambiar_linger(self, activar: bool) -> None:
        self.query_one("#linger", Switch).disabled = True
        try:
            await asyncio.to_thread(servicio_service.cambiar_linger, activar)
            self._mostrar(
                "El agente arrancará con el PC, sin iniciar sesión."
                if activar
                else "El agente arrancará al iniciar sesión."
            )
        except ServicioError as error:
            self._mostrar(str(error))
        await self._refrescar()

    def _dependencias(self) -> list[str]:
        faltan = servicio_service.dependencias_que_faltan()
        if not faltan:
            return []
        return [f"Falta instalar: {', '.join(faltan)}. Hará falta para la terminal remota."]

    def _bloquear(self, texto: str) -> None:
        self._ocupado = True
        self.query_one("#install-service", Button).disabled = True
        self.query_one("#remove-service", Button).disabled = True
        self._mostrar(texto)

    def _mostrar(self, texto: str) -> None:
        self.query_one("#service-info", Static).update(texto)
