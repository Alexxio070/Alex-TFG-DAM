"""Anuncio del agente en la red local por mDNS, para que la app lo encuentre sin escribir la dirección.

Solo publica la IP, el puerto y la versión de la API, con un nombre genérico. mDNS no autentica: la
app comprueba después la huella del certificado.
"""

import asyncio
import logging
import secrets
import socket

from zeroconf import IPVersion, ServiceInfo
from zeroconf.asyncio import AsyncZeroconf

from sysmote.services import config_service, pairing_service
from sysmote.services.auth_service import API_VERSION

TIPO = "_sysmote._tcp.local."
ESPERA_SEGUNDOS = 10

logger = logging.getLogger(__name__)


async def anunciar(puerto: int) -> None:
    """Mantiene el anuncio hasta que se cancela; si cambia la IP del PC, lo publica con la nueva.

    Sin red espera, y si mDNS falla lo reintenta: el resto del agente no se entera.
    """
    if not config_service.anuncio_activado():
        return
    ultimo_fallo = None
    while True:
        ip = pairing_service.ip_lan()
        if ip is not None:
            try:
                await _anunciar_en(ip, puerto)
                ultimo_fallo = None
            except Exception as error:  # noqa: BLE001
                # Como en `Servidores`: un fallo del anuncio no puede tumbar nada más.
                if repr(error) != ultimo_fallo:
                    logger.warning("No se puede anunciar el agente en la red local: %r", error)
                ultimo_fallo = repr(error)
        await asyncio.sleep(ESPERA_SEGUNDOS)


async def _anunciar_en(ip: str, puerto: int) -> None:
    """Publica el anuncio solo en la interfaz de `ip` y lo retira cuando deja de ser la del PC."""
    zeroconf = AsyncZeroconf(interfaces=[ip], ip_version=IPVersion.V4Only)
    try:
        servicio = ServiceInfo(
            TIPO,
            f"Sysmote.{TIPO}",
            port=puerto,
            addresses=[socket.inet_aton(ip)],
            properties={"v": str(API_VERSION)},
            # Al azar en cada arranque: no identifica al PC ni choca con otro agente de la red.
            server=f"sysmote-{secrets.token_hex(4)}.local.",
        )
        await (await zeroconf.async_register_service(servicio, allow_name_change=True))
        while pairing_service.ip_lan() == ip:
            await asyncio.sleep(ESPERA_SEGUNDOS)
    finally:
        await zeroconf.async_close()
