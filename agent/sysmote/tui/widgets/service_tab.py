"""Subpestaña Servicio: instalar, quitar y consultar el servicio systemd de usuario."""

import asyncio

from textual.app import ComposeResult
from textual.containers import Horizontal, VerticalScroll
from textual.widgets import Button, Static, Switch

from sysmote.services import servicio_service
from sysmote.services.servicio_service import ServicioError
from sysmote.tui.screens.dialogs import RemoveServiceScreen

EXPLICACION = (
    "El servicio mantiene el agente en marcha sin tener la TUI abierta: arranca cuando inicias "
    "sesión en el PC y se para al cerrarla."
)
EXPLICACION_LINGER = (
    "Arrancar sin iniciar sesión (linger, opcional): el agente arranca al encender el PC y sigue "
    "activo al cerrar sesión. Hace falta para conectar tras un reinicio remoto. Afecta a todos "
    "tus servicios de usuario, no solo a Sysmote."
)
ESTADOS = {
    "active": "en marcha",
    "activating": "arrancando",
    "inactive": "parado",
    "failed": "ha fallado",
}


class ServiceTab(VerticalScroll):
    """Botones del servicio, interruptor de linger y resultado de la última acción."""

    DEFAULT_CSS = """
    ServiceTab Horizontal {
        height: auto;
        margin-top: 1;
    }

    ServiceTab Button {
        margin-right: 1;
    }

    ServiceTab #linger-text {
        width: 1fr;
    }

    ServiceTab #service-info {
        margin-top: 1;
    }
    """

    def compose(self) -> ComposeResult:
        yield Static(EXPLICACION)
        with Horizontal():
            yield Button("Instalar servicio", id="install-service", disabled=True)
            yield Button("Quitar servicio", id="remove-service", disabled=True)
            yield Button("Estado", id="service-status")
        with Horizontal():
            yield Switch(id="linger", disabled=True)
            yield Static(EXPLICACION_LINGER, id="linger-text")
        yield Static("", id="service-info", markup=False)

    def refrescar(self) -> None:
        """Pone los botones y el interruptor según lo instalado; se llama al abrir la pestaña."""
        self.run_worker(self._refrescar())

    async def _refrescar(self) -> None:
        interruptor = self.query_one("#linger", Switch)
        try:
            linger = await asyncio.to_thread(servicio_service.linger_activo)
        except ServicioError as error:
            self._mostrar(str(error))
            return
        with interruptor.prevent(Switch.Changed):
            interruptor.value = linger
        interruptor.disabled = False
        instalado = servicio_service.instalado()
        self.query_one("#install-service", Button).disabled = instalado
        self.query_one("#remove-service", Button).disabled = not instalado

    def on_button_pressed(self, event: Button.Pressed) -> None:
        match event.button.id:
            case "install-service":
                self.run_worker(self._instalar())
            case "remove-service":
                self.app.push_screen(
                    RemoveServiceScreen(),
                    lambda quitar: self.run_worker(self._quitar()) if quitar else None,
                )
            case "service-status":
                self.run_worker(self._estado())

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
        self._mostrar("\n".join([texto, *self._dependencias()]))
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

    async def _estado(self) -> None:
        try:
            estado = await asyncio.to_thread(servicio_service.estado)
        except ServicioError as error:
            self._mostrar(str(error))
            return
        en_marcha = servicio_service.agente_en_marcha()
        lineas = [
            f"Servicio: {'instalado' if servicio_service.instalado() else 'no instalado'}",
            f"Situación: {ESTADOS.get(estado['activo'], estado['activo'])}",
            f"Arranque automático: {'sí' if estado['arranque'] == 'enabled' else 'no'}",
            f"Agente: {'responde' if en_marcha else 'no responde'}",
            *self._dependencias(),
        ]
        self._mostrar("\n".join(lineas))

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
        self.query_one("#install-service", Button).disabled = True
        self.query_one("#remove-service", Button).disabled = True
        self._mostrar(texto)

    def _mostrar(self, texto: str) -> None:
        self.query_one("#service-info", Static).update(texto)
