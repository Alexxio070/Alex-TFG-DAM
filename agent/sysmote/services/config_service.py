"""Configuración editable a mano del agente, en `~/.config/sysmote/config.toml`.

De momento solo la duración del bloqueo por intentos fallidos:

    [seguridad]
    bloqueo_minutos = 2
"""

import logging
import tomllib
from datetime import timedelta

from sysmote import rutas

BLOQUEO_POR_DEFECTO_MINUTOS = 10

logger = logging.getLogger(__name__)


def duracion_bloqueo() -> timedelta:
    """Devuelve cuánto dura el bloqueo; 10 minutos si no hay archivo, está mal o no tiene la clave."""
    por_defecto = timedelta(minutes=BLOQUEO_POR_DEFECTO_MINUTOS)
    if not rutas.CONFIG_PATH.exists():
        return por_defecto
    try:
        seguridad = tomllib.loads(rutas.CONFIG_PATH.read_text()).get("seguridad", {})
        return timedelta(minutes=seguridad.get("bloqueo_minutos", BLOQUEO_POR_DEFECTO_MINUTOS))
    except (ValueError, TypeError, AttributeError, OverflowError) as error:
        logger.warning("%s no es válido (%s); se ignora", rutas.CONFIG_PATH, error)
        return por_defecto
