"""Las notas del espacio compartido y sus rutas."""

import pytest
from fastapi.testclient import TestClient

from sysmote import database
from sysmote.main import app
from sysmote.models.nota import MAXIMO_CONTENIDO, DatosNota
from sysmote.repositories import usuario_repository
from sysmote.services import auth_service, nota_service, password_service


@pytest.fixture
def client(connection):
    """Cliente con la sesión del usuario ya iniciada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    token = auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")["token"]
    return TestClient(app, headers={"Authorization": f"Bearer {token}"})


def _contenidos(client, **parametros) -> list[str]:
    return [n["contenido"] for n in client.get("/notas", params=parametros).json()["notas"]]


def test_crear_editar_y_borrar(client):
    respuesta = client.post("/notas", json={"contenido": "  comprar pan\n"})
    assert respuesta.status_code == 201
    creada = respuesta.json()
    assert creada == {
        "id": 1,
        "tipo": "texto",
        "contenido": "comprar pan",
        "origen": "movil",
        "creado_en": creada["creado_en"],
        "actualizado_en": creada["creado_en"],
    }

    respuesta = client.put("/notas/1", json={"contenido": "ver https://a.es"})
    assert respuesta.status_code == 200
    editada = respuesta.json()
    assert editada["actualizado_en"] > creada["actualizado_en"]
    assert editada == {
        **creada,
        "tipo": "enlace",
        "contenido": "ver https://a.es",
        "actualizado_en": editada["actualizado_en"],
    }
    assert client.get("/notas").json() == {"notas": [editada]}

    assert client.delete("/notas/1").status_code == 204
    assert client.get("/notas").json() == {"notas": []}


def test_una_nota_del_pc_se_ve_en_el_movil_y_conserva_su_origen_al_editarla(client, connection):
    nota_service.crear(connection, 1, DatosNota(contenido="desde el PC"), "pc")

    assert client.get("/notas").json()["notas"][0]["origen"] == "pc"
    assert client.put("/notas/1", json={"contenido": "cambiada"}).json()["origen"] == "pc"


def test_si_los_dos_lados_editan_la_misma_queda_el_ultimo_cambio(client, connection):
    client.post("/notas", json={"contenido": "original"})

    client.put("/notas/1", json={"contenido": "del móvil"})
    nota_service.editar(connection, 1, DatosNota(contenido="del PC"))

    assert _contenidos(client) == ["del PC"]


def test_la_ultima_modificada_sale_primero(client):
    for contenido in ("uno", "dos", "tres"):
        client.post("/notas", json={"contenido": contenido})
    client.put("/notas/1", json={"contenido": "uno editado"})

    assert _contenidos(client) == ["uno editado", "tres", "dos"]


def test_la_busqueda_no_distingue_mayusculas_y_toma_los_comodines_como_texto(client):
    for contenido in ("Reiniciar NGINX", "disco al 100%", "disco al 1000"):
        client.post("/notas", json={"contenido": contenido})

    assert _contenidos(client, q="nginx") == ["Reiniciar NGINX"]
    assert _contenidos(client, q="100%") == ["disco al 100%"]
    assert _contenidos(client, q="nada") == []
    assert len(_contenidos(client, q="")) == 3


# Los mismos casos que App-movil/test/note_links_test.dart: la app y el agente deben coincidir.
@pytest.mark.parametrize(
    ("contenido", "tipo"),
    [
        ("https://flutter.dev/docs", "enlace"),
        ("mira http://a.com/x y también www.dart.dev para más", "enlace"),
        ("Visita https://ejemplo.com/a, (o https://b.org/c).", "enlace"),
        ("ver https://x.es ya", "enlace"),
        ("solo https:// o www. nada más", "texto"),
        ("Llamar al técnico para el router", "texto"),
        ("awww.nada.com", "texto"),
        ("HTTPS://X.ES", "enlace"),
        ("ñwww.a.com", "enlace"),
        ("_www.a.com", "texto"),
        ("httpſ://a.com", "texto"),
        ("https://...", "texto"),
        ("www.,https://a.com", "enlace"),
    ],
)
def test_el_tipo_se_deduce_del_contenido(client, contenido, tipo):
    assert client.post("/notas", json={"contenido": contenido}).json()["tipo"] == tipo


@pytest.mark.parametrize("contenido", ["", " \n ", "x" * (MAXIMO_CONTENIDO + 1), None])
def test_un_contenido_no_valido_da_422_y_no_cambia_nada(client, contenido):
    client.post("/notas", json={"contenido": "original"})

    for respuesta in (
        client.post("/notas", json={"contenido": contenido}),
        client.put("/notas/1", json={"contenido": contenido}),
    ):
        assert respuesta.status_code == 422
        assert respuesta.json()["error"] == "peticion_invalida"
    assert _contenidos(client) == ["original"]


def test_un_texto_que_no_es_unicode_valido_da_422(client):
    respuesta = client.post("/notas", content=b'{"contenido": "\\ud800"}')

    assert respuesta.status_code == 422


def test_cabe_una_nota_de_la_longitud_maxima(client):
    contenido = "ñ" * MAXIMO_CONTENIDO

    assert client.post("/notas", json={"contenido": contenido}).status_code == 201
    assert _contenidos(client) == [contenido]


def test_una_nota_que_ya_no_existe_da_404(client):
    for respuesta in (
        client.put("/notas/7", json={"contenido": "x"}),
        client.delete("/notas/7"),
    ):
        assert respuesta.status_code == 404
        assert respuesta.json()["error"] == "nota_desconocida"


def test_las_rutas_exigen_sesion():
    anonimo = TestClient(app)

    assert anonimo.get("/notas").status_code == 401
    assert anonimo.post("/notas", json={"contenido": "x"}).status_code == 401
    assert anonimo.put("/notas/1", json={"contenido": "x"}).status_code == 401
    assert anonimo.delete("/notas/1").status_code == 401


def test_una_base_que_ya_existia_recibe_la_tabla_sin_perder_datos(connection):
    usuario_repository.crear(connection, "alex", "hash")
    connection.execute("DROP TABLE nota")
    connection.commit()

    actualizada = database.connect()

    assert nota_service.listar(actualizada) == []
    assert nota_service.crear(actualizada, 1, DatosNota(contenido="x"), "pc").id == 1
    assert usuario_repository.obtener_por_nombre(actualizada, "alex") is not None
    actualizada.close()
