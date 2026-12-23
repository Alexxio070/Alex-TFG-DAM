"""El comando `sysmote`: abrir la TUI o ejecutar el agente sin ella."""

import signal
import socket
from functools import partial

import pytest
from typer.testing import CliRunner

from sysmote import server
from sysmote.cli import app
from sysmote.server import Servidores
from sysmote.tui import app as tui_app


@pytest.fixture(autouse=True)
def restaurar_sigterm():
    anterior = signal.getsignal(signal.SIGTERM)
    yield
    signal.signal(signal.SIGTERM, anterior)


def test_sin_argumentos_abre_la_tui(monkeypatch):
    abierta = []
    monkeypatch.setattr(tui_app, "main", lambda: abierta.append(True))

    assert CliRunner().invoke(app, []).exit_code == 0
    assert abierta == [True]


def test_help_muestra_serve_sin_abrir_la_tui(monkeypatch):
    monkeypatch.setattr(tui_app, "main", lambda: pytest.fail("no debe abrir la TUI"))

    resultado = CliRunner().invoke(app, ["--help"])

    assert resultado.exit_code == 0
    assert "serve" in resultado.output


def test_serve_arranca_los_servidores_y_los_para_con_sigterm(monkeypatch):
    llamadas = []

    class ServidoresFalsos:
        def iniciar(self):
            llamadas.append("iniciar")

        def detener(self):
            llamadas.append("detener")

        def estado(self):
            signal.raise_signal(signal.SIGTERM)

    monkeypatch.setattr(server, "Servidores", ServidoresFalsos)
    monkeypatch.setattr(tui_app, "main", lambda: pytest.fail("no debe abrir la TUI"))

    assert CliRunner().invoke(app, ["serve"]).exit_code == 0
    assert llamadas == ["iniciar", "detener"]


def test_serve_sale_con_error_si_el_puerto_esta_ocupado(monkeypatch):
    with socket.socket() as ocupado:
        ocupado.bind(("127.0.0.1", 0))
        ocupado.listen()
        puerto = ocupado.getsockname()[1]
        monkeypatch.setattr(
            server,
            "Servidores",
            partial(Servidores, puerto_https=0, puerto_interno=puerto, con_iroh=False),
        )

        resultado = CliRunner().invoke(app, ["serve"])

    assert resultado.exit_code == 1
    assert "no se pudo abrir el puerto" in resultado.output
