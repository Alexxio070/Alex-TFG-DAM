"""La terminal remota con un tmux real, en un servidor aparte y con `/bin/sh` como shell."""

import re
import shutil
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor

import pytest
from fastapi.testclient import TestClient
from starlette.testclient import WebSocketDenialResponse
from starlette.websockets import WebSocketDisconnect

from sysmote import cierre_ventana
from sysmote.api import terminal as api_terminal
from sysmote.api.websockets import CIERRE_SIN_SESION
from sysmote.main import app
from sysmote.repositories import sesion_repository, tmux_repository, usuario_repository
from sysmote.services import auth_service, password_service, terminal_service, ventana_service

pytestmark = pytest.mark.skipif(shutil.which("tmux") is None, reason="hace falta tmux")

TAMANO = '{"columnas": 60, "filas": 20}'


@pytest.fixture(autouse=True)
def tmux(monkeypatch):
    """Shell mínimo y predecible, y ninguna sesión abierta al terminar."""
    monkeypatch.setenv("SHELL", "/bin/sh")
    monkeypatch.setenv("PS1", "$ ")
    yield
    subprocess.run(tmux_repository.orden_tmux("kill-server"), capture_output=True, check=False)


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def _abrir(client, **datos) -> str:
    respuesta = client.post("/terminales", json=datos)
    assert respuesta.status_code == 201, respuesta.text
    return respuesta.json()["id"]


def _leer_hasta(ws, texto: str) -> str:
    recibido = b""
    while texto.encode() not in recibido:
        recibido += ws.receive_bytes()
    return recibido.decode()


def _enganchar(client, terminal_id):
    return client.websocket_connect(f"/ws/terminal/{terminal_id}")


def _codigo_de_cierre(ws) -> int:
    with pytest.raises(WebSocketDisconnect) as cierre:
        while True:
            ws.receive_bytes()
    return cierre.value.code


def _esperar(condicion) -> None:
    limite = time.monotonic() + 5
    while not condicion():
        assert time.monotonic() < limite, "no se ha cumplido a tiempo"
        time.sleep(0.02)


def _captura(terminal_id) -> str:
    orden = tmux_repository.orden_tmux("capture-pane", "-p", "-t", f"={terminal_id}:")
    return subprocess.run(orden, capture_output=True, text=True, check=True).stdout


def _teclear(terminal_id, texto) -> None:
    orden = tmux_repository.orden_tmux("send-keys", "-t", f"={terminal_id}:", texto, "Enter")
    subprocess.run(orden, check=True)


def test_crear_listar_y_cerrar(client):
    assert client.get("/terminales").json() == {"terminales": []}
    primera, segunda = _abrir(client), _abrir(client)

    listadas = client.get("/terminales").json()["terminales"]
    assert {terminal["id"] for terminal in listadas} == {primera, segunda}

    assert client.delete(f"/terminales/{primera}").status_code == 204
    assert [t["id"] for t in client.get("/terminales").json()["terminales"]] == [segunda]


def test_varias_peticiones_a_la_vez_no_superan_el_maximo(client):
    maximo = terminal_service.MAXIMO_TERMINALES
    with ThreadPoolExecutor(maximo * 2) as hilos:
        codigos = list(
            hilos.map(lambda _: client.post("/terminales", json={}).status_code, range(maximo * 2))
        )

    assert sorted(codigos) == [201] * maximo + [409] * maximo
    assert len(terminal_service.listar()) == maximo


def test_el_tamano_llega_al_programa_y_se_puede_cambiar(client):
    # tmux avisa del tamaño al programa con un pequeño retraso: se consulta en bucle.
    with _enganchar(client, _abrir(client)) as ws:
        ws.send_text(TAMANO)
        ws.send_bytes(b"while sleep 0.05; do stty size; done\r")
        _leer_hasta(ws, "20 60")
        ws.send_text('{"columnas": 41, "filas": 13}')
        _leer_hasta(ws, "13 41")


def test_desconectar_no_cierra_y_al_volver_no_falta_ni_se_repite_nada(client):
    terminal_id = _abrir(client)
    contar = "i=0; while [ $i -lt 3000 ]; do echo L$i.; i=$((i+1)); done; echo FIN-$i\r"
    with _enganchar(client, terminal_id) as ws:
        ws.send_text(TAMANO)
        ws.send_bytes(contar.encode())
        _leer_hasta(ws, "L200.")

    with _enganchar(client, terminal_id) as ws:
        ws.send_text(TAMANO)
        recibido = _leer_hasta(ws, "FIN-3000")

    # La primera línea en vivo puede ir justo detrás de la secuencia que coloca el cursor.
    numeros = [int(n) for n in re.findall(r"(?:^|H)L(\d+)\.", recibido, re.MULTILINE)]
    assert numeros == list(range(3000))


def test_reenganche_con_un_programa_a_pantalla_completa(client):
    terminal_id = _abrir(client)
    _teclear(terminal_id, r"clear; echo normal; printf '\033[?1049h\033[Hcompleta'; cat")
    _esperar(lambda: _captura(terminal_id).startswith("completa"))

    with _enganchar(client, terminal_id) as ws:
        ws.send_text(TAMANO)
        recibido = _leer_hasta(ws, "completa")

    normal, completa = recibido.split("\x1b[?1049h")
    assert "normal" in normal
    assert completa.startswith("\x1b[Hcompleta")


