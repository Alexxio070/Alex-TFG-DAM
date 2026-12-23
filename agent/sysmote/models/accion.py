"""Modelos de las acciones rápidas: grupos, acciones y su orden."""

from typing import Annotated, Literal

from pydantic import BaseModel, Field, StringConstraints

Nombre = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=50)]
# tmux no admite órdenes de más de 16 KB.
Comando = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=4000)]
Icono = Literal["volume", "lock", "moon", "bolt"]


class DatosGrupo(BaseModel):
    """Cuerpo de `POST /grupos` y `PUT /grupos/{id}`. `color` es su posición en la paleta de la app."""

    nombre: Nombre
    color: int = Field(ge=0, le=5)


class DatosAccion(BaseModel):
    """Cuerpo de `POST /acciones` y `PUT /acciones/{id}`."""

    nombre: Nombre
    comando: Comando
    icono: Icono = "bolt"
    confirmar: bool = False


class Grupo(BaseModel):
    """Una carpeta de la cuadrícula."""

    id: int
    nombre: str
    color: int
    orden: int


class Accion(BaseModel):
    """Una acción rápida. Sin `grupo_id`, está suelta en la cuadrícula."""

    id: int
    grupo_id: int | None
    nombre: str
    comando: str
    icono: str
    confirmar: bool
    orden: int


class ElementoAccion(BaseModel):
    """Una acción suelta de la cuadrícula."""

    tipo: Literal["accion"] = "accion"
    id: int


class ElementoGrupo(BaseModel):
    """Una carpeta de la cuadrícula, con sus acciones en orden."""

    tipo: Literal["grupo"] = "grupo"
    id: int
    acciones: list[int]


Elemento = ElementoAccion | ElementoGrupo


class Orden(BaseModel):
    """Cuerpo de `PUT /orden`: la cuadrícula completa, con el contenido de cada carpeta."""

    elementos: list[Annotated[Elemento, Field(discriminator="tipo")]]
