"""Formato único de los errores de la API: `{"error": "...", "mensaje": "...", ...}` (contrato, §4).

Traduce las excepciones del agente y las propias de FastAPI a ese formato, con el código
HTTP que corresponde a cada error.
"""

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from sysmote.repositories.terminal_error import TerminalError
from sysmote.services.accion_error import AccionError
from sysmote.services.auth_error import AuthError
from sysmote.services.nota_error import NotaError
from sysmote.services.notificacion_error import NotificacionError

_ESTADO_DE_AUTH = {
    "no_autenticado": 401,
    "sesion_caducada": 401,
    "desemparejado": 401,
    "credenciales_invalidas": 401,
    "codigo_invalido": 403,
    "codigo_caducado": 403,
    "registro_cerrado": 403,
    "contrasena_debil": 422,
    "solicitud_desconocida": 404,
    "demasiados_intentos": 429,
}
_ESTADO_DE_TERMINAL = {
    "terminal_desconocida": 404,
    "demasiadas_terminales": 409,
    "terminal_fallida": 500,
    "tmux_no_disponible": 503,
}
_ESTADO_DE_ACCION = {
    "accion_desconocida": 404,
    "grupo_desconocido": 404,
    "ejecucion_desconocida": 404,
    "nombre_repetido": 409,
    "cuadricula_llena": 409,
    "cuadricula_cambiada": 409,
}
_ESTADO_DE_NOTIFICACION = {"notificacion_desconocida": 404, "regla_desconocida": 404}
_ESTADO_DE_NOTA = {"nota_desconocida": 404}
_CODIGO_DE_HTTP = {404: "no_encontrado", 405: "metodo_no_permitido"}


def _respuesta(estado: int, error: str, mensaje: str, **extra) -> JSONResponse:
    return JSONResponse(status_code=estado, content={"error": error, "mensaje": mensaje, **extra})


def registrar_manejadores(app: FastAPI) -> None:
    """Registra en la app los manejadores que convierten cada error al formato del contrato."""

    @app.exception_handler(AuthError)
    async def _auth(request: Request, exc: AuthError) -> JSONResponse:
        respuesta = _respuesta(_ESTADO_DE_AUTH[exc.codigo], exc.codigo, exc.mensaje, **exc.extra)
        if exc.codigo == "demasiados_intentos":
            respuesta.headers["Retry-After"] = str(exc.extra["espera_s"])
        return respuesta

    @app.exception_handler(TerminalError)
    async def _terminal(request: Request, exc: TerminalError) -> JSONResponse:
        return _respuesta(_ESTADO_DE_TERMINAL[exc.codigo], exc.codigo, exc.mensaje)

    @app.exception_handler(AccionError)
    async def _accion(request: Request, exc: AccionError) -> JSONResponse:
        return _respuesta(_ESTADO_DE_ACCION[exc.codigo], exc.codigo, exc.mensaje)

    @app.exception_handler(NotificacionError)
    async def _notificacion(request: Request, exc: NotificacionError) -> JSONResponse:
        return _respuesta(_ESTADO_DE_NOTIFICACION[exc.codigo], exc.codigo, exc.mensaje)

    @app.exception_handler(NotaError)
    async def _nota(request: Request, exc: NotaError) -> JSONResponse:
        return _respuesta(_ESTADO_DE_NOTA[exc.codigo], exc.codigo, exc.mensaje)

    @app.exception_handler(RequestValidationError)
    async def _validacion(request: Request, exc: RequestValidationError) -> JSONResponse:
        return _respuesta(422, "peticion_invalida", "La petición no es válida")

    @app.exception_handler(StarletteHTTPException)
    async def _http(request: Request, exc: StarletteHTTPException) -> JSONResponse:
        return _respuesta(
            exc.status_code, _CODIGO_DE_HTTP.get(exc.status_code, "error_http"), str(exc.detail)
        )

    @app.exception_handler(Exception)
    async def _interno(request: Request, exc: Exception) -> JSONResponse:
        return _respuesta(500, "error_interno", "Error interno del agente")
