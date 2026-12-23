"""Lectura del esquema y del contenido de la base de datos, para verlos y exportarlos."""

import sqlite3


def tablas(connection: sqlite3.Connection) -> list[str]:
    """Devuelve los nombres de las tablas, sin las internas de SQLite."""
    rows = connection.execute(
        "SELECT name FROM sqlite_schema WHERE type = 'table' AND name NOT GLOB 'sqlite_*' "
        "ORDER BY rowid"
    )
    return [row[0] for row in rows]


def filas(connection: sqlite3.Connection, tabla: str) -> list[dict]:
    """Devuelve todas las filas de una de las `tablas`, cada una con el nombre de sus columnas."""
    cursor = connection.execute(f'SELECT * FROM "{tabla}"')
    columnas = [columna[0] for columna in cursor.description]
    return [dict(zip(columnas, fila)) for fila in cursor]


def ultimas_filas(connection: sqlite3.Connection, tabla: str, limite: int) -> list[dict]:
    """Como `filas`, pero solo las últimas, con la más reciente primero."""
    cursor = connection.execute(f'SELECT * FROM "{tabla}" ORDER BY rowid DESC LIMIT ?', (limite,))
    columnas = [columna[0] for columna in cursor.description]
    return [dict(zip(columnas, fila)) for fila in cursor]


def contar(connection: sqlite3.Connection, tabla: str) -> int:
    """Devuelve cuántas filas tiene una de las `tablas`."""
    return connection.execute(f'SELECT COUNT(*) FROM "{tabla}"').fetchone()[0]


def columnas(connection: sqlite3.Connection, tabla: str) -> list[dict]:
    """Devuelve `nombre`, `tipo`, `clave_primaria`, `no_nulo` y `por_defecto` de cada columna."""
    cursor = connection.execute(
        "SELECT name AS nombre, type AS tipo, pk > 0 AS clave_primaria, "
        '"notnull" AS no_nulo, dflt_value AS por_defecto FROM pragma_table_info(?)',
        (tabla,),
    )
    claves = [columna[0] for columna in cursor.description]
    return [dict(zip(claves, fila)) for fila in cursor]


def sentencias(connection: sqlite3.Connection, tipo: str) -> list[str]:
    """Devuelve las sentencias que crean los objetos de un tipo: `table`, `index`, `view` o `trigger`.

    Los índices que SQLite crea solo no tienen sentencia y no aparecen.
    """
    rows = connection.execute(
        "SELECT sql FROM sqlite_schema WHERE type = ? AND sql IS NOT NULL "
        "AND name NOT GLOB 'sqlite_*' ORDER BY rowid",
        (tipo,),
    )
    return [row[0] for row in rows]
