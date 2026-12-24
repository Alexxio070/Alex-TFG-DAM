"""Ventana Servicio y arranque de la TUI cuando ya hay un agente, con systemd simulado."""

import socket
import sys
import threading

import pytest
from textual.widgets import Button, Static, Switch

from sysmote import server
from sysmote.services import servicio_service
from sysmote.tui import app as tui_app
from sysmote.tui.app import SysmoteApp

SIZE = (120, 40)


@pytest.fixture(autouse=True)
def comando_sysmote(tmp_path, monkeypatch):
    """La TUI se abrió con un comando `sysmote` que existe, y no falta ninguna dependencia."""
    ruta = tmp_path / "sysmote"
    ruta.touch(mode=0o755)
    monkeypatch.setattr(sys, "argv", [str(ruta)])
    monkeypatch.setattr(servicio_service, "dependencias_que_faltan", list)


@pytest.fixture
def agente_externo(monkeypatch):
    """Otro agente escuchando en el puerto interno."""
    with socket.socket() as agente:
        agente.bind(("127.0.0.1", 0))
        agente.listen()
        monkeypatch.setattr(servicio_service, "PUERTO_INTERNO", agente.getsockname()[1])
        yield


class ServidoresFalsos:
    def __init__(self) -> None:
        self.llamadas: list[str] = []

    def iniciar(self) -> None:
        self.llamadas.append("iniciar")

    def detener(self) -> None:
        self.llamadas.append("detener")

    def estado(self) -> dict[str, str]:
        return {"https": "activo"}


async def _esperar(app, pilot) -> None:
    await pilot.pause()
    await app.workers.wait_for_complete()
    await pilot.pause()


async def _abrir_servicio(app, pilot) -> None:
    await pilot.pause()
    await pilot.press("escape", "s")
    await _esperar(app, pilot)


async def _pulsar(app, pilot, selector: str) -> None:
    await pilot.click(selector)
    await _esperar(app, pilot)


def _info(app) -> str:
    return app.screen.query_one("#service-info", Static).content


def _situacion(app) -> list[str]:
    return app.screen.query_one("#service-state", Static).content.splitlines()


def _deshabilitado(app, selector: str) -> bool:
    return app.screen.query_one(selector, Button).disabled


async def test_instalar_para_los_servidores_de_la_tui_y_activa_el_servicio(
    connection, systemd, monkeypatch
):
    servidores = ServidoresFalsos()
    app = SysmoteApp(connection=connection, servidores=servidores)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)
        assert not _deshabilitado(app, "#install-service")
        assert _deshabilitado(app, "#remove-service")
        detenido_antes = []
        ejecutar = systemd.ejecutar

        def espiar(*orden):
            detenido_antes.append("detener" in servidores.llamadas)
            return ejecutar(*orden)

        monkeypatch.setattr(servicio_service, "_ejecutar", espiar)
        await _pulsar(app, pilot, "#install-service")

        assert all(detenido_antes)
        assert app.servidores is None
        assert servicio_service.instalado()
        assert "Servicio instalado" in _info(app)
        assert _deshabilitado(app, "#install-service")
        assert not _deshabilitado(app, "#remove-service")


async def test_un_fallo_al_instalar_se_muestra(connection, systemd):
    systemd.fallos["enable --now"] = "Failed to connect to bus"
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)
        await _pulsar(app, pilot, "#install-service")

        assert "Failed to connect to bus" in _info(app)


async def test_se_avisa_de_las_dependencias_que_faltan(connection, monkeypatch):
    monkeypatch.setattr(servicio_service, "dependencias_que_faltan", lambda: ["tmux"])
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)

        assert "Falta instalar: tmux" in _situacion(app)[-1]


async def test_quitar_pide_confirmacion_y_avisa_de_que_la_app_no_se_entera(connection):
    servicio_service.instalar()
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)

        await _pulsar(app, pilot, "#remove-service")
        assert "no recibe ningún aviso" in app.screen.query_one("#pregunta", Static).content
        await _pulsar(app, pilot, "#no")
        assert servicio_service.instalado()

        await _pulsar(app, pilot, "#remove-service")
        await _pulsar(app, pilot, "#yes")
        assert not servicio_service.instalado()
        assert "Servicio quitado" in _info(app)
        assert not _deshabilitado(app, "#install-service")


async def test_al_abrir_se_ve_la_situacion_del_servicio(connection, systemd, agente_externo):
    servicio_service.instalar()
    systemd.salidas = {"is-active": "active\n", "is-enabled": "enabled\n"}
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)

        assert _situacion(app) == [
            "Servicio: en marcha",
            "Arranque automático: sí",
            "Agente: responde",
        ]


async def test_linger_muestra_el_valor_real_y_solo_cambia_al_pulsarlo(connection, systemd):
    systemd.salidas["Linger"] = "yes\n"
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)
        assert app.screen.query_one("#linger", Switch).value is True
        assert not any("disable-linger" in orden for orden in systemd.ordenes)

        systemd.salidas["Linger"] = "no\n"
        await _pulsar(app, pilot, "#linger")
        assert sum("disable-linger" in orden for orden in systemd.ordenes) == 1
        assert app.screen.query_one("#linger", Switch).value is False


async def test_si_linger_falla_el_interruptor_vuelve_a_su_sitio(connection, systemd):
    systemd.fallos["enable-linger"] = "Access denied"
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)
        await _pulsar(app, pilot, "#linger")

        assert "Access denied" in _info(app)
        assert app.screen.query_one("#linger", Switch).value is False


async def test_no_se_puede_cerrar_a_mitad_de_una_instalacion(connection, monkeypatch):
    seguir = threading.Event()
    monkeypatch.setattr(servicio_service, "instalar", seguir.wait)
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await _abrir_servicio(app, pilot)
        await pilot.click("#install-service")
        await pilot.press("escape")
        assert type(app.screen).__name__ == "ServiceScreen"

        seguir.set()
        await _esperar(app, pilot)
        await pilot.press("escape")
        assert type(app.screen).__name__ == "MainScreen"


async def test_en_una_terminal_de_80_columnas_caben_los_botones(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=(80, 24)) as pilot:
        await _abrir_servicio(app, pilot)
        await _pulsar(app, pilot, "#install-service")

        assert "Servicio instalado" in _info(app)


async def test_el_panel_muestra_el_servicio_y_que_hay_otro_agente_en_marcha(
    connection, systemd, agente_externo
):
    servicio_service.instalar()
    systemd.salidas = {"is-active": "active\n", "is-enabled": "enabled\n", "Linger": "yes\n"}
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("escape")
        await _esperar(app, pilot)

        assert app.screen.query_one("#agente", Static).content.plain.splitlines()[1:] == [
            "Agente   ● en marcha",
            "Servicio ● en marcha",
            "Arranque con el PC",
        ]


@pytest.mark.parametrize("hay_agente", [True, False])
def test_main_solo_arranca_servidores_si_no_hay_otro_agente(monkeypatch, hay_agente):
    creadas = []
    monkeypatch.setattr(server, "Servidores", ServidoresFalsos)
    monkeypatch.setattr(servicio_service, "agente_en_marcha", lambda: hay_agente)
    monkeypatch.setattr(SysmoteApp, "run", lambda app: creadas.append(app))

    tui_app.main()

    assert (creadas[0].servidores is None) is hay_agente
    creadas[0].connection.close()
