"""Contenido de las tarjetas del panel: cada función convierte unos datos en su texto."""

from textual.content import Content

from sysmote.models.auth import IntentoLogin, Sesion
from sysmote.models.terminal import Terminal
from sysmote.tui.estilo import GRIS
from sysmote.tui.widgets.formato import (
    AVISO,
    BIEN,
    MAL,
    dato,
    dia_y_hora,
    duracion,
    hora_o_dia,
    lineas,
    punto,
    segundos_desde,
)

ORIGEN_LOCAL = "127.0.0.1"
SITUACION_SERVICIO = {
    "active": (BIEN, "en marcha"),
    "activating": (AVISO, "arrancando"),
    "failed": (MAL, "ha fallado"),
}


def agente(
    direccion: str, servidores: dict[str, str] | None, externo: bool, servicio: dict | None
) -> Content:
    """Dirección, servidores y servicio.

    Args:
        direccion: IP y puerto en la LAN.
        servidores: estado de los que arrancó esta TUI, o `None` si no los lleva ella.
        externo: si hay un agente en marcha fuera de esta TUI.
        servicio: lo que devuelve `leer_servicio`, o `None` si aún no se sabe.
    """
    if servidores is not None:
        # El túnel iroh entrega las peticiones al servidor interno: sin él tampoco funciona.
        tunel = [servidores.get("interno", ""), servidores.get("iroh", "")]
        estado = [
            punto(_color_servidores([servidores.get("https", "")])),
            " LAN ",
            punto(_color_servidores(tunel)),
            " iroh",
        ]
    else:
        estado = [punto(BIEN), " en marcha"] if externo else [punto(MAL), " parado"]
    return lineas(
        [
            dato("LAN", direccion.split(":")[0]),
            dato("Agente", *estado),
            dato("Servicio", *_servicio(servicio)),
            dato("Arranque", _arranque(servicio)),
        ]
    )


def _color_servidores(estados: list[str]) -> str:
    if any(estado.startswith("error") for estado in estados):
        return MAL
    return BIEN if all(estado in ("activo", "en marcha") for estado in estados) else AVISO


def _servicio(servicio: dict | None) -> list:
    if servicio is None:
        return ["…"]
    if not servicio["instalado"]:
        return ["no instalado"]
    color, texto = SITUACION_SERVICIO.get(servicio["activo"], (MAL, "parado"))
    return [punto(color), f" {texto}"]


def _arranque(servicio: dict | None) -> str:
    if servicio is None:
        return "…"
    if not servicio["instalado"] or servicio["arranque"] != "enabled":
        return "a mano"
    return "con el PC" if servicio["linger"] else "con la sesión"


def movil(sesion: Sesion | None) -> Content:
    """El móvil con la sesión abierta, o cómo emparejar uno."""
    if sesion is None:
        return lineas(
            [
                Content.assemble(punto(AVISO), " Sin conectar"),
                Content(""),
                Content.styled("Pulsa e para el QR", GRIS),
            ]
        )
    return lineas(
        [
            dato("Equipo", punto(BIEN), f" {sesion.dispositivo}"),
            dato("Desde", dia_y_hora(sesion.creado_en)),
            dato("Visto", f"hace {duracion(segundos_desde(sesion.ultimo_acceso))}"),
            dato("Caduca", dia_y_hora(sesion.caduca_en)),
        ]
    )


def seguridad(cuenta: dict | None, huella: str | None) -> Content:
    """Cuenta, intentos fallidos, bloqueo y huella del certificado."""
    fallos = cuenta["fallos"] if cuenta else 0
    bloqueo = cuenta["bloqueo_s"] if cuenta else 0
    return lineas(
        [
            dato("Cuenta", cuenta["usuario"] if cuenta else "sin crear"),
            dato("Fallos", *([punto(AVISO), f" {fallos} seguidos"] if fallos else ["ninguno"])),
            dato("Bloqueo", *([punto(MAL), f" {duracion(bloqueo)}"] if bloqueo else ["no"])),
            dato("Huella", f"{huella[:4]}…{huella[-4:]}" if huella else "—"),
        ]
    )


def terminales(abiertas: list[Terminal]) -> Content:
    """Una línea por terminal, con el tiempo que lleva abierta."""
    if not abiertas:
        return Content.styled("Ninguna abierta", GRIS)
    return lineas(
        [
            Content.assemble(
                (str(numero), GRIS), f"  hace {duracion(segundos_desde(terminal.creada))}"
            )
            for numero, terminal in enumerate(abiertas, 1)
        ]
    )


def accesos(intentos: list[IntentoLogin]) -> Content:
    """Una línea por intento de login: cuándo, si entró y desde dónde."""
    if not intentos:
        return Content.styled("Ninguno todavía", GRIS)
    return lineas(
        [
            Content.assemble(
                (hora_o_dia(intento.fecha), GRIS),
                "  ",
                punto(BIEN if intento.exito else MAL),
                # Por iroh y por USB las conexiones llegan desde el propio PC.
                f"  {'iroh / USB' if intento.origen == ORIGEN_LOCAL else intento.origen}",
            )
            for intento in intentos
        ]
    )
