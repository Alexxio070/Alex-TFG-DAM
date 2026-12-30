"""`sysmote notify` contra el socket real del agente."""

import asyncio
import socket

import pytest
from typer.testing import CliRunner

from sysmote import rutas, socket_avisos
from sysmote.cli import app
from sysmote.models.notificacion import FiltroNotificaciones
from sysmote.repositories import notificacion_repository, usuario_repository


async def _notify(*argumentos: str):
    return await asyncio.to_thread(CliRunner().invoke, app, ["notify", *argumentos])


def _mensajes(connection) -> list[str]:
    avisos = notificacion_repository.listar(connection, FiltroNotificaciones())
    return [aviso.mensaje for aviso in avisos]


@pytest.fixture
def cuenta(connection):
    usuario_repository.crear(connection, "alex", "hash")


@pytest.fixture
async def agente():
    """El socket del agente, atendido durante el test."""
    tarea = asyncio.create_task(socket_avisos.servir())
    while not rutas.SOCKET_PATH.exists():
        assert not tarea.done(), tarea.exception()
        await asyncio.sleep(0.01)
    yield tarea
    tarea.cancel()
    await asyncio.gather(tarea, return_exceptions=True)


async def test_el_aviso_llega_al_historial(connection, cuenta, agente):
    resultado = await _notify("Compilación terminada ✓")

    assert (resultado.exit_code, resultado.output) == (0, "")
    assert _mensajes(connection) == ["Compilación terminada ✓"]


async def test_solo_el_usuario_puede_usar_el_socket(agente):
    assert rutas.SOCKET_PATH.stat().st_mode & 0o777 == 0o600
    assert rutas.SOCKET_PATH.parent.stat().st_mode & 0o777 == 0o700


async def test_un_aviso_rechazado_sale_con_error_y_su_motivo(connection, agente):
    resultado = await _notify("hola")

    assert resultado.exit_code == 1
    assert "aún no tiene cuenta" in resultado.output


async def test_sin_agente_sale_con_error():
    resultado = await _notify("hola")

    assert resultado.exit_code == 1
    assert "Comprueba que está en marcha" in resultado.output


async def test_al_parar_borra_el_socket(agente):
    agente.cancel()
    await asyncio.gather(agente, return_exceptions=True)

    assert not rutas.SOCKET_PATH.exists()


async def test_sustituye_el_socket_de_un_agente_que_no_se_cerro_bien(connection, cuenta):
    rutas.SOCKET_PATH.parent.mkdir()
    with socket.socket(socket.AF_UNIX) as abandonado:
        abandonado.bind(str(rutas.SOCKET_PATH))
    assert rutas.SOCKET_PATH.exists()

    tarea = asyncio.create_task(socket_avisos.servir())
    await asyncio.sleep(0.1)
    try:
        assert (await _notify("hola")).exit_code == 0
    finally:
        tarea.cancel()
        await asyncio.gather(tarea, return_exceptions=True)


async def test_un_segundo_agente_no_le_quita_el_socket_al_primero(connection, cuenta, agente):
    with pytest.raises(RuntimeError, match="otro agente"):
        await socket_avisos.servir()

    assert (await _notify("hola")).exit_code == 0


async def test_un_cliente_callado_no_bloquea_a_los_demas(connection, cuenta, agente, monkeypatch):
    monkeypatch.setattr(socket_avisos, "ESPERA_MENSAJE_SEGUNDOS", 0.2)
    with socket.socket(socket.AF_UNIX) as callado:
        callado.connect(str(rutas.SOCKET_PATH))

        assert (await _notify("hola")).exit_code == 0

        callado.settimeout(2)
        assert await asyncio.to_thread(callado.recv, 10) == b""
