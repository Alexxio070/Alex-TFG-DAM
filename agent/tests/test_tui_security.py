"""Emparejamiento y acciones de seguridad de la TUI con una base de datos real en una carpeta temporal."""

from datetime import UTC, datetime, timedelta

import pytest
from textual.widgets import Input, Static

from sysmote.services import auth_service, pairing_service, tls_service
from sysmote.tui import app as tui_app
from sysmote.tui.app import SysmoteApp
from sysmote.tui.screens import main_screen, pairing_screen
from sysmote.tui.widgets.formato import AVISO, BIEN, MAL

SIZE = (120, 40)


@pytest.fixture
def sondeo_rapido(monkeypatch):
    monkeypatch.setattr(main_screen, "POLL_SEGUNDOS", 0.05)
    monkeypatch.setattr(pairing_screen, "POLL_SEGUNDOS", 0.05)


def _crear_cuenta(connection) -> str:
    codigo, _ = auth_service.abrir_registro(connection)
    return auth_service.registrar(connection, codigo, "alex", "Clave1", "Pixel 8")["token"]


def _texto(app, selector: str) -> str:
    return str(app.screen.query_one(selector, Static).content)


def _pantalla(app) -> str:
    return type(app.screen).__name__


# --- Emparejamiento ---


async def test_sin_cuenta_genera_el_certificado_y_abre_el_registro(connection):
    assert not tls_service.certificado_existe()
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE):
        campos = _texto(app, "#campos")
        assert pairing_service.direccion_lan() in campos
        assert tls_service.huella_sha256() in campos
        assert pairing_service.identificador_iroh() in campos
        assert app.registro_abierto[0] in campos
        assert auth_service.estado(connection)["registro_abierto"] is True


async def test_el_qr_lleva_los_mismos_datos_que_el_texto(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE):
        uri = _texto(app, "#uri")
        assert "sysmote://emparejar?v=1&dir=" in uri
        assert f"huella={tls_service.huella_sha256()}" in uri
        assert f"iroh={pairing_service.identificador_iroh()}" in uri
        assert f"codigo={app.registro_abierto[0]}" in uri
        assert set(_texto(app, "#qr")) <= set("█▀▄ \n")


