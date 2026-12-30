"""Excepción de las notas."""


class NotaError(Exception):
    """Error con el código de la API (por ejemplo `nota_desconocida`) y un mensaje legible."""

    def __init__(self, codigo: str, mensaje: str):
        super().__init__(mensaje)
        self.codigo = codigo
        self.mensaje = mensaje
