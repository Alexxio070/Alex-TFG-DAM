"""Ventana de emparejamiento: el QR y los mismos datos en texto, para escribirlos a mano."""

from typing import ClassVar

from textual.app import ComposeResult
from textual.binding import BindingType
from textual.containers import Horizontal, Vertical, VerticalScroll
from textual.screen import ModalScreen
from textual.widgets import Footer, Static

from sysmote.services import auth_service, pairing_service, tls_service
from sysmote.tui.widgets.formato import hora_local

POLL_SEGUNDOS = 1


class PairingScreen(ModalScreen[None]):
    """QR de emparejamiento. Sin cuenta abre el registro; se cierra sola cuando entra el móvil."""

    BINDINGS: ClassVar[list[BindingType]] = [
        ("escape,e", "dismiss", "Cerrar"),
        ("n", "nuevo_codigo", "Nuevo código"),
    ]

    CSS = """
    #emparejar { width: 110; padding: 0 1; }
    #columnas { height: auto; }
    #qr { width: auto; background: white; color: black; padding: 0 1; }
    #datos { width: 1fr; height: auto; padding: 0 1; }
    """

    def compose(self) -> ComposeResult:
        with VerticalScroll(id="emparejar", classes="ventana") as ventana:
            ventana.border_title = "Emparejar el móvil"
            with Horizontal(id="columnas"):
                yield Static("", id="qr", markup=False)
                with Vertical(id="datos"):
                    yield Static("", id="campos", markup=False)
                    yield Static("", id="uri", markup=False)
        yield Footer()

    def on_mount(self) -> None:
        tls_service.asegurar_certificado()
        self._iroh = pairing_service.identificador_iroh()
        self._huella = tls_service.huella_sha256()
        self._uri_mostrada: str | None = None
        self._sesion_al_abrir = self._id_sesion()
        if not self._configurado() and self.app.codigo_registro_vigente() is None:
            self._abrir_registro()
        self.refrescar()
        self.set_interval(POLL_SEGUNDOS, self.refrescar)

    def refrescar(self) -> None:
        """Pone al día el QR y los datos; si acaba de entrar un móvil, cierra la ventana."""
        sesion = self._id_sesion()
        if sesion is not None and sesion != self._sesion_al_abrir:
            if self.is_current:
                self.dismiss()
            return
        direccion = pairing_service.direccion_lan()
        abierto = None if self._configurado() else self.app.codigo_registro_vigente()
        campos = [
            ("Dirección", direccion),
            ("Huella del certificado", self._huella),
            ("Identificador iroh", self._iroh),
        ]
        if abierto:
            campos.append((f"Código (caduca a las {hora_local(abierto[1])})", abierto[0]))
        elif not self._configurado():
            campos.append(("Código", "Ha caducado: pulsa n para generar otro."))
        self.query_one("#campos", Static).update(
            "\n\n".join(f"{nombre}\n{valor}" for nombre, valor in campos)
        )
        self._mostrar_qr(
            pairing_service.uri_emparejamiento(
                direccion, self._huella, codigo=abierto[0] if abierto else None, iroh=self._iroh
            )
        )

    def _mostrar_qr(self, uri: str) -> None:
        # Solo se redibuja si cambia: generar el QR cada segundo no hace falta.
        if uri == self._uri_mostrada:
            return
        self._uri_mostrada = uri
        self.query_one("#qr", Static).update(pairing_service.qr_texto(uri))
        self.query_one("#uri", Static).update(f"\nContenido del QR\n{uri}")

    def _configurado(self) -> bool:
        return auth_service.estado(self.app.connection)["configurado"]

    def _id_sesion(self) -> int | None:
        sesion = auth_service.sesion_activa(self.app.connection)
        return sesion.id if sesion else None

    def _abrir_registro(self) -> None:
        self.app.registro_abierto = auth_service.abrir_registro(self.app.connection)

    def check_action(self, action: str, parameters: tuple[object, ...]) -> bool | None:
        """El código de registro solo existe mientras no hay cuenta."""
        return action != "nuevo_codigo" or not self._configurado()

    def action_nuevo_codigo(self) -> None:
        self._abrir_registro()
        self.refrescar()
