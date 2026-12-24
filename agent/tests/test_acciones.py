"""La cuadrícula de acciones rápidas: carpetas, acciones y su orden."""

import pytest
from fastapi.testclient import TestClient

from sysmote.main import app
from sysmote.repositories import usuario_repository
from sysmote.services import auth_service, cuadricula_service, password_service


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def _accion(client, nombre: str, **datos) -> int:
    respuesta = client.post("/acciones", json={"nombre": nombre, "comando": "true", **datos})
    assert respuesta.status_code == 201, respuesta.text
    return respuesta.json()["id"]


def _grupo(client, nombre: str) -> int:
    respuesta = client.post("/grupos", json={"nombre": nombre, "color": 0})
    assert respuesta.status_code == 201, respuesta.text
    return respuesta.json()["id"]


def _ordenar(client, *elementos):
    """Cada elemento es el id de una acción suelta o `(id de carpeta, [ids de sus acciones])`."""
    return client.put(
        "/orden",
        json={
            "elementos": [
                {"tipo": "accion", "id": e}
                if isinstance(e, int)
                else {"tipo": "grupo", "id": e[0], "acciones": e[1]}
                for e in elementos
            ]
        },
    )


def _cuadricula(client) -> list:
    """La cuadrícula guardada, con el mismo formato que recibe `_ordenar`."""
    acciones = client.get("/acciones").json()["acciones"]
    grupos = client.get("/grupos").json()["grupos"]
    sueltas = [(a["orden"], a["id"]) for a in acciones if a["grupo_id"] is None]
    carpetas = [
        (g["orden"], (g["id"], [a["id"] for a in acciones if a["grupo_id"] == g["id"]]))
        for g in grupos
    ]
    return [elemento for _, elemento in sorted([*sueltas, *carpetas], key=lambda par: par[0])]


def _error(respuesta) -> tuple[int, str]:
    return respuesta.status_code, respuesta.json()["error"]


def test_crear_editar_y_borrar_una_accion(client):
    accion = client.post(
        "/acciones", json={"nombre": " Copia ", "comando": "backup", "confirmar": True}
    ).json()
    assert accion == {
        "id": accion["id"],
        "grupo_id": None,
        "nombre": "Copia",
        "comando": "backup",
        "icono": "bolt",
        "confirmar": True,
        "orden": 0,
    }

    cambios = {"nombre": "Copia diaria", "comando": "backup -d", "icono": "moon"}
    editada = client.put(f"/acciones/{accion['id']}", json=cambios).json()
    assert editada == {**accion, **cambios, "confirmar": False}
    assert client.get("/acciones").json() == {"acciones": [editada]}

    assert client.delete(f"/acciones/{accion['id']}").status_code == 204
    assert client.get("/acciones").json() == {"acciones": []}


def test_crear_y_editar_una_carpeta(client):
    grupo = client.post("/grupos", json={"nombre": "Proyecto", "color": 2}).json()
    assert grupo == {"id": grupo["id"], "nombre": "Proyecto", "color": 2, "orden": 0}

    editado = client.put(f"/grupos/{grupo['id']}", json={"nombre": "Web", "color": 5}).json()
    assert editado == {**grupo, "nombre": "Web", "color": 5}
    assert client.get("/grupos").json() == {"grupos": [editado]}


def test_el_orden_y_el_contenido_de_las_carpetas_se_guardan(client):
    a, b, c = (_accion(client, nombre) for nombre in "abc")
    carpeta = _grupo(client, "Carpeta")
    assert _cuadricula(client) == [a, b, c, (carpeta, [])]

    assert _ordenar(client, (carpeta, [c, a]), b).status_code == 204
    assert _cuadricula(client) == [(carpeta, [c, a]), b]

    nueva = _accion(client, "d")
    assert _cuadricula(client) == [(carpeta, [c, a]), b, nueva]


def test_no_se_acepta_un_orden_que_no_coincide_con_lo_guardado(client):
    a, b = _accion(client, "a"), _accion(client, "b")
    for elementos in ([a], [a, b, b], [a, b, 99], [a, b, (99, [])]):
        assert _error(_ordenar(client, *elementos)) == (409, "cuadricula_cambiada")
    assert _cuadricula(client) == [a, b]


