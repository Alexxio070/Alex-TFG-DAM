"""Exportar los datos y la estructura de la base de datos."""

import json
import sqlite3
from pathlib import Path

import pytest

from sysmote.models.accion import DatosAccion
from sysmote.repositories import ejecucion_repository, esquema_repository, usuario_repository
from sysmote.services import auth_service, cuadricula_service, exportacion_service, password_service

EXPORTADAS = {
    "usuario",
    "grupo",
    "accion_rapida",
    "ejecucion",
    "regla_alerta",
    "notificacion",
    "nota",
}


@pytest.fixture
def con_datos(connection):
    """Una cuenta con sesión abierta y una acción ejecutada."""
    usuario_repository.crear(connection, "alex", password_service.hashear("Clave1"))
    auth_service.login(connection, "alex", "Clave1", "Pixel 8", "test")
    accion = cuadricula_service.crear_accion(
        connection, 1, DatosAccion(nombre="Año", comando="echo ñ")
    )
    ejecucion_repository.crear(connection, accion, "abc")
    ejecucion_repository.terminar(connection, "abc", "correcta", 0, "ñ")
    return connection


def _modo(ruta: Path) -> int:
    return ruta.stat().st_mode & 0o777


def test_los_datos_no_incluyen_nada_de_seguridad(con_datos):
    ruta = exportacion_service.exportar_datos(con_datos)

    datos = json.loads(ruta.read_text())
    assert set(datos) == EXPORTADAS
    assert set(datos["usuario"][0]) == {"id", "nombre_usuario", "creado_en"}
    assert datos["accion_rapida"][0]["comando"] == "echo ñ"
    assert datos["ejecucion"][0]["salida"] == "ñ"
    assert datos["grupo"] == []
    assert _modo(ruta) == 0o600


def test_una_tabla_nueva_obliga_a_decidir_si_se_exporta(connection):
    tablas = set(esquema_repository.tablas(connection))
    assert tablas == EXPORTADAS | exportacion_service.TABLAS_EXCLUIDAS


def test_la_estructura_sirve_para_crear_la_misma_base(con_datos):
    carpeta = exportacion_service.exportar_estructura(con_datos)

    nueva = sqlite3.connect(":memory:")
    for nombre in ("tablas.sql", "indices.sql", "vistas.sql", "triggers.sql"):
        nueva.executescript((carpeta / nombre).read_text())
        assert _modo(carpeta / nombre) == 0o600
    for tipo in ("table", "index"):
        assert esquema_repository.sentencias(nueva, tipo) == esquema_repository.sentencias(
            con_datos, tipo
        )
    nueva.close()
    assert (carpeta / "vistas.sql").read_text() == "-- La base de datos no tiene vistas.\n"
    assert _modo(carpeta) == 0o700


def test_se_guarda_en_el_escritorio_o_en_la_carpeta_personal(connection, tmp_path):
    assert exportacion_service.exportar_datos(connection).parent == tmp_path

    config = tmp_path / ".config" / "user-dirs.dirs"
    config.parent.mkdir()
    config.write_text('# comentario\nXDG_DESKTOP_DIR="$HOME/Mi escritorio"\n')
    assert exportacion_service.exportar_estructura(connection).parent == tmp_path

    (tmp_path / "Mi escritorio").mkdir()
    assert exportacion_service.exportar_datos(connection).parent == tmp_path / "Mi escritorio"


def test_no_sobrescribe_una_exportacion_del_mismo_minuto(connection, monkeypatch):
    monkeypatch.setattr(exportacion_service, "_fecha", lambda: "20261223-2000")
    ruta = exportacion_service.exportar_datos(connection)
    ruta.write_text("anterior")

    with pytest.raises(FileExistsError):
        exportacion_service.exportar_datos(connection)
    assert ruta.read_text() == "anterior"
