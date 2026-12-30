"""Ventana «Notas» de la TUI: ver las del móvil y añadir desde el PC."""

import pytest
from textual.widgets import Static, TextArea

from sysmote.models.nota import MAXIMO_CONTENIDO, DatosNota
from sysmote.services import auth_service, nota_service
from sysmote.tui.app import SysmoteApp
from sysmote.tui.widgets.formato import una_linea

SIZE = (80, 24)


@pytest.fixture
def cuenta(connection) -> int:
    codigo, _ = auth_service.abrir_registro(connection)
    auth_service.registrar(connection, codigo, "alex", "Clave1", "Pixel 8")
    return auth_service.sesion_activa(connection).usuario_id


def _lista(app) -> str:
    return app.screen.query_one("#lista-notas", Static).content.plain


async def test_se_ven_las_notas_del_movil_y_sus_corchetes(connection, cuenta):
    nota_service.crear(connection, cuenta, DatosNota(contenido="uno [bold]x[/bold]"), "movil")
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("n")

        assert "móvil\nuno [bold]x[/bold]" in _lista(app)

        await pilot.press("n")
        assert type(app.screen).__name__ == "MainScreen"


async def test_una_nota_anadida_se_guarda_como_del_pc_y_sale_la_primera(connection, cuenta):
    nota_service.crear(connection, cuenta, DatosNota(contenido="del móvil"), "movil")
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("n", "a", *"nginx", "enter", *"fin", "ctrl+s")
        await pilot.pause()

        assert type(app.screen).__name__ == "NotesScreen"
        assert "PC\nnginx\nfin" in _lista(app).split("\n\n")[0]
        nota = nota_service.listar(connection)[0]
        assert (nota.contenido, nota.origen) == ("nginx\nfin", "pc")


@pytest.mark.parametrize("texto", ["", "  \n ", "a" * (MAXIMO_CONTENIDO + 1)])
async def test_una_nota_no_valida_avisa_y_no_cierra_el_dialogo(connection, cuenta, texto):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("n", "a")
        app.screen.query_one(TextArea).text = texto
        await pilot.press("ctrl+s")

        assert "entre 1 y 10000" in str(app.screen.query_one("#dialog-error", Static).content)
        assert app.screen.query_one(TextArea).text == texto
        assert nota_service.listar(connection) == []


async def test_escape_cancela_sin_guardar(connection, cuenta):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("n", "a", "x", "escape")

        assert "Aún no hay notas" in str(app.screen.query_one("#lista-notas", Static).content)
        assert nota_service.listar(connection) == []


async def test_los_caracteres_de_control_no_llegan_a_la_terminal(connection, cuenta):
    texto = "a\x1b]0;x\x07b\x9bc\r\nñ 👍"
    nota_service.crear(connection, cuenta, DatosNota(contenido=texto), "movil")
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("n")

        assert _lista(app).endswith("a]0;xbc\nñ 👍")
    assert una_linea(texto) == "a]0;xbc ⏎ ñ 👍"


async def test_sin_cuenta_no_se_abren(connection):
    app = SysmoteApp(connection=connection)
    async with app.run_test(size=SIZE) as pilot:
        await pilot.press("escape", "n")

        assert type(app.screen).__name__ == "MainScreen"
