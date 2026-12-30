"""El WebSocket de avisos, `WS /ws/events`."""

import threading
import time

import pytest
from fastapi.testclient import TestClient
from starlette.testclient import WebSocketDenialResponse
from starlette.websockets import WebSocketDisconnect

from sysmote import database
from sysmote.api import eventos
from sysmote.api.websockets import CIERRE_SIN_SESION
from sysmote.main import app
from sysmote.repositories import (
    notificacion_repository,
    sesion_repository,
    usuario_repository,
)
from sysmote.services import auth_service, notificacion_service, password_service


@pytest.fixture(autouse=True)
def sin_esperas(monkeypatch):
    monkeypatch.setattr(eventos, "INTERVALO_SEGUNDOS", 0.02)
    monkeypatch.setattr(eventos, "REVISION_SESION_SEGUNDOS", 0.02)


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def _avisar(connection, *mensajes: str) -> None:
    for mensaje in mensajes:
        notificacion_service.crear_manual(connection, mensaje)


def _recibir(ws) -> tuple[int, list[str]]:
    datos = ws.receive_json()
    return datos["ultimo"], [aviso["mensaje"] for aviso in datos["notificaciones"]]


def test_la_primera_vez_no_llega_el_historial_y_despues_llegan_los_nuevos(client, connection):
    _avisar(connection, "antiguo")

    with client.websocket_connect("/ws/events") as ws:
        assert _recibir(ws) == (1, [])

        # Desde otra conexión, como hacen `sysmote notify` y el final de una acción.
        otra = database.connect()
        _avisar(otra, "nuevo")
        otra.close()
        assert _recibir(ws) == (2, ["nuevo"])

        _avisar(connection, "otro")
        assert _recibir(ws) == (3, ["otro"])


def test_al_volver_llegan_los_pendientes_por_orden_y_sin_repetir(client, connection):
    _avisar(connection, "uno", "dos", "tres")

    with client.websocket_connect("/ws/events?desde=1") as ws:
        assert _recibir(ws) == (3, ["dos", "tres"])

    with client.websocket_connect("/ws/events?desde=3") as ws:
        assert _recibir(ws) == (3, [])


def test_los_leidos_y_los_borrados_no_se_envian_ni_reenvian_lo_anterior(client, connection):
    _avisar(connection, "uno", "dos", "tres", "cuatro")
    notificacion_repository.marcar(connection, 2, leida=True)
    notificacion_repository.eliminar(connection, 4)

    with client.websocket_connect("/ws/events?desde=1") as ws:
        assert _recibir(ws) == (4, ["tres"])
    with client.websocket_connect("/ws/events?desde=4") as ws:
        assert _recibir(ws) == (4, [])


def test_un_id_de_otra_base_de_datos_recibe_todo(client, connection):
    _avisar(connection, "uno")

    with client.websocket_connect("/ws/events?desde=50") as ws:
        assert _recibir(ws) == (1, ["uno"])


def test_con_muchos_pendientes_llegan_los_ultimos(client, connection, monkeypatch):
    monkeypatch.setattr(notificacion_repository, "MAXIMO_LISTADO", 2)
    _avisar(connection, "uno", "dos", "tres")

    with client.websocket_connect("/ws/events?desde=0") as ws:
        assert _recibir(ws) == (3, ["dos", "tres"])


@pytest.mark.parametrize(
    ("terminar_sesion", "motivo"),
    [
        (auth_service.cerrar_sesion, "no_autenticado"),
        (auth_service.desemparejar, "desemparejado"),
        (
            lambda connection, sesion: (
                connection.execute("UPDATE sesion SET caduca_en = '2020-01-01T00:00:00+00:00'")
                and connection.commit()
            ),
            "sesion_caducada",
        ),
    ],
    ids=["cerrada", "desemparejada", "caducada"],
)
def test_al_perder_la_sesion_se_cierra_con_el_motivo(client, connection, terminar_sesion, motivo):
    with client.websocket_connect("/ws/events") as ws:
        _recibir(ws)
        terminar_sesion(connection, sesion_repository.obtener_activa(connection))

        with pytest.raises(WebSocketDisconnect) as cierre:
            ws.receive_json()

    assert (cierre.value.code, cierre.value.reason) == (CIERRE_SIN_SESION, motivo)


def test_lo_que_envia_la_app_se_descarta(client, connection):
    with client.websocket_connect("/ws/events") as ws:
        _recibir(ws)
        ws.send_text("hola")
        ws.send_bytes(b"hola")

        _avisar(connection, "sigue")
        assert _recibir(ws) == (1, ["sigue"])


def test_al_desconectar_se_espera_a_la_consulta_en_marcha(client, monkeypatch):
    novedades = notificacion_service.novedades
    en_marcha = threading.Event()
    terminadas = []

    def consulta_lenta(connection, desde):
        en_marcha.set()
        time.sleep(0.2)
        # Falla si la conexión ya se ha cerrado.
        resultado = novedades(connection, desde)
        terminadas.append(resultado)
        return resultado

    monkeypatch.setattr(notificacion_service, "novedades", consulta_lenta)
    with client.websocket_connect("/ws/events") as ws:
        _recibir(ws)
        assert en_marcha.wait(5)

    assert terminadas


def test_sin_sesion_da_401():
    with (
        pytest.raises(WebSocketDenialResponse) as rechazo,
        TestClient(app).websocket_connect("/ws/events"),
    ):
        pass
    assert rechazo.value.status_code == 401
