"""Configuración editable a mano del agente, en `~/.config/sysmote/config.toml`.

La duración del bloqueo por intentos fallidos y si el agente se anuncia en la red local (mDNS):

    [seguridad]
    bloqueo_minutos = 2

    [red]
    anuncio = false
"""

import logging
import tomllib
from datetime import timedelta

from sysmote import rutas

BLOQUEO_POR_DEFECTO_MINUTOS = 10

logger = logging.getLogger(__name__)


def _seccion(nombre: str) -> dict:
    """Devuelve una sección del archivo; vacía si no está o si el archivo no es válido."""
    if not rutas.CONFIG_PATH.exists():
        return {}
    try:
        seccion = tomllib.loads(rutas.CONFIG_PATH.read_text()).get(nombre, {})
    except ValueError as error:
        _avisar(error)
        return {}
    if not isinstance(seccion, dict):
        _avisar(f"«{nombre}» no es una sección")
        return {}
    return seccion


def _avisar(motivo: object) -> None:
    logger.warning("%s no es válido (%s); se ignora", rutas.CONFIG_PATH, motivo)


def duracion_bloqueo() -> timedelta:
    """Devuelve cuánto dura el bloqueo; 10 minutos si no hay archivo, está mal o no tiene la clave."""
    minutos = _seccion("seguridad").get("bloqueo_minutos", BLOQUEO_POR_DEFECTO_MINUTOS)
    try:
        return timedelta(minutes=minutos)
    except (TypeError, OverflowError) as error:
        _avisar(error)
        return timedelta(minutes=BLOQUEO_POR_DEFECTO_MINUTOS)


def anuncio_activado() -> bool:
    """Indica si el agente se anuncia en la red local: sí, salvo que `anuncio` tenga otro valor."""
    return _seccion("red").get("anuncio", True) is True
