"""El historial de notificaciones y sus rutas."""

import pytest
from fastapi.testclient import TestClient

from sysmote.main import app
from sysmote.models.accion import DatosAccion
from sysmote.repositories import ejecucion_repository, usuario_repository
from sysmote.services import (
    auth_service,
    cuadricula_service,
    notificacion_service,
    password_service,
)
from sysmote.services.notificacion_error import NotificacionError


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def _guardar(connection, mensaje: str, origen: str = "manual", fecha: str = "2027-01-01") -> int:
    cursor = connection.execute(
        "INSERT INTO notificacion (usuario_id, origen, titulo, mensaje, fecha) "
        "VALUES (1, ?, 'Aviso', ?, ?)",
        (origen, mensaje, f"{fecha}T12:00:00+00:00"),
    )
    connection.commit()
    return cursor.lastrowid


def _mensajes(client, **filtros) -> list[str]:
    respuesta = client.get("/notificaciones", params=filtros)
    assert respuesta.status_code == 200, respuesta.text
    return [n["mensaje"] for n in respuesta.json()["notificaciones"]]


def test_un_aviso_manual_queda_sin_leer_en_el_historial(client, connection):
    notificacion_service.crear_manual(connection, "  Compilación terminada\n")

    [aviso] = client.get("/notificaciones").json()["notificaciones"]

    assert aviso.pop("fecha").endswith("+00:00")
    assert aviso == {
        "id": 1,
        "origen": "manual",
        "regla_id": None,
        "ejecucion_id": None,
        "titulo": "Aviso del PC",
        "mensaje": "Compilación terminada",
        "leida": False,
    }


@pytest.mark.parametrize("mensaje", ["", "  \n", "x" * 1001])
def test_un_mensaje_vacio_o_demasiado_largo_se_rechaza(client, connection, mensaje):
    with pytest.raises(NotificacionError, match="mensaje"):
        notificacion_service.crear_manual(connection, mensaje)

    assert _mensajes(client) == []


def test_sin_cuenta_no_se_guarda_ningun_aviso(connection):
    with pytest.raises(NotificacionError, match="cuenta"):
        notificacion_service.crear_manual(connection, "hola")


def test_los_filtros_se_combinan_y_lo_mas_reciente_va_primero(client, connection):
    _guardar(connection, "copia hecha", fecha="2027-01-01")
    leido = _guardar(connection, "CPU alta", origen="regla", fecha="2027-01-02")
    _guardar(connection, "RAM alta", origen="regla", fecha="2027-01-03")
    client.patch(f"/notificaciones/{leido}", json={"leida": True})

    assert _mensajes(client) == ["RAM alta", "CPU alta", "copia hecha"]
    assert _mensajes(client, origen="regla") == ["RAM alta", "CPU alta"]
    assert _mensajes(client, leida="true") == ["CPU alta"]
    assert _mensajes(client, q="ALTA", leida="false") == ["RAM alta"]
    assert _mensajes(client, q="aviso") == ["RAM alta", "CPU alta", "copia hecha"]


def test_las_fechas_se_comparan_en_utc_e_incluyen_los_limites(client, connection):
    _guardar(connection, "antes", fecha="2027-01-01")
    _guardar(connection, "justo", fecha="2027-01-02")
    _guardar(connection, "después", fecha="2027-01-03")
    las_12_utc = "2027-01-02T14:00:00+02:00"

    assert _mensajes(client, desde=las_12_utc) == ["después", "justo"]
    assert _mensajes(client, hasta=las_12_utc) == ["justo", "antes"]


def test_los_comodines_de_la_busqueda_son_texto_normal(client, connection):
    for mensaje in ("disco al 90 %", "copia_final", "ruta a\\b", "otro"):
        _guardar(connection, mensaje)

    assert _mensajes(client, q="%") == ["disco al 90 %"]
    assert _mensajes(client, q="_") == ["copia_final"]
    assert _mensajes(client, q="\\") == ["ruta a\\b"]


@pytest.mark.parametrize("filtro", [{"origen": "otro"}, {"desde": "2027-01-02T12:00:00"}])
def test_un_filtro_mal_escrito_da_422(client, filtro):
    assert client.get("/notificaciones", params=filtro).status_code == 422


def test_marcar_y_borrar(client, connection):
    primero, segundo = _guardar(connection, "uno"), _guardar(connection, "dos")

    assert client.patch(f"/notificaciones/{primero}", json={"leida": True}).json()["leida"] is True
    assert (
        client.patch(f"/notificaciones/{primero}", json={"leida": False}).json()["leida"] is False
    )
    assert client.delete(f"/notificaciones/{primero}").status_code == 204
    assert _mensajes(client) == ["dos"]
    for respuesta in (
        client.patch(f"/notificaciones/{primero}", json={"leida": True}),
        client.delete(f"/notificaciones/{primero}"),
    ):
        assert respuesta.status_code == 404
        assert respuesta.json()["error"] == "notificacion_desconocida"

    assert client.delete("/notificaciones").status_code == 204
    assert _mensajes(client) == []
    assert _guardar(connection, "tres") > segundo


def test_un_aviso_se_conserva_al_borrar_la_accion_que_lo_causo(client, connection):
    accion = cuadricula_service.crear_accion(connection, 1, DatosAccion(nombre="a", comando="ls"))
    ejecucion = ejecucion_repository.crear(connection, accion, "abc")
    aviso = _guardar(connection, "ha terminado", origen="accion")
    connection.execute("UPDATE notificacion SET ejecucion_id = ? WHERE id = ?", (ejecucion, aviso))
    connection.commit()

    client.delete(f"/acciones/{accion.id}")

    [guardado] = client.get("/notificaciones").json()["notificaciones"]
    assert guardado["ejecucion_id"] is None


def test_las_rutas_exigen_sesion():
    anonimo = TestClient(app)

    assert anonimo.get("/notificaciones").status_code == 401
    assert anonimo.patch("/notificaciones/1", json={"leida": True}).status_code == 401
    assert anonimo.delete("/notificaciones/1").status_code == 401
    assert anonimo.delete("/notificaciones").status_code == 401
