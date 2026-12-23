"""Secciones Historial y Base de datos de la TUI."""

import pytest
from textual.widgets import DataTable

from sysmote.models.accion import DatosAccion
from sysmote.repositories import ejecucion_repository, usuario_repository
from sysmote.services import cuadricula_service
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
