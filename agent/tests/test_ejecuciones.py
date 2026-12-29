"""Ejecutar acciones rápidas con un tmux real, en un servidor aparte y con `/bin/sh` como shell."""

import shutil
import subprocess
import time
from datetime import timedelta

import pytest
from fastapi.testclient import TestClient

from sysmote.main import app
from sysmote.repositories import tmux_repository, usuario_repository
from sysmote.services import (
    auth_service,
    ejecucion_service,
    password_service,
    terminal_service,
    ventana_service,
)

pytestmark = pytest.mark.skipif(shutil.which("tmux") is None, reason="hace falta tmux")


@pytest.fixture(autouse=True)
def tmux(monkeypatch):
    """Shell mínimo y predecible, y ninguna sesión abierta al terminar."""
    monkeypatch.setenv("SHELL", "/bin/sh")
    yield
    subprocess.run(tmux_repository.orden_tmux("kill-server"), capture_output=True, check=False)


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def _accion(client, comando: str) -> int:
    datos = {"nombre": comando[:50], "comando": comando}
    return client.post("/acciones", json=datos).json()["id"]


def _ejecutar(client, comando: str, **datos) -> dict:
    respuesta = client.post(f"/acciones/{_accion(client, comando)}/ejecutar", json=datos)
    assert respuesta.status_code == 201, respuesta.text
    return respuesta.json()


def _esperar(condicion) -> None:
    limite = time.monotonic() + 10
    while not condicion():
        assert time.monotonic() < limite, "no se ha cumplido a tiempo"
        time.sleep(0.02)


def _resultado(client, ejecucion_id: int) -> dict:
    """Espera a que la ejecución termine y la devuelve."""
    ruta = f"/ejecuciones/{ejecucion_id}"
    _esperar(lambda: client.get(ruta).json()["estado"] != "en_curso")
    return client.get(ruta).json()


@pytest.mark.parametrize("comando", ["echo hola", "echo hola;", "printf 'ho'\nprintf 'la'"])
def test_una_accion_correcta_guarda_su_salida_y_cierra_la_terminal(client, comando):
    lanzada = _ejecutar(client, comando)

    ejecucion = _resultado(client, lanzada["id"])

    assert (ejecucion["estado"], ejecucion["codigo_salida"]) == ("correcta", 0)
    assert (ejecucion["comando"], ejecucion["salida"]) == (comando, "hola")
    assert ejecucion["fin"] >= ejecucion["inicio"]
    _esperar(lambda: not terminal_service.existe(lanzada["terminal"]))


def test_una_accion_que_falla_deja_su_terminal_abierta(client):
    lanzada = _ejecutar(client, "echo aviso; exit 3")

    ejecucion = _resultado(client, lanzada["id"])

    assert (ejecucion["estado"], ejecucion["codigo_salida"]) == ("error", 3)
    assert ejecucion["salida"].startswith("aviso")
    with client.websocket_connect(f"/ws/terminal/{lanzada['terminal']}") as ws:
        ws.send_text('{"columnas": 60, "filas": 20}')
        assert b"aviso" in ws.receive_bytes()


def test_el_comando_llega_al_shell_sin_cambios(client):
    comando = """a='#{pane_id} 50% \\'; echo "${a} $((40 + 2)) ${#a}"; [ $$ -gt 1 ]"""
    ejecucion = _resultado(client, _ejecutar(client, comando)["id"])
    assert (ejecucion["estado"], ejecucion["salida"]) == ("correcta", "#{pane_id} 50% \\ 42 16")


def test_si_la_mata_una_senal_consta_como_error(client):
    ejecucion = _resultado(client, _ejecutar(client, "kill -9 $$")["id"])
    assert (ejecucion["estado"], ejecucion["codigo_salida"]) == ("error", 137)


def test_ctrl_c_la_cancela_y_cierra_la_terminal(client):
    lanzada = _ejecutar(client, "echo listo; sleep 30")
    panel = f"={lanzada['terminal']}:"
    captura = tmux_repository.orden_tmux("capture-pane", "-p", "-t", panel)
    _esperar(lambda: b"listo" in subprocess.check_output(captura))

    subprocess.run(tmux_repository.orden_tmux("send-keys", "-t", panel, "C-c"), check=True)

    assert _resultado(client, lanzada["id"])["estado"] == "cancelada"
    _esperar(lambda: not terminal_service.existe(lanzada["terminal"]))


def _avisos(client) -> list[tuple]:
    avisos = client.get("/notificaciones").json()["notificaciones"]
    return [(a["origen"], a["ejecucion_id"], a["titulo"], a["mensaje"]) for a in avisos]


@pytest.mark.parametrize(
    ("comando", "mensaje"), [("true", "Ha terminado bien"), ("exit 3", "Ha fallado (código 3)")]
)
def test_avisa_al_terminar_si_se_pide(client, comando, mensaje):
    lanzada = _ejecutar(client, comando, notificar=True)

    _esperar(lambda: _avisos(client))

    assert _avisos(client) == [("accion", lanzada["id"], comando, mensaje)]


def test_no_avisa_si_no_se_pide(client):
    lanzada = _ejecutar(client, "true")
    # La terminal se cierra después del momento en el que se guardaría el aviso.
    _esperar(lambda: not terminal_service.existe(lanzada["terminal"]))

    assert _avisos(client) == []


