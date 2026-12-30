"""Aplicación FastAPI del agente: reúne las rutas y el formato de errores.

Importarla solo construye el objeto `app`; no arranca ningún servidor. Los servidores que la
sirven están en `server.py`.
"""

from fastapi import Depends, FastAPI

from sysmote.api.acciones import router as acciones_router
from sysmote.api.auth import protegido, publico
from sysmote.api.deps import requiere_sesion
from sysmote.api.errors import registrar_manejadores
from sysmote.api.eventos import router as eventos_router
from sysmote.api.metrics import router as metrics_router
from sysmote.api.notas import router as notas_router
from sysmote.api.notificaciones import router as notificaciones_router
from sysmote.api.reglas import router as reglas_router
from sysmote.api.terminal import router as terminal_router

# Sin /docs ni /openapi.json: el contrato exige sesión en todo lo que no sea público.
app = FastAPI(title="Sysmote", docs_url=None, redoc_url=None, openapi_url=None)
registrar_manejadores(app)
app.include_router(publico)
app.include_router(protegido)
app.include_router(metrics_router, dependencies=[Depends(requiere_sesion)])
app.include_router(terminal_router, dependencies=[Depends(requiere_sesion)])
app.include_router(acciones_router, dependencies=[Depends(requiere_sesion)])
app.include_router(notificaciones_router, dependencies=[Depends(requiere_sesion)])
app.include_router(reglas_router, dependencies=[Depends(requiere_sesion)])
app.include_router(notas_router, dependencies=[Depends(requiere_sesion)])
app.include_router(eventos_router, dependencies=[Depends(requiere_sesion)])
