"""Notas del espacio compartido. La API y la TUI pasan por aquí."""

import re
import sqlite3

from sysmote.models.nota import DatosNota, Nota, OrigenNota, TipoNota
from sysmote.repositories import nota_repository
from sysmote.services.nota_error import NotaError

# Debe dar lo mismo que `findLinks` de la app (note_links.dart): un prefijo seguido de algo más que
# puntuación final. El prefijo va en modo ASCII porque en Dart `\b` no cuenta la ñ ni las tildes
# como letras.
_ENLACE = re.compile(r"""(?ai:\b(?:https?://|www\.))\S*[^\s.,;:!?)\]}"'»]""")


def _tipo(contenido: str) -> TipoNota:
    return "enlace" if _ENLACE.search(contenido) else "texto"


def _exigir(connection: sqlite3.Connection, nota_id: int) -> Nota:
    nota = nota_repository.obtener(connection, nota_id)
    if nota is None:
        raise NotaError("nota_desconocida", "Esa nota ya no existe")
    return nota


def listar(connection: sqlite3.Connection, busqueda: str | None = None) -> list[Nota]:
    """Devuelve las notas que contienen `busqueda`, o todas, con la última modificada primero."""
    return nota_repository.listar(connection, busqueda)


def crear(
    connection: sqlite3.Connection, usuario_id: int, datos: DatosNota, origen: OrigenNota
) -> Nota:
    """Crea una nota y la devuelve."""
    contenido = datos.contenido
    return _exigir(
        connection,
        nota_repository.crear(connection, usuario_id, _tipo(contenido), contenido, origen),
    )


def editar(connection: sqlite3.Connection, nota_id: int, datos: DatosNota) -> Nota:
    """Cambia el contenido de una nota y la devuelve. Si se edita a la vez, queda el último cambio."""
    _exigir(connection, nota_id)
    nota_repository.actualizar(connection, nota_id, _tipo(datos.contenido), datos.contenido)
    return _exigir(connection, nota_id)


def eliminar(connection: sqlite3.Connection, nota_id: int) -> None:
    """Borra una nota."""
    _exigir(connection, nota_id)
    nota_repository.eliminar(connection, nota_id)
