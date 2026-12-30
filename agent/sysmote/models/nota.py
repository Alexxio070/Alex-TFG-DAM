"""Modelos de las notas del espacio compartido."""

from typing import Annotated, Literal

from pydantic import BaseModel, StringConstraints

TipoNota = Literal["texto", "enlace"]
OrigenNota = Literal["movil", "pc"]

MAXIMO_CONTENIDO = 10_000


class DatosNota(BaseModel):
    """Cuerpo de `POST /notas` y `PUT /notas/{id}`."""

    contenido: Annotated[
        str,
        StringConstraints(strip_whitespace=True, min_length=1, max_length=MAXIMO_CONTENIDO),
    ]


class Nota(DatosNota):
    """Una nota guardada."""

    id: int
    tipo: TipoNota
    origen: OrigenNota
    creado_en: str
    actualizado_en: str
