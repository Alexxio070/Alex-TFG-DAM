"""Excepción de las notificaciones."""


class NotificacionError(Exception):
    """Error con el código de la API (por ejemplo `notificacion_desconocida`) y un mensaje legible."""

    def __init__(self, codigo: str, mensaje: str):
        super().__init__(mensaje)
        self.codigo = codigo
        self.mensaje = mensaje