@pytest.mark.parametrize("modo", ["mover", "borrar"])
def test_borrar_una_carpeta_con_acciones(client, modo):
    a, b, c, d = (_accion(client, nombre) for nombre in "abcd")
    carpeta = _grupo(client, "Carpeta")
    _ordenar(client, a, (carpeta, [c, b]), d)

    assert client.delete(f"/grupos/{carpeta}", params={"modo": modo}).status_code == 204

    assert _cuadricula(client) == ([a, c, b, d] if modo == "mover" else [a, d])


def test_el_nombre_no_se_repite_en_el_mismo_sitio(client):
    a, b = _accion(client, "Copia"), _accion(client, "Otra")
    carpeta = _grupo(client, "Carpeta")
    repetido = {"nombre": "copia", "comando": "true"}

    assert _error(client.post("/acciones", json=repetido)) == (409, "nombre_repetido")
    assert _error(client.put(f"/acciones/{b}", json=repetido)) == (409, "nombre_repetido")
    grupo = client.post("/grupos", json={"nombre": "CARPETA", "color": 0})
    assert _error(grupo) == (409, "nombre_repetido")

    _ordenar(client, (carpeta, [a]), b)
    fuera = _accion(client, "Copia")
    borrar = client.delete(f"/grupos/{carpeta}", params={"modo": "mover"})
    assert _error(borrar) == (409, "nombre_repetido")
    assert _cuadricula(client) == [(carpeta, [a]), b, fuera]


def test_limite_de_la_cuadricula(client, monkeypatch):
    monkeypatch.setattr(cuadricula_service, "MAXIMO_ELEMENTOS", 2)
    a, carpeta = _accion(client, "a"), _grupo(client, "Carpeta")

    otra = client.post("/acciones", json={"nombre": "b", "comando": "true"})
    assert _error(otra) == (409, "cuadricula_llena")

    _ordenar(client, (carpeta, [a]))
    b = _accion(client, "b")
    _ordenar(client, (carpeta, [a, b]))
    _accion(client, "c")
    borrar = client.delete(f"/grupos/{carpeta}", params={"modo": "mover"})
    assert _error(borrar) == (409, "cuadricula_llena")


def test_con_la_cuadricula_llena_se_pueden_agrupar_dos_acciones(client, monkeypatch):
    monkeypatch.setattr(cuadricula_service, "MAXIMO_ELEMENTOS", 2)
    a, b = _accion(client, "a"), _accion(client, "b")

    carpeta = _grupo(client, "Carpeta")
    otra = client.post("/grupos", json={"nombre": "Otra", "color": 0})
    assert _error(otra) == (409, "cuadricula_llena")
    assert _ordenar(client, b, a, (carpeta, [])).status_code == 204

    assert _ordenar(client, (carpeta, [a, b])).status_code == 204
    assert _cuadricula(client) == [(carpeta, [a, b])]


@pytest.mark.parametrize(
    "cambio",
    [
        {"nombre": "  "},
        {"nombre": "x" * 51},
        {"comando": " "},
        {"comando": "a\0b"},
        {"icono": "otro"},
    ],
)
def test_datos_no_validos(client, cambio):
    respuesta = client.post("/acciones", json={"nombre": "a", "comando": "true", **cambio})
    assert _error(respuesta) == (422, "peticion_invalida")


def test_lo_que_no_existe_da_404(client):
    datos = {"nombre": "a", "comando": "true"}
    assert _error(client.put("/acciones/9", json=datos)) == (404, "accion_desconocida")
    assert _error(client.delete("/acciones/9")) == (404, "accion_desconocida")
    assert _error(client.post("/acciones/9/ejecutar", json={})) == (404, "accion_desconocida")
    grupo = client.put("/grupos/9", json={"nombre": "a", "color": 0})
    assert _error(grupo) == (404, "grupo_desconocido")
    assert _error(client.get("/ejecuciones/9")) == (404, "ejecucion_desconocida")


def test_sin_sesion_no_se_ve_ni_se_ejecuta_nada(client):
    accion_id = _accion(client, "a")
    sin_token = TestClient(app)
    for metodo, ruta in [
        ("GET", "/acciones"),
        ("GET", "/grupos"),
        ("GET", "/ejecuciones"),
        ("POST", f"/acciones/{accion_id}/ejecutar"),
        ("DELETE", f"/acciones/{accion_id}"),
    ]:
        assert sin_token.request(metodo, ruta, json={}).status_code == 401
