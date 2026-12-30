"""Las reglas de alerta y sus rutas."""

import pytest
from fastapi.testclient import TestClient

from sysmote.main import app
from sysmote.repositories import usuario_repository
from sysmote.services import auth_service, password_service

CPU = {
    "nombre": "CPU alta",
    "metrica": "cpu",
    "particion": None,
    "operador": "mayor",
    "umbral": 90,
    "duracion_seg": 120,
    "cooldown_seg": 600,
    "activa": True,
}


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def test_crear_editar_y_borrar(client):
    creada = client.post("/reglas", json=CPU)
    assert creada.status_code == 201
    assert creada.json() == {"id": 1, **CPU}

    disco = {**CPU, "nombre": "Casi lleno", "metrica": "disco", "particion": "/", "activa": False}
    editada = client.put("/reglas/1", json=disco)
    assert editada.status_code == 200
    assert editada.json() == {"id": 1, **disco}
    assert client.get("/reglas").json() == {"reglas": [{"id": 1, **disco}]}

    assert client.delete("/reglas/1").status_code == 204
    assert client.get("/reglas").json() == {"reglas": []}


@pytest.mark.parametrize(
    "cambio",
    [
        {"nombre": "  "},
        {"metrica": "red"},
        {"operador": "igual"},
        {"umbral": 101},
        {"umbral": -1},
        {"metrica": "temperatura", "umbral": 151},
        {"duracion_seg": -1},
        {"cooldown_seg": 59},
        {"metrica": "disco"},
        {"particion": "/"},
    ],
)
def test_una_regla_no_valida_da_422(client, cambio):
    assert client.post("/reglas", json={**CPU, **cambio}).status_code == 422
    assert client.get("/reglas").json() == {"reglas": []}


def test_una_temperatura_puede_pasar_de_100(client):
    regla = {**CPU, "metrica": "temperatura", "umbral": 105}

    assert client.post("/reglas", json=regla).status_code == 201


def test_una_regla_que_ya_no_existe_da_404(client):
    for respuesta in (client.put("/reglas/7", json=CPU), client.delete("/reglas/7")):
        assert respuesta.status_code == 404
        assert respuesta.json()["error"] == "regla_desconocida"


def test_las_rutas_exigen_sesion():
    anonimo = TestClient(app)

    assert anonimo.get("/reglas").status_code == 401
    assert anonimo.post("/reglas", json=CPU).status_code == 401
    assert anonimo.put("/reglas/1", json=CPU).status_code == 401
    assert anonimo.delete("/reglas/1").status_code == 401
