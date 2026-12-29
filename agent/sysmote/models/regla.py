"""Modelos de las reglas de alerta."""

from typing import Annotated, Literal, Self

from pydantic import BaseModel, Field, StringConstraints, model_validator

UN_DIA = 24 * 60 * 60


class DatosRegla(BaseModel):
    """Cuerpo de `POST /reglas` y `PUT /reglas/{id}`.

    `umbral` va en °C para la temperatura y en porcentaje para lo demás. `particion` es el `id` de
    una partición de `GET /metrics`: obligatoria en las reglas de disco y nula en las otras.
    """

    nombre: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=50)]
    metrica: Literal["cpu", "ram", "temperatura", "disco"]
    particion: Annotated[str, StringConstraints(min_length=1, max_length=4096)] | None = None
    operador: Literal["mayor", "menor"]
    umbral: float = Field(ge=0, le=150)
    duracion_seg: int = Field(ge=0, le=UN_DIA)
    cooldown_seg: int = Field(ge=60, le=UN_DIA)
    activa: bool = True

    @model_validator(mode="after")
    def _coherente(self) -> Self:
        if (self.metrica == "disco") != (self.particion is not None):
            raise ValueError("la partición es obligatoria en las reglas de disco, y solo en ellas")
        if self.metrica != "temperatura" and self.umbral > 100:
            raise ValueError("un porcentaje no puede pasar de 100")
        return self


class Regla(DatosRegla):
    """Una regla guardada."""

    id: int