@pytest.mark.parametrize("cierre", ["exit", "delete"])
def test_al_terminar_la_sesion_el_websocket_avisa(client, cierre):
    terminal_id = _abrir(client)
    with _enganchar(client, terminal_id) as ws:
        ws.send_text(TAMANO)
        ws.receive_bytes()
        if cierre == "exit":
            ws.send_bytes(b"exit\r")
        else:
            client.delete(f"/terminales/{terminal_id}")
        assert _codigo_de_cierre(ws) == api_terminal.CIERRE_TERMINAL_CERRADA


def test_revocar_la_sesion_corta_la_terminal_abierta_pero_no_la_cierra(
    client, connection, monkeypatch
):
    monkeypatch.setattr(api_terminal, "REVISION_SESION_SEGUNDOS", 0.05)
    terminal_id = _abrir(client)
    with _enganchar(client, terminal_id) as ws:
        ws.send_text(TAMANO)
        ws.receive_bytes()
        auth_service.cerrar_sesion(connection, sesion_repository.obtener_activa(connection))
        assert _codigo_de_cierre(ws) == CIERRE_SIN_SESION
    assert terminal_service.existe(terminal_id)


@pytest.mark.parametrize(
    "accion",
    [
        auth_service.cerrar_todas_las_sesiones,
        lambda connection: auth_service.cambiar_contrasena(connection, "Nueva123"),
    ],
    ids=["cerrar_todas", "cambiar_contrasena"],
)
def test_cerrar_todas_las_sesiones_y_cambiar_la_contrasena_cierran_las_terminales(
    client, connection, accion
):
    _abrir(client), _abrir(client)
    accion(connection)
    assert terminal_service.listar() == []


def test_websocket_sin_token_da_401_y_con_otra_terminal_404(client):
    terminal_id = _abrir(client)
    with (
        pytest.raises(WebSocketDenialResponse) as sin_token,
        _enganchar(TestClient(app), terminal_id),
    ):
        pass
    assert sin_token.value.status_code == 401
    assert sin_token.value.json()["error"] == "no_autenticado"

    with pytest.raises(WebSocketDenialResponse) as otra, _enganchar(client, "no-existe"):
        pass
    assert otra.value.status_code == 404


@pytest.mark.parametrize("mensaje", ["hola", '{"columnas": 0, "filas": 20}'])
def test_un_tamano_invalido_cierra_el_websocket(client, mensaje):
    with _enganchar(client, _abrir(client)) as ws:
        ws.send_text(mensaje)
        assert _codigo_de_cierre(ws) == api_terminal.CIERRE_MENSAJE_INVALIDO


def test_errores_de_las_rutas(client, monkeypatch):
    assert client.delete("/terminales/no-existe").json()["error"] == "terminal_desconocida"

    monkeypatch.setattr(terminal_service, "MAXIMO_TERMINALES", 1)
    _abrir(client)
    respuesta = client.post("/terminales", json={})
    assert (respuesta.status_code, respuesta.json()["error"]) == (409, "demasiadas_terminales")

    with monkeypatch.context() as sin_tmux:
        sin_tmux.setenv("PATH", "")
        respuesta = client.post("/terminales", json={})
    assert (respuesta.status_code, respuesta.json()["error"]) == (503, "tmux_no_disponible")


def test_la_ventana_solo_se_abre_si_se_pide(client, monkeypatch):
    abiertas = []
    monkeypatch.setattr(ventana_service, "abrir", lambda id_: abiertas.append(id_) or True)

    assert client.post("/terminales", json={}).json()["ventana"] is False
    con_ventana = client.post("/terminales", json={"ventana": True}).json()

    assert con_ventana["ventana"] is True
    assert abiertas == [con_ventana["id"]]


def test_lo_que_sobra_de_la_ventana_queda_vacio(client):
    _abrir(client)
    orden = tmux_repository.orden_tmux("show-options", "-gwv", "fill-character")

    assert subprocess.run(orden, capture_output=True, text=True, check=True).stdout == " \n"


@pytest.mark.parametrize(
    ("instaladas", "preferida", "elegida"),
    [
        ({"foot", "konsole"}, "", "konsole"),
        ({"foot", "konsole"}, "/usr/bin/foot", "foot"),
        ({"foot"}, "desconocida", "foot"),
        (set(), "kitty", None),
    ],
)
def test_que_terminal_grafica_se_elige(monkeypatch, instaladas, preferida, elegida):
    monkeypatch.setattr(ventana_service.shutil, "which", lambda n: n if n in instaladas else None)
    monkeypatch.setenv("TERMINAL", preferida)
    assert ventana_service._emulador() == elegida


@pytest.mark.parametrize(
    ("salida", "escritorio", "se_cierra"),
    [("0", True, True), ("0", False, False), ("1", True, False)],
)
def test_cerrar_la_ventana_cierra_la_sesion_solo_con_el_escritorio_en_pie(
    monkeypatch, salida, escritorio, se_cierra
):
    cerradas = []
    monkeypatch.setattr(cierre_ventana, "ESPERA_ESCRITORIO_SEGUNDOS", 0)
    monkeypatch.setattr(cierre_ventana.sys, "argv", ["cierre_ventana", "abc"])
    monkeypatch.setenv("EXIT_STATUS", salida)
    monkeypatch.setattr(ventana_service, "hay_escritorio", lambda: escritorio)
    monkeypatch.setattr(tmux_repository, "cerrar", cerradas.append)
    cierre_ventana.main()
    assert cerradas == (["abc"] if se_cierra else [])
