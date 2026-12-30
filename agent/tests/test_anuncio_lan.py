"""Anuncio del agente en la red local, sin mandar nada a la red."""

import asyncio
import contextlib
import logging
import socket

import pytest

from sysmote import anuncio_lan, rutas
from sysmote.services import pairing_service


@pytest.fixture(autouse=True)
def red(monkeypatch):
    """La IP del PC, que cada test puede cambiar."""
    actual = {"ip": "192.168.1.20"}
    monkeypatch.setattr(anuncio_lan, "ESPERA_SEGUNDOS", 0.01)
    monkeypatch.setattr(pairing_service, "ip_lan", lambda: actual["ip"])
    return actual


@contextlib.asynccontextmanager
async def _anunciando():
    tarea = asyncio.create_task(anuncio_lan.anunciar(8443))
    try:
        yield
    finally:
        tarea.cancel()
        await asyncio.gather(tarea, return_exceptions=True)


async def _esperar_anuncios(anuncios: list, cuantos: int) -> None:
    async with asyncio.timeout(2):
        while len(anuncios) < cuantos or anuncios[-1].servicio is None:
            await asyncio.sleep(0.005)


async def test_publica_solo_ip_puerto_y_version_y_se_retira_al_parar(anuncios):
    async with _anunciando():
        await _esperar_anuncios(anuncios, 1)
        assert not anuncios[0].cerrado

    servicio = anuncios[0].servicio
    assert anuncios[0].cerrado
    assert anuncios[0].interfaces == ["192.168.1.20"]
    assert servicio.name == "Sysmote._sysmote._tcp.local."
    assert servicio.addresses == [socket.inet_aton("192.168.1.20")]
    assert servicio.port == 8443
    assert servicio.properties == {b"v": b"1"}
    assert socket.gethostname().lower() not in servicio.server.lower()


async def test_si_cambia_la_ip_retira_el_anuncio_y_publica_el_nuevo(red, anuncios):
    async with _anunciando():
        await _esperar_anuncios(anuncios, 1)
        red["ip"] = "10.0.0.7"
        await _esperar_anuncios(anuncios, 2)

        assert anuncios[0].cerrado
        assert anuncios[1].interfaces == ["10.0.0.7"]
        assert anuncios[1].servicio.addresses == [socket.inet_aton("10.0.0.7")]


async def test_sin_red_espera_y_se_anuncia_al_volver(red, anuncios):
    red["ip"] = None
    async with _anunciando():
        await asyncio.sleep(0.05)
        assert anuncios == []
        red["ip"] = "192.168.1.20"
        await _esperar_anuncios(anuncios, 1)


async def test_si_mdns_falla_avisa_una_vez_y_lo_reintenta(monkeypatch, anuncios, caplog):
    fallos = [OSError("puerto ocupado"), OSError("puerto ocupado")]
    zeroconf = anuncio_lan.AsyncZeroconf

    def fallar_dos_veces(**opciones):
        if fallos:
            raise fallos.pop()
        return zeroconf(**opciones)

    monkeypatch.setattr(anuncio_lan, "AsyncZeroconf", fallar_dos_veces)
    with caplog.at_level(logging.WARNING):
        async with _anunciando():
            await _esperar_anuncios(anuncios, 1)

    assert fallos == []
    assert caplog.text.count("puerto ocupado") == 1


@pytest.mark.parametrize("valor", ["false", '"no"'])
async def test_se_desactiva_en_config_toml(anuncios, valor):
    rutas.CONFIG_PATH.write_text(f"[red]\nanuncio = {valor}\n")
    async with asyncio.timeout(1):
        await anuncio_lan.anunciar(8443)
    assert anuncios == []
