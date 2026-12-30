"""Modelos del historial de notificaciones."""

from typing import Literal

from pydantic import AwareDatetime, BaseModel

Origen = Literal["manual", "regla", "accion"]


class Notificacion(BaseModel):
    """Un aviso del PC. `regla_id` y `ejecucion_id` dicen qué lo causó, si todavía existe."""

    id: int
    origen: Origen
    regla_id: int | None
    ejecucion_id: int | None
    titulo: str
    mensaje: str
    fecha: str
    leida: bool


class Novedades(BaseModel):
    """Mensaje de `WS /ws/events`: avisos sin leer, del más antiguo al más reciente.

    `ultimo` es el id que el móvil debe recordar para pedir los siguientes.
    """

    ultimo: int
    notificaciones: list[Notificacion]


class FiltroNotificaciones(BaseModel):
    """Parámetros de `GET /notificaciones`. `q` busca en el título y en el mensaje."""

    origen: Origen | None = None
    leida: bool | None = None
    q: str | None = None
    desde: AwareDatetime | None = None
    hasta: AwareDatetime | None = None


class CambioNotificacion(BaseModel):
    """Cuerpo de `PATCH /notificaciones/{id}`."""

    leida: bool
