"""Exportar los datos o la estructura de la base de datos a archivos en el escritorio.

Los datos incluyen los comandos guardados y su salida, así que los archivos solo los puede leer el
usuario.
"""

import json
import os
import re
import sqlite3
from datetime import datetime
from pathlib import Path

from sysmote.repositories import esquema_repository

TABLAS_EXCLUIDAS = {"sesion", "intento_login", "solicitud_login", "codigo_registro"}
"""Datos de seguridad, sin utilidad fuera del agente."""

_COLUMNAS_EXCLUIDAS = {"hash_contrasena"}

_ARCHIVOS_ESTRUCTURA = {
    "tablas.sql": ("table", "tablas"),
    "indices.sql": ("index", "índices"),
    "vistas.sql": ("view", "vistas"),
    "triggers.sql": ("trigger", "triggers"),
}


def _carpeta_destino() -> Path:
    # xdg-user-dirs guarda aquí dónde está el escritorio, que cambia con el idioma.
    archivo = Path.home() / ".config" / "user-dirs.dirs"
    if archivo.exists():
        linea = re.search(r'^XDG_DESKTOP_DIR="(.+)"', archivo.read_text(), re.MULTILINE)
        if linea:
            escritorio = Path(linea[1].replace("$HOME", str(Path.home())))
            if escritorio.is_dir():
                return escritorio
    return Path.home()


def _fecha() -> str:
    return datetime.now().strftime("%Y%m%d-%H%M")


def _escribir(ruta: Path, texto: str) -> None:
    with os.fdopen(os.open(ruta, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as archivo:
        archivo.write(texto)


def exportar_datos(connection: sqlite3.Connection) -> Path:
    """Guarda en un JSON las filas de cada tabla y devuelve su ruta.

    Raises:
        OSError: si no se puede escribir o ya hay una exportación de este minuto.
    """
    datos = {
        tabla: [
            {columna: fila[columna] for columna in fila if columna not in _COLUMNAS_EXCLUIDAS}
            for fila in esquema_repository.filas(connection, tabla)
        ]
        for tabla in esquema_repository.tablas(connection)
        if tabla not in TABLAS_EXCLUIDAS
    }
    ruta = _carpeta_destino() / f"sysmote-datos-{_fecha()}.json"
    _escribir(ruta, json.dumps(datos, ensure_ascii=False, indent=2) + "\n")
    return ruta


def exportar_estructura(connection: sqlite3.Connection) -> Path:
    """Guarda en una carpeta las sentencias que crean la base de datos y devuelve su ruta.

    Raises:
        OSError: si no se puede escribir o ya hay una exportación de este minuto.
    """
    carpeta = _carpeta_destino() / f"sysmote-estructura-{_fecha()}"
    carpeta.mkdir(mode=0o700)
    for nombre, (tipo, descripcion) in _ARCHIVOS_ESTRUCTURA.items():
        sentencias = esquema_repository.sentencias(connection, tipo)
        texto = "".join(f"{sentencia};\n\n" for sentencia in sentencias)
        _escribir(carpeta / nombre, texto or f"-- La base de datos no tiene {descripcion}.\n")
    return carpeta