async def test_volver_a_abrirlo_conserva_el_codigo_y_n_lo_cambia(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        primero = app.registro_abierto[0]
        await pilot.press("escape", "e")
        assert primero in _texto(app, "#campos")

        await pilot.press("n")
        await pilot.pause()
        assert primero not in _texto(app, "#campos")
        assert app.registro_abierto[0] in _texto(app, "#campos")


@pytest.mark.usefixtures("sondeo_rapido")
async def test_un_codigo_caducado_no_se_renueva_solo(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        codigo = app.registro_abierto[0]
        ayer = (datetime.now(UTC) - timedelta(days=1)).isoformat()
        app.registro_abierto = (codigo, ayer)
        await pilot.pause(0.2)

        assert "Ha caducado" in _texto(app, "#campos")
        assert "codigo=" not in _texto(app, "#uri")


async def test_con_cuenta_el_qr_no_lleva_codigo(connection):
    _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("e")

        assert "sysmote://emparejar?v=1&dir=" in _texto(app, "#uri")
        assert "codigo" not in _texto(app, "#uri")
        await pilot.press("n")
        assert app.registro_abierto is None


@pytest.mark.usefixtures("sondeo_rapido")
async def test_al_entrar_el_movil_la_ventana_se_cierra_y_se_ve_en_el_panel(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        assert _pantalla(app) == "PairingScreen"

        auth_service.registrar(connection, app.registro_abierto[0], "alex", "Clave1", "Pixel 8")
        await pilot.pause(0.3)

        assert _pantalla(app) == "MainScreen"
        assert "Pixel 8" in _texto(app, "#movil")


# --- Sesión ---


@pytest.mark.parametrize(("tecla", "motivo"), [("d", "desemparejado"), ("x", "no_autenticado")])
async def test_desemparejar_y_cerrar_sesion_piden_confirmacion(connection, tecla, motivo):
    token = _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press(tecla)
        assert "Pixel 8" in _texto(app, "#pregunta")
        await pilot.press("enter")
        assert _pantalla(app) == "MainScreen"
        assert auth_service.autenticar(connection, token).dispositivo == "Pixel 8"

        await pilot.press(tecla)
        await pilot.press("right", "enter")
        await pilot.pause()
        assert "Sin conectar" in _texto(app, "#movil")
    with pytest.raises(auth_service.AuthError) as error:
        auth_service.autenticar(connection, token)
    assert error.value.codigo == motivo


async def test_reiniciar_intentos_levanta_el_bloqueo(connection):
    _crear_cuenta(connection)
    for _ in range(5):
        with pytest.raises(auth_service.AuthError):
            auth_service.login(connection, "alex", "mala", "Tablet")
    with pytest.raises(auth_service.AuthError) as bloqueado:
        auth_service.login(connection, "alex", "Clave1", "Tablet")
    assert bloqueado.value.codigo == "demasiados_intentos"

    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("r")

    assert auth_service.login(connection, "alex", "Clave1", "Tablet")["estado"] == "pendiente"


# --- Contraseña ---


async def _cambiar_contrasena(pilot, nueva: str, repetida: str) -> None:
    await pilot.press("c")
    await pilot.press(*nueva, "enter")
    await pilot.press(*repetida, "enter")
    await pilot.pause()


async def test_cambiar_contrasena_con_contrasena_debil_muestra_los_motivos(connection):
    _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _cambiar_contrasena(pilot, "abc", "abc")

        error = _texto(app, "#dialog-error")
        assert "al menos 5 caracteres" in error
        assert "un número" in error
        assert "una mayúscula" in error


async def test_cambiar_contrasena_con_confirmacion_distinta(connection):
    _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _cambiar_contrasena(pilot, "Nueva123", "Otra123")

        assert _texto(app, "#dialog-error") == "Las contraseñas no coinciden"


async def test_cambiar_contrasena_solo_con_el_teclado_cierra_la_sesion(connection):
    token = _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _cambiar_contrasena(pilot, "Nueva123", "Nueva123")

        assert _pantalla(app) == "MainScreen"
        assert "Sin conectar" in _texto(app, "#movil")
    with pytest.raises(auth_service.AuthError):
        auth_service.autenticar(connection, token)
    assert auth_service.login(connection, "alex", "Nueva123", "Tablet")["usuario"] == "alex"


async def test_cancelar_el_cambio_de_contrasena_no_cambia_nada(connection):
    token = _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("c")
        app.screen.query_one("#new-password", Input).value = "Nueva123"
        await pilot.press("escape")
        assert _pantalla(app) == "MainScreen"
    assert auth_service.autenticar(connection, token).dispositivo == "Pixel 8"


# --- Solicitudes de login ---


def _con_solicitud_pendiente(connection) -> tuple[str, str]:
    token = _crear_cuenta(connection)
    solicitud = auth_service.login(connection, "alex", "Clave1", "Tablet")["solicitud"]
    return token, solicitud


@pytest.mark.usefixtures("sondeo_rapido")
@pytest.mark.parametrize("tecla", [None, "e", "s", "b", "c"])
async def test_la_solicitud_avisa_este_donde_este(connection, tecla):
    _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        if tecla:
            await pilot.press(tecla)
        auth_service.login(connection, "alex", "Clave1", "Tablet")
        await pilot.pause(0.5)

        assert [type(s).__name__ for s in app.screen_stack].count("LoginRequestScreen") == 1
        assert _pantalla(app) == "LoginRequestScreen"
        assert "Tablet quiere entrar." in _texto(app, "#pregunta")
        assert "¿Cerrar la sesión de Pixel 8" in _texto(app, "#pregunta")


@pytest.mark.usefixtures("sondeo_rapido")
async def test_aprobar_la_solicitud_cierra_la_sesion_anterior_al_entrar_la_nueva(connection):
    token, solicitud = _con_solicitud_pendiente(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.pause(0.2)
        await pilot.press("right", "enter")
        await pilot.pause(0.2)

        assert _pantalla(app) == "MainScreen"
    assert auth_service.autenticar(connection, token).dispositivo == "Pixel 8"
    assert auth_service.consultar_solicitud(connection, solicitud)["estado"] == "aprobada"
    with pytest.raises(auth_service.AuthError):
        auth_service.autenticar(connection, token)


@pytest.mark.usefixtures("sondeo_rapido")
async def test_rechazar_la_solicitud_es_lo_que_hace_intro(connection):
    token, solicitud = _con_solicitud_pendiente(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.pause(0.2)
        await pilot.press("enter")
        await pilot.pause(0.2)

        assert _pantalla(app) == "MainScreen"
    assert auth_service.autenticar(connection, token).dispositivo == "Pixel 8"
    assert auth_service.consultar_solicitud(connection, solicitud) == {"estado": "rechazada"}


@pytest.mark.usefixtures("sondeo_rapido")
async def test_si_la_solicitud_caduca_el_aviso_se_quita(connection):
    token, _ = _con_solicitud_pendiente(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.pause(0.2)
        assert _pantalla(app) == "LoginRequestScreen"

        connection.execute("UPDATE solicitud_login SET caduca_en = '2000-01-01T00:00:00+00:00'")
        connection.commit()
        await pilot.pause(0.3)

        assert _pantalla(app) == "MainScreen"
    assert auth_service.autenticar(connection, token).dispositivo == "Pixel 8"


@pytest.mark.usefixtures("sondeo_rapido")
async def test_si_la_app_cancela_la_solicitud_el_aviso_se_quita(connection):
    token, solicitud = _con_solicitud_pendiente(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.pause(0.2)
        assert _pantalla(app) == "LoginRequestScreen"

        auth_service.cancelar_solicitud(connection, solicitud)
        await pilot.pause(0.3)

        assert _pantalla(app) == "MainScreen"
    assert auth_service.autenticar(connection, token).dispositivo == "Pixel 8"


# --- Servidores ---


class _ServidoresFalsos:
    def __init__(self, estado):
        self._estado = estado
        self.iniciado = False
        self.detenido = False

    def iniciar(self):
        self.iniciado = True

    def detener(self):
        self.detenido = True

    def estado(self):
        return self._estado


@pytest.mark.parametrize(
    ("iroh", "color"), [("error: sin red", MAL), ("arrancando", AVISO), ("en marcha", BIEN)]
)
async def test_el_panel_muestra_el_estado_de_cada_servidor(connection, iroh, color):
    servidores = _ServidoresFalsos({"https": "activo", "interno": "activo", "iroh": iroh})
    app = SysmoteApp(connection=connection, servidores=servidores)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("escape")

        contenido = app.screen.query_one("#agente", Static).content
        linea = contenido.plain.splitlines()[1]
        assert linea == "Agente   ● LAN ● iroh"
        colores = [str(s.style) for s in contenido.spans if contenido.plain[s.start] == "●"]
        assert colores[:2] == [BIEN, color]


async def test_un_servidor_con_error_se_avisa_con_una_notificacion(connection, monkeypatch):
    monkeypatch.setattr(tui_app, "ESPERA_AVISO_SEGUNDOS", 0.05)
    servidores = _ServidoresFalsos({"https": "error: puerto en uso", "interno": "activo"})
    app = SysmoteApp(connection=connection, servidores=servidores)
    avisos = []
    app.notify = lambda mensaje, **kwargs: avisos.append((mensaje, kwargs["severity"]))
    async with app.run_test(size=SIZE) as pilot:
        await pilot.pause(0.3)

    assert avisos == [("HTTPS (USB/LAN): error: puerto en uso", "error")]
