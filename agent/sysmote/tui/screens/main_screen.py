"""Pantalla principal: el estado del agente en una sola vista, y una tecla para cada acción."""

import asyncio
from typing import ClassVar

from textual.app import ComposeResult
from textual.binding import BindingType
from textual.containers import Horizontal, Vertical
from textual.screen import Screen
from textual.widgets import Footer, Static

from sysmote.models.auth import Sesion, SolicitudLogin
from sysmote.repositories.terminal_error import TerminalError
from sysmote.services import (
    auth_service,
    ejecucion_service,
    limite_service,
    pairing_service,
    servicio_service,
    terminal_service,
    tls_service,
)
from sysmote.services.servicio_service import ServicioError
from sysmote.tui.screens.database_screen import DatabaseScreen
from sysmote.tui.screens.dialogs import ChangePasswordScreen, ConfirmScreen, LoginRequestScreen
from sysmote.tui.screens.notes_screen import NotesScreen
from sysmote.tui.screens.pairing_screen import PairingScreen
from sysmote.tui.screens.service_screen import ServiceScreen
from sysmote.tui.widgets import tarjetas
from sysmote.tui.widgets.acciones_table import AccionesTable

POLL_SEGUNDOS = 1
POLL_SERVICIO_SEGUNDOS = 10


