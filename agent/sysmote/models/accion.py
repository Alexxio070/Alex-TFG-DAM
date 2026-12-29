"""Modelos de las acciones rápidas: grupos, acciones, su orden y el historial de ejecuciones."""

from typing import Annotated, Literal

from pydantic import BaseModel, Field, StringConstraints

Nombre = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=50)]
# tmux no admite órdenes de más de 16 KB, y ningún programa recibe argumentos con el carácter nulo.
Comando = Annotated[
    str,
    StringConstraints(strip_whitespace=True, min_length=1, max_length=4000, pattern=r"^[^\x00]*$"),
]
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


class NuevaEjecucion(BaseModel):
    """Cuerpo de `POST /acciones/{id}/ejecutar`. `ventana` abre también una ventana en el PC.

    `notificar` guarda un aviso cuando el comando termine.
    """

    ventana: bool = False
    notificar: bool = False


class Ejecucion(BaseModel):
    """Una ejecución del historial, sin su salida.

    `estado` es `en_curso`, `correcta`, `error`, `cancelada` (Ctrl+C) o `interrumpida` (la terminal
    se cerró antes de que el comando terminara).
    """

    id: int
    accion_id: int
    accion: str
    terminal_id: str
    comando: str
    inicio: str
    fin: str | None
    estado: str
    codigo_salida: int | None


class EjecucionConSalida(Ejecucion):
    """Una ejecución con el final de lo que mostró su comando."""

    salida: str | None
