"""La cuadrícula de Inicio de la app: carpetas, acciones rápidas y el orden de todo ello."""

import sqlite3
from collections.abc import Iterator
from contextlib import contextmanager

from sysmote.models.accion import (
    Accion,
    DatosAccion,
    DatosGrupo,
    Elemento,
    ElementoAccion,
    ElementoGrupo,
    Grupo,
)
from sysmote.repositories import accion_repository, grupo_repository
from sysmote.services.accion_error import AccionError

MAXIMO_ELEMENTOS = 40
"""Carpetas y acciones sueltas; el mismo límite que la app."""


@contextmanager
def _transaccion(connection: sqlite3.Connection) -> Iterator[None]:
    """Guarda todos los cambios o ninguno. Lo único que la base de datos rechaza es un nombre repetido."""
    try:
        with connection:
            yield
    except sqlite3.IntegrityError as error:
        raise AccionError(
            "nombre_repetido", "Ya hay otra con ese nombre en el mismo sitio"
        ) from error


def exigir_accion(connection: sqlite3.Connection, accion_id: int) -> Accion:
    """Devuelve la acción o lanza `accion_desconocida`."""
    accion = accion_repository.obtener(connection, accion_id)
    if accion is None:
        raise AccionError("accion_desconocida", "Esa acción ya no existe")
    return accion


def exigir_grupo(connection: sqlite3.Connection, grupo_id: int) -> Grupo:
    """Devuelve la carpeta o lanza `grupo_desconocido`."""
    grupo = grupo_repository.obtener(connection, grupo_id)
    if grupo is None:
        raise AccionError("grupo_desconocido", "Esa carpeta ya no existe")
    return grupo


def _exigir_que_quepan(total: int) -> None:
    if total > MAXIMO_ELEMENTOS:
        raise AccionError("cuadricula_llena", f"No caben más de {MAXIMO_ELEMENTOS} botones")


def _elementos(connection: sqlite3.Connection) -> list[Elemento]:
    """Devuelve la cuadrícula actual, en su orden."""
    acciones = accion_repository.listar(connection)
    sueltas = [accion for accion in acciones if accion.grupo_id is None]
    return [
        ElementoAccion(id=elemento.id)
        if isinstance(elemento, Accion)
        else ElementoGrupo(
            id=elemento.id, acciones=[a.id for a in acciones if a.grupo_id == elemento.id]
        )
        for elemento in sorted(
            [*sueltas, *grupo_repository.listar(connection)], key=lambda e: e.orden
        )
    ]


def _colocar(connection: sqlite3.Connection, elementos: list[Elemento]) -> None:
    for orden, elemento in enumerate(elementos):
        if isinstance(elemento, ElementoAccion):
            accion_repository.colocar(connection, elemento.id, None, orden)
            continue
        grupo_repository.colocar(connection, elemento.id, orden)
        for posicion, accion_id in enumerate(elemento.acciones):
            accion_repository.colocar(connection, accion_id, elemento.id, posicion)


def _ids(elementos: list[Elemento]) -> tuple[list[int], list[int]]:
    """Devuelve los ids de las carpetas y los de todas las acciones, ordenados para compararlos."""
    grupos, acciones = [], []
    for elemento in elementos:
        if isinstance(elemento, ElementoGrupo):
            grupos.append(elemento.id)
            acciones.extend(elemento.acciones)
        else:
            acciones.append(elemento.id)
    return sorted(grupos), sorted(acciones)


def ordenar(connection: sqlite3.Connection, elementos: list[Elemento]) -> None:
    """Guarda la cuadrícula completa: el orden y qué acciones hay en cada carpeta.

    Raises:
        AccionError: `cuadricula_cambiada` si no son exactamente los elementos que hay guardados.
    """
    actuales = _elementos(connection)
    if _ids(elementos) != _ids(actuales):
        raise AccionError("cuadricula_cambiada", "Los botones han cambiado: vuelve a cargarlos")
    if len(elementos) > len(actuales):
        _exigir_que_quepan(len(elementos))
    with _transaccion(connection):
        _colocar(connection, elementos)


def listar_grupos(connection: sqlite3.Connection) -> list[Grupo]:
    """Devuelve las carpetas en su orden."""
    return grupo_repository.listar(connection)


def crear_grupo(connection: sqlite3.Connection, usuario_id: int, datos: DatosGrupo) -> Grupo:
    """Crea una carpeta vacía al final de la cuadrícula.

    Con la cuadrícula llena cabe una más: la app la crea para meter en ella dos acciones sueltas.
    """
    elementos = _elementos(connection)
    _exigir_que_quepan(len(elementos))
    with _transaccion(connection):
        _colocar(connection, elementos)
        grupo_id = grupo_repository.crear(connection, usuario_id, datos, len(elementos))
    return exigir_grupo(connection, grupo_id)


def editar_grupo(connection: sqlite3.Connection, grupo_id: int, datos: DatosGrupo) -> Grupo:
    """Cambia el nombre y el color de una carpeta."""
    exigir_grupo(connection, grupo_id)
    with _transaccion(connection):
        grupo_repository.actualizar(connection, grupo_id, datos)
    return exigir_grupo(connection, grupo_id)


def eliminar_grupo(connection: sqlite3.Connection, grupo_id: int, mover: bool) -> None:
    """Borra una carpeta. Con `mover`, sus acciones quedan sueltas en su lugar; si no, se borran."""
    exigir_grupo(connection, grupo_id)
    elementos = []
    for elemento in _elementos(connection):
        if isinstance(elemento, ElementoGrupo) and elemento.id == grupo_id:
            if mover:
                elementos.extend(ElementoAccion(id=accion_id) for accion_id in elemento.acciones)
        else:
            elementos.append(elemento)
    _exigir_que_quepan(len(elementos))
    with _transaccion(connection):
        _colocar(connection, elementos)
        grupo_repository.eliminar(connection, grupo_id)


def listar_acciones(connection: sqlite3.Connection) -> list[Accion]:
    """Devuelve todas las acciones, sueltas y en carpetas."""
    return accion_repository.listar(connection)


def crear_accion(connection: sqlite3.Connection, usuario_id: int, datos: DatosAccion) -> Accion:
    """Crea una acción suelta al final de la cuadrícula."""
    elementos = _elementos(connection)
    _exigir_que_quepan(len(elementos) + 1)
    with _transaccion(connection):
        _colocar(connection, elementos)
        accion_id = accion_repository.crear(connection, usuario_id, datos, len(elementos))
    return exigir_accion(connection, accion_id)


def editar_accion(connection: sqlite3.Connection, accion_id: int, datos: DatosAccion) -> Accion:
    """Cambia los datos de una acción, que se queda en su sitio."""
    exigir_accion(connection, accion_id)
    with _transaccion(connection):
        accion_repository.actualizar(connection, accion_id, datos)
    return exigir_accion(connection, accion_id)


def eliminar_accion(connection: sqlite3.Connection, accion_id: int) -> None:
    """Borra una acción y su historial."""
    exigir_accion(connection, accion_id)
    with _transaccion(connection):
        accion_repository.eliminar(connection, accion_id)
