"""Secciones Historial y Base de datos de la TUI."""

import pytest
from textual.widgets import DataTable, Static

from sysmote.models.accion import DatosAccion
from sysmote.repositories import ejecucion_repository, esquema_repository, usuario_repository
from sysmote.services import auth_service, cuadricula_service, tablas_service
from sysmote.tui.app import SysmoteApp
from sysmote.tui.widgets.formato import fecha_local
from sysmote.tui.widgets.history_section import HistorySection

SIZE = (120, 40)


@pytest.fixture
def ejecutar(connection):
    """Apunta en el historial una ejecución terminada del comando dado."""
    usuario_repository.crear(connection, "alex", "hash")

    def _ejecutar(comando: str) -> None:
        accion = cuadricula_service.crear_accion(
            connection, 1, DatosAccion(nombre=comando[:20], comando=comando)
        )
        terminal = f"t{accion.id}"
        ejecucion_repository.crear(connection, accion, terminal)
        ejecucion_repository.terminar(connection, terminal, "correcta", 0, "")

    return _ejecutar


def _filas(app) -> list[list[str]]:
    tabla = app.screen.query_one("#history-table", DataTable)
    return [[str(celda) for celda in tabla.get_row_at(n)] for n in range(tabla.row_count)]


async def test_el_historial_muestra_las_acciones_con_la_mas_reciente_primero(connection, ejecutar):
    ejecutar("ls [bold]")
    ejecutar("cd /tmp\nls")
    app = SysmoteApp()
    async with app.run_test(size=SIZE) as pilot:
        await pilot.click("#btn-history")
        await pilot.pause()

        filas = _filas(app)
        assert [fila[1:] for fila in filas] == [["MACRO", "cd /tmp ⏎ ls"], ["MACRO", "ls [bold]"]]
        ultima = ejecucion_repository.listar(connection, None)[0]
        assert filas[0][0] == fecha_local(ultima.inicio)


async def test_el_historial_se_actualiza_mientras_se_ve(ejecutar):
    app = SysmoteApp()
    async with app.run_test(size=SIZE) as pilot:
        await pilot.click("#btn-history")
        await pilot.pause()
        assert _filas(app) == []

        ejecutar("ls")
        app.screen.query_one(HistorySection).refrescar()
        assert [fila[2] for fila in _filas(app)] == ["ls"]


def _celdas(app) -> list[str]:
    return [
        str(celda)
        for tabla in app.screen.query("#db-scroll DataTable").results(DataTable)
        for n in range(tabla.row_count)
        for celda in tabla.get_row_at(n)
    ]


async def test_se_ven_todas_las_tablas_con_sus_datos_al_dia(connection, ejecutar):
    ejecutar("echo [bold]\n" + "x" * 100)
    app = SysmoteApp()
    async with app.run_test(size=SIZE) as pilot:
        await pilot.click("#btn-database")
        await pilot.pause()
        nombres = [str(titulo.content) for titulo in app.screen.query(".db-name").results(Static)]
        assert [n.split(" · ")[0] for n in nombres] == esquema_repository.tablas(connection)
        assert "ejecucion · 1 fila" in nombres
        assert any(c.startswith("echo [bold] ⏎ xxx") and c.endswith("…") for c in _celdas(app))

        ejecutar("nuevo")
        await pilot.click("#btn-history")
        await pilot.click("#btn-database")
        await pilot.pause()
        assert "nuevo" in _celdas(app)
        assert len(app.screen.query(".db-name")) == len(nombres)


def test_solo_se_leen_las_ultimas_filas(connection, ejecutar, monkeypatch):
    monkeypatch.setattr(tablas_service, "MAXIMO_FILAS", 2)
    for comando in ("uno", "dos", "tres"):
        ejecutar(comando)

    ejecucion = next(t for t in tablas_service.listar(connection) if t["nombre"] == "ejecucion")

    assert ejecucion["total"] == 3
    assert [fila["comando"] for fila in ejecucion["filas"]] == ["tres", "dos"]


def test_no_se_ven_los_datos_que_dan_acceso(connection):
    codigo, _ = auth_service.abrir_registro(connection)
    auth_service.registrar(connection, codigo, "alex", "Clave1", "Pixel 8")
    auth_service.login(connection, "alex", "Clave1", "Otro", "test")

    visto = {
        (tabla["nombre"], columna): valor
        for tabla in tablas_service.listar(connection)
        for fila in tabla["filas"]
        for columna, valor in fila.items()
    }

    assert visto["solicitud_login", "id"] == tablas_service.OCULTO
    hashes = [valor for (_, columna), valor in visto.items() if columna.startswith("hash")]
    assert hashes == [tablas_service.OCULTO] * 3


async def test_los_botones_exportan_y_dicen_donde(connection, tmp_path):
    app = SysmoteApp()
    async with app.run_test(size=SIZE) as pilot:
        await pilot.click("#btn-database")
        await pilot.pause()
        await pilot.click("#export-data")
        await pilot.click("#export-schema")
        await pilot.pause()

        archivos = [*tmp_path.glob("sysmote-datos-*.json"), *tmp_path.glob("sysmote-estructura-*")]
        assert len(archivos) == 2
        assert [aviso.message for aviso in app._notifications] == [
            f"Exportado en {ruta}" for ruta in archivos
        ]


async def test_si_no_se_puede_escribir_lo_dice(connection, tmp_path, monkeypatch):
    monkeypatch.setenv("HOME", str(tmp_path / "no-existe"))
    app = SysmoteApp()
    async with app.run_test(size=SIZE) as pilot:
        await pilot.click("#btn-database")
        await pilot.pause()
        await pilot.click("#export-data")
        await pilot.pause()

        assert [aviso.severity for aviso in app._notifications] == ["error"]
