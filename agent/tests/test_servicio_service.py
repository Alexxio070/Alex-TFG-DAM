"""El servicio systemd de usuario, sin ejecutar nunca systemctl ni loginctl de verdad."""

import configparser
import os
import shutil
import socket
import sys

import pytest

from sysmote import rutas
from sysmote.services import servicio_service
from sysmote.services.servicio_service import ServicioError

ejecutar_real = servicio_service._ejecutar


@pytest.fixture
def ejecutable(tmp_path, monkeypatch):
    """Un comando `sysmote` en una carpeta con espacios, como si se hubiera abierto la TUI con él."""
    ruta = tmp_path / "mi carpeta" / "sysmote"
    ruta.parent.mkdir()
    ruta.touch(mode=0o755)
    monkeypatch.setattr(sys, "argv", [str(ruta)])
    return ruta


def test_la_unidad_ejecuta_serve_se_reinicia_si_falla_y_arranca_con_el_usuario():
    unidad = configparser.ConfigParser()
    unidad.optionxform = str
    unidad.read_string(servicio_service.texto_unidad("/home/alex/mi carpeta/sysmote"))

    assert unidad["Service"]["ExecStart"] == '"/home/alex/mi carpeta/sysmote" serve'
    assert unidad["Service"]["Restart"] == "on-failure"
    assert unidad["Install"]["WantedBy"] == "default.target"
    assert "User" not in unidad["Service"]


def test_instalar_escribe_la_unidad_y_la_activa(ejecutable, systemd):
    servicio_service.instalar()

    assert rutas.UNIDAD_PATH.read_text() == servicio_service.texto_unidad(str(ejecutable))
    assert servicio_service.instalado()
    assert systemd.ordenes == [
        "systemctl --user daemon-reload",
        "systemctl --user enable --now sysmote.service",
    ]


def test_instalar_sin_el_comando_sysmote_no_toca_nada(monkeypatch, systemd):
    monkeypatch.setattr(sys, "argv", ["/no/existe/sysmote"])

    with pytest.raises(ServicioError, match="No se encuentra el comando"):
        servicio_service.instalar()

    assert not servicio_service.instalado()
    assert systemd.ordenes == []


def test_un_fallo_de_systemctl_llega_con_su_mensaje(ejecutable, systemd):
    systemd.fallos["enable"] = "Failed to connect to bus\n"

    with pytest.raises(ServicioError, match="Failed to connect to bus"):
        servicio_service.instalar()


def test_quitar_para_el_servicio_y_borra_la_unidad(ejecutable, systemd):
    servicio_service.instalar()
    systemd.ordenes.clear()

    servicio_service.quitar()

    assert not servicio_service.instalado()
    assert systemd.ordenes == [
        "systemctl --user disable --now sysmote.service",
        "systemctl --user daemon-reload",
    ]


def test_si_no_se_puede_parar_la_unidad_se_conserva(ejecutable, systemd):
    servicio_service.instalar()
    systemd.fallos["disable"] = "error"

    with pytest.raises(ServicioError):
        servicio_service.quitar()

    assert servicio_service.instalado()


def test_estado_devuelve_lo_que_dice_systemd(systemd):
    systemd.salidas = {"is-active": "active\n", "is-enabled": "enabled\n"}

    assert servicio_service.estado() == {"activo": "active", "arranque": "enabled"}


def test_linger_se_lee_y_se_cambia_solo_para_el_propio_usuario(systemd):
    uid = os.getuid()
    assert servicio_service.linger_activo() is False
    systemd.salidas["Linger"] = "yes\n"
    assert servicio_service.linger_activo() is True
    systemd.ordenes.clear()

    servicio_service.cambiar_linger(True)
    servicio_service.cambiar_linger(False)

    assert systemd.ordenes == [
        f"loginctl --no-ask-password enable-linger {uid}",
        f"loginctl --no-ask-password disable-linger {uid}",
    ]


def test_agente_en_marcha_detecta_si_alguien_escucha_en_el_puerto_interno(monkeypatch):
    with socket.socket() as agente:
        agente.bind(("127.0.0.1", 0))
        monkeypatch.setattr(servicio_service, "PUERTO_INTERNO", agente.getsockname()[1])
        assert servicio_service.agente_en_marcha() is False
        agente.listen()
        assert servicio_service.agente_en_marcha() is True


@pytest.mark.parametrize(
    ("instalados", "faltan"),
    [
        ({"tmux", "kitty"}, []),
        ({"tmux"}, ["una terminal gráfica (kitty, Konsole…)"]),
        ({"tmux", "xterm"}, ["una terminal gráfica (kitty, Konsole…)"]),
        ({"konsole"}, ["tmux"]),
    ],
)
def test_dependencias_que_faltan(monkeypatch, instalados, faltan):
    monkeypatch.setattr(shutil, "which", lambda nombre: nombre if nombre in instalados else None)

    assert servicio_service.dependencias_que_faltan() == faltan


def test_sin_systemd_el_error_lo_explica():
    with pytest.raises(ServicioError, match="hace falta systemd"):
        ejecutar_real("orden-que-no-existe")
