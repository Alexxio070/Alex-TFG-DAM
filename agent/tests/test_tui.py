"""El panel de la TUI: qué se ve de un vistazo, qué teclas hay y que cabe en 80×24."""

from datetime import UTC, datetime, timedelta

import pytest
from textual.widgets import Footer, Static
from textual.widgets._footer import FooterKey

from sysmote.models.terminal import Terminal
from sysmote.repositories.terminal_error import TerminalError
from sysmote.services import auth_service, terminal_service
from sysmote.tui.app import SysmoteApp

SIZE = (120, 40)
MINIMO = (80, 24)


def _crear_cuenta(connection) -> None:
    codigo, _ = auth_service.abrir_registro(connection)
    auth_service.registrar(connection, codigo, "alex", "Clave1", "Pixel 8")


def _texto(app, tarjeta: str) -> str:
    return app.screen.query_one(f"#{tarjeta}", Static).content.plain


def _teclas(app) -> str:
    return "".join(tecla.key for tecla in app.screen.query(FooterKey))


async def test_sin_movil_se_abre_el_emparejamiento_al_arrancar(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        assert type(app.screen).__name__ == "PairingScreen"

        await pilot.press("escape")
        assert type(app.screen).__name__ == "MainScreen"
        assert "Sin conectar" in _texto(app, "movil")
        assert _teclas(app) == "esbq"


async def test_con_movil_se_ve_todo_en_el_panel_sin_pulsar_nada(connection):
    _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE):
        assert type(app.screen).__name__ == "MainScreen"
        assert "Equipo   ● Pixel 8" in _texto(app, "movil")
        assert "Cuenta   alex" in _texto(app, "seguridad")
        assert "Fallos   ninguno" in _texto(app, "seguridad")
        assert _teclas(app) == "edcxnsbq"


async def test_los_fallos_y_el_bloqueo_se_ven_y_aparece_su_tecla(connection):
    _crear_cuenta(connection)
    for _ in range(5):
        with pytest.raises(auth_service.AuthError):
            auth_service.login(connection, "alex", "mala", "Tablet", "127.0.0.1")
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        assert "Fallos   ● 5 seguidos" in _texto(app, "seguridad")
        assert "Bloqueo  ● " in _texto(app, "seguridad")
        assert _texto(app, "accesos").splitlines()[0].endswith("●  iroh / USB")
        assert _teclas(app).endswith("r")

        await pilot.press("r")
        await pilot.pause()
        assert "Fallos   ninguno" in _texto(app, "seguridad")
        assert "Bloqueo  no" in _texto(app, "seguridad")
        assert not _teclas(app).endswith("r")


async def test_las_terminales_abiertas_se_ven_con_su_antiguedad(connection, monkeypatch):
    creada = (datetime.now(UTC) - timedelta(minutes=5)).isoformat()
    monkeypatch.setattr(terminal_service, "listar", lambda: [Terminal(id="a", creada=creada)])
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("escape")

        assert app.screen.query_one("#terminales").border_title == "Terminales · 1 de 6"
        assert _texto(app, "terminales") == "1  hace 5 min"


async def test_sin_tmux_el_panel_funciona_y_lo_dice(connection, monkeypatch):
    def sin_tmux():
        raise TerminalError("tmux_no_disponible", "Falta «tmux» en el PC")

    monkeypatch.setattr(terminal_service, "listar", sin_tmux)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("escape")

        assert "Falta «tmux»" in str(app.screen.query_one("#terminales", Static).content)


async def test_en_80x24_caben_las_tarjetas_y_las_teclas(connection):
    _crear_cuenta(connection)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=MINIMO):
        for tarjeta in ("agente", "movil", "seguridad"):
            contenido = app.screen.query_one(f"#{tarjeta}")
            ancho = contenido.content_region.width
            assert all(len(linea) <= ancho for linea in _texto(app, tarjeta).splitlines())
        ultima = app.screen.query(FooterKey).last()
        assert ultima.region.right <= app.screen.query_one(Footer).region.right