class MainScreen(Screen):
    """Panel de tarjetas. Las teclas que no se pueden usar en cada momento no aparecen en el pie."""

    BINDINGS: ClassVar[list[BindingType]] = [
        ("e", "emparejar", "QR"),
        ("d", "desemparejar", "Desemparejar"),
        ("c", "contrasena", "Clave"),
        ("x", "cerrar_sesion", "Sesión"),
        ("n", "notas", "Notas"),
        ("s", "servicio", "Servicio"),
        ("b", "base_de_datos", "Datos"),
        ("q", "app.quit", "Salir"),
        ("r", "reiniciar_intentos", "Fallos a cero"),
    ]

    CSS = """
    #resumen { height: 6; }
    #resumen .tarjeta { width: 1fr; height: 100%; }
    #detalle { height: 1fr; }
    #acciones { width: 2fr; height: 100%; }
    #lateral { width: 1fr; }
    #terminales { height: auto; }
    #accesos { height: 1fr; }
    """

    def __init__(self) -> None:
        super().__init__()
        self._sesion: Sesion | None = None
        self._cuenta: dict | None = None
        self._servicio: dict | None = None
        self._dialogo_solicitud: LoginRequestScreen | None = None
        self._teclas_disponibles: list[bool | None] = []

    def compose(self) -> ComposeResult:
        with Horizontal(id="resumen"):
            yield _tarjeta("Agente", "agente")
            yield _tarjeta("Móvil", "movil")
            yield _tarjeta("Seguridad", "seguridad")
        with Horizontal(id="detalle"):
            yield AccionesTable(id="acciones", classes="tarjeta")
            with Vertical(id="lateral"):
                yield _tarjeta("Terminales", "terminales")
                yield _tarjeta("Últimos accesos", "accesos")
        yield Footer()

    def on_mount(self) -> None:
        self.query_one("#acciones").border_title = "Últimas acciones"
        self.refrescar()
        self._leer_servicio()
        # La TUI no recibe avisos de la API: vuelve a leer SQLite cada segundo.
        self.set_interval(POLL_SEGUNDOS, self.refrescar)
        self.set_interval(POLL_SERVICIO_SEGUNDOS, self._leer_servicio)
        if self._sesion is None:
            self.action_emparejar()

    def refrescar(self) -> None:
        """Vuelve a leer los datos de todas las tarjetas y atiende las solicitudes de login."""
        conexion = self.app.connection
        self._sesion = auth_service.sesion_activa(conexion)
        self._cuenta = auth_service.situacion_cuenta(conexion)
        huella = tls_service.huella_sha256() if tls_service.certificado_existe() else None

        self._poner("movil", tarjetas.movil(self._sesion))
        self._poner("seguridad", tarjetas.seguridad(self._cuenta, huella))
        self._poner("accesos", tarjetas.accesos(limite_service.ultimos(conexion)))
        self._mostrar_agente()
        self._mostrar_tmux()
        self._actualizar_teclas()
        self._comprobar_solicitud()

    def _actualizar_teclas(self) -> None:
        disponibles = [self.check_action(accion, ()) for _, accion, _ in self.BINDINGS]
        if disponibles != self._teclas_disponibles:
            self._teclas_disponibles = disponibles
            self.refresh_bindings()

    def _mostrar_agente(self) -> None:
        servidores = self.app.servidores
        estado = servidores.estado() if servidores is not None else None
        externo = servidores is None and servicio_service.agente_en_marcha()
        direccion = pairing_service.direccion_lan()
        self._poner("agente", tarjetas.agente(direccion, estado, externo, self._servicio))

    def _mostrar_tmux(self) -> None:
        tarjeta = self.query_one("#terminales")
        try:
            abiertas = terminal_service.listar()
            ejecuciones = ejecucion_service.listar(self.app.connection, None)
        except TerminalError as error:
            self._poner("terminales", str(error))
            return
        tarjeta.border_title = (
            f"Terminales · {len(abiertas)} de {terminal_service.MAXIMO_TERMINALES}"
        )
        self._poner("terminales", tarjetas.terminales(abiertas))
        self.query_one(AccionesTable).mostrar(ejecuciones)

    def _poner(self, tarjeta: str, contenido) -> None:
        self.query_one(f"#{tarjeta}", Static).update(contenido)

    def _leer_servicio(self) -> None:
        self.run_worker(self._refrescar_servicio(), exclusive=True)

    async def _refrescar_servicio(self) -> None:
        # Pregunta a systemd con procesos externos: va aparte para no frenar la pantalla.
        try:
            self._servicio = await asyncio.to_thread(servicio_service.resumen)
        except ServicioError:
            return
        self._mostrar_agente()

    # --- Solicitudes de login ---

    def _comprobar_solicitud(self) -> None:
        """Si otro móvil pide entrar con una sesión abierta, pregunta al usuario qué hacer."""
        solicitud = auth_service.solicitud_pendiente(self.app.connection)
        dialogo = self._dialogo_solicitud
        if dialogo is not None:
            if dialogo.is_current and (solicitud is None or solicitud.id != dialogo.solicitud_id):
                dialogo.dismiss(None)
            return
        if solicitud is None:
            return
        activa = self._sesion.dispositivo if self._sesion else "otro móvil"
        self._dialogo_solicitud = LoginRequestScreen(activa, solicitud)
        self.app.push_screen(
            self._dialogo_solicitud, lambda aprobar: self._responder(solicitud, aprobar)
        )

    def _responder(self, solicitud: SolicitudLogin, aprobar: bool | None) -> None:
        self._dialogo_solicitud = None
        if aprobar is None:
            self.notify(f"La petición de {solicitud.dispositivo} ya no está activa.", markup=False)
            return
        auth_service.responder_solicitud(self.app.connection, solicitud.id, aprobar)
        self._hecho(
            f"Ya puede entrar {solicitud.dispositivo}." if aprobar else "Se mantiene la sesión."
        )

    # --- Teclas ---

    def check_action(self, action: str, parameters: tuple[object, ...]) -> bool | None:
        """Esconde las teclas que ahora no harían nada."""
        match action:
            case "desemparejar" | "cerrar_sesion":
                return self._sesion is not None
            case "contrasena" | "notas":
                return self._cuenta is not None
            case "reiniciar_intentos":
                return self._cuenta is not None and self._cuenta["fallos"] > 0
        return True

    def action_emparejar(self) -> None:
        self.app.push_screen(PairingScreen())

    def action_notas(self) -> None:
        self.app.push_screen(NotesScreen())

    def action_servicio(self) -> None:
        self.app.push_screen(ServiceScreen(), lambda _: self._leer_servicio())

    def action_base_de_datos(self) -> None:
        self.app.push_screen(DatabaseScreen())

    def action_contrasena(self) -> None:
        self.app.push_screen(
            ChangePasswordScreen(),
            lambda cambiada: (
                self._hecho("Contraseña cambiada. Sesión y terminales cerradas.")
                if cambiada
                else None
            ),
        )

    def action_desemparejar(self) -> None:
        self._confirmar(
            f"¿Desemparejar {self._sesion.dispositivo}?\n\n"
            "La app olvidará este equipo y habrá que emparejarla de nuevo.",
            "Desemparejar",
            auth_service.desemparejar_sesion_activa,
            "Móvil desemparejado.",
        )

    def action_cerrar_sesion(self) -> None:
        self._confirmar(
            f"¿Cerrar la sesión de {self._sesion.dispositivo}?\n\n"
            "Se cerrarán también las terminales y lo que se ejecute en ellas. Para volver a entrar "
            "habrá que escribir la contraseña en la app.",
            "Cerrar sesión",
            auth_service.cerrar_todas_las_sesiones,
            "Sesión y terminales cerradas.",
        )

    def action_reiniciar_intentos(self) -> None:
        auth_service.reiniciar_intentos(self.app.connection)
        self._hecho("Intentos fallidos a cero.")

    def _confirmar(self, pregunta: str, boton: str, accion, resultado: str) -> None:
        def _aplicar(aceptado: bool | None) -> None:
            if aceptado:
                accion(self.app.connection)
                self._hecho(resultado)

        self.app.push_screen(ConfirmScreen(pregunta, boton), _aplicar)

    def _hecho(self, texto: str) -> None:
        self.notify(texto, markup=False)
        self.refrescar()


def _tarjeta(titulo: str, nombre: str) -> Static:
    tarjeta = Static(id=nombre, classes="tarjeta", markup=False)
    tarjeta.border_title = titulo
    return tarjeta
