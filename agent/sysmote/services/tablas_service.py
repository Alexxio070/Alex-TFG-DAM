"""Contenido de la base de datos para verlo en la TUI, sin los datos que dan acceso."""

import sqlite3

from sysmote.repositories import esquema_repository

MAXIMO_FILAS = 50

OCULTO = "••••"

_COLUMNAS_OCULTAS = {
    ("usuario", "hash_contrasena"),
    ("sesion", "hash_token"),
    ("codigo_registro", "hash_codigo"),
    # Con este identificador se recoge el token cuando se aprueba el login.
    ("solicitud_login", "id"),
}


def listar(connection: sqlite3.Connection) -> list[dict]:
    """Devuelve `nombre`, `total`, `columnas` y las últimas `filas` de cada tabla."""
    return [
        {
            "nombre": tabla,
            "total": esquema_repository.contar(connection, tabla),
            "columnas": esquema_repository.columnas(connection, tabla),
            "filas": [
                {
                    columna: OCULTO if (tabla, columna) in _COLUMNAS_OCULTAS else valor
                    for columna, valor in fila.items()
                }
                for fila in esquema_repository.ultimas_filas(connection, tabla, MAXIMO_FILAS)
            ],
        }
        for tabla in esquema_repository.tablas(connection)
    ]
