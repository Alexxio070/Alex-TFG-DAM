"""Modelos de la terminal: peticiones, respuestas y mensajes de texto del WebSocket."""

from pydantic import BaseModel, Field


class NuevaTerminal(BaseModel):
    """Cuerpo de `POST /terminales`. `ventana` abre también una ventana en el PC."""

    comando: str | None = Field(default=None, min_length=1)
    ventana: bool = False


class Terminal(BaseModel):
    """Una sesión de terminal abierta en el PC. `creada` va en ISO 8601."""

    id: str
    creada: str


class Tamano(BaseModel):
    """Tamaño de la terminal del móvil; es el único mensaje de texto del WebSocket."""

    columnas: int = Field(ge=2, le=500)
    filas: int = Field(ge=2, le=300)