def test_ctrl_c_no_avisa(client):
    lanzada = _ejecutar(client, "echo listo; sleep 30", notificar=True)
    panel = f"={lanzada['terminal']}:"
    captura = tmux_repository.orden_tmux("capture-pane", "-p", "-t", panel)
    _esperar(lambda: b"listo" in subprocess.check_output(captura))

    subprocess.run(tmux_repository.orden_tmux("send-keys", "-t", panel, "C-c"), check=True)
    _esperar(lambda: not terminal_service.existe(lanzada["terminal"]))

    assert _avisos(client) == []


def test_cerrar_la_terminal_a_mitad_la_deja_como_interrumpida(client, monkeypatch):
    monkeypatch.setattr(ejecucion_service, "MARGEN_APERTURA", timedelta(0))
    lanzada = _ejecutar(client, "sleep 30")
    assert client.get("/ejecuciones").json()["ejecuciones"][0]["estado"] == "en_curso"

    client.delete(f"/terminales/{lanzada['terminal']}")

    ejecucion = client.get("/ejecuciones").json()["ejecuciones"][0]
    assert (ejecucion["estado"], ejecucion["fin"]) == ("interrumpida", None)


def test_consultar_el_historial_mientras_se_abre_no_la_da_por_interrumpida(client, monkeypatch):
    abrir = tmux_repository.crear_con_comando
    vistas = []

    def abrir_consultando(*argumentos) -> None:
        vistas.extend(client.get("/ejecuciones").json()["ejecuciones"])
        abrir(*argumentos)

    monkeypatch.setattr(tmux_repository, "crear_con_comando", abrir_consultando)
    _ejecutar(client, "sleep 30")

    assert [ejecucion["estado"] for ejecucion in vistas] == ["en_curso"]


def test_solo_se_guarda_el_final_de_la_salida(client):
    ejecucion = _resultado(client, _ejecutar(client, "seq 1 3000")["id"])

    assert len(ejecucion["salida"]) == ejecucion_service.MAXIMO_SALIDA
    assert ejecucion["salida"].endswith("2999\n3000")


def test_historial_por_accion_y_borrado(client):
    primera, segunda = _ejecutar(client, "true"), _ejecutar(client, "echo dos")
    for lanzada in (primera, segunda):
        _resultado(client, lanzada["id"])

    listado = client.get("/ejecuciones").json()["ejecuciones"]
    assert [e["id"] for e in listado] == [segunda["id"], primera["id"]]
    assert listado[0]["accion"] == "echo dos"
    assert "salida" not in listado[0]

    accion_id = listado[0]["accion_id"]
    de_una = client.get("/ejecuciones", params={"accion": accion_id}).json()["ejecuciones"]
    assert [e["id"] for e in de_una] == [segunda["id"]]

    client.delete("/ejecuciones", params={"accion": accion_id})
    assert [e["id"] for e in client.get("/ejecuciones").json()["ejecuciones"]] == [primera["id"]]
    assert client.delete(f"/ejecuciones/{primera['id']}").status_code == 204
    assert client.get("/ejecuciones").json() == {"ejecuciones": []}


def test_borrar_la_accion_borra_su_historial_y_editarla_no_lo_cambia(client):
    ejecucion = _resultado(client, _ejecutar(client, "echo antes")["id"])
    ruta = f"/acciones/{ejecucion['accion_id']}"

    client.put(ruta, json={"nombre": "a", "comando": "echo después"})
    assert client.get(f"/ejecuciones/{ejecucion['id']}").json()["comando"] == "echo antes"

    client.delete(ruta)
    assert client.get("/ejecuciones").json() == {"ejecuciones": []}


def test_si_no_se_puede_abrir_no_queda_en_el_historial(client, monkeypatch):
    accion_id = _accion(client, "true")
    with monkeypatch.context() as sin_sitio:
        sin_sitio.setattr(terminal_service, "MAXIMO_TERMINALES", 0)
        respuesta = client.post(f"/acciones/{accion_id}/ejecutar", json={})
    assert (respuesta.status_code, respuesta.json()["error"]) == (409, "demasiadas_terminales")

    # tmux rechaza las órdenes de más de 16 KB.
    monkeypatch.setattr(tmux_repository, "_LIMPIAR_PANTALLA", "x" * 17000)
    respuesta = client.post(f"/acciones/{accion_id}/ejecutar", json={})
    assert (respuesta.status_code, respuesta.json()["error"]) == (500, "terminal_fallida")
    assert terminal_service.listar() == []
    assert client.get("/ejecuciones").json() == {"ejecuciones": []}


def test_la_ventana_del_pc_solo_se_abre_si_se_pide(client, monkeypatch):
    abiertas = []
    monkeypatch.setattr(ventana_service, "abrir", lambda id_: abiertas.append(id_) or True)
    ruta = f"/acciones/{_accion(client, 'sleep 30')}/ejecutar"

    assert client.post(ruta, json={}).json()["ventana"] is False
    con_ventana = client.post(ruta, json={"ventana": True}).json()

    assert con_ventana["ventana"] is True
    assert abiertas == [con_ventana["terminal"]]
