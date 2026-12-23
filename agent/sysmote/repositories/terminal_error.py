"""Excepción de la terminal, en su propio módulo para que la usen los repositorios y el servicio."""


class TerminalError(Exception):
    """Error con el código del contrato (por ejemplo `terminal_desconocida`) y un mensaje legible."""

    def __init__(self, codigo: str, mensaje: str):
        super().__init__(mensaje)
        self.codigo = codigo
        self.mensaje = mensaje
