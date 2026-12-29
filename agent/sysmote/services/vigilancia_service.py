"""Comprueba las reglas de alerta y guarda un aviso cuando se cumplen."""

import logging
import sqlite3
import threading
import time
from contextlib import closing
from dataclasses import dataclass

from sysmote import database
from sysmote.models.metrics import Metrics
from sysmote.models.regla import Regla
from sysmote.repositories import metrics_repository, regla_repository
from sysmote.services import metrics_service, notificacion_service

INTERVALO_SEGUNDOS = 5

_ETIQUETAS = {"cpu": "CPU", "ram": "RAM", "temperatura": "Temperatura", "disco": "Disco"}

logger = logging.getLogger(__name__)


@dataclass
class _Seguimiento:
    """Desde cuándo se cumple una regla y cuándo avisó por última vez."""

    regla: Regla
    desde: float | None = None
    ultimo_aviso: float | None = None


def _valor(metricas: Metrics, regla: Regla) -> float | None:
    """Devuelve lo que mide la regla, o `None` si ahora no se puede medir."""
    match regla.metrica:
        case "cpu":
            return metricas.cpu_percent
        case "ram":
            return metricas.ram_used_gb / metricas.ram_total_gb * 100
        case "temperatura":
            return metricas.cpu_temp_c
        case "disco":
            for particion in metricas.partitions:
                if particion.id == regla.particion:
                    return particion.used_gb / particion.total_gb * 100
    return None


def _se_cumple(regla: Regla, valor: float) -> bool:
    return valor > regla.umbral if regla.operador == "mayor" else valor < regla.umbral


def _mensaje(regla: Regla, valor: float) -> str:
    """Por ejemplo, `CPU: 93,4 % (límite: más de 90 %)`."""
    etiqueta = _ETIQUETAS[regla.metrica]
    if regla.particion:
        etiqueta += f" {regla.particion}"
    unidad = "°C" if regla.metrica == "temperatura" else "%"
    sentido = "más" if regla.operador == "mayor" else "menos"
    texto = f"{valor:.1f} {unidad} (límite: {sentido} de {regla.umbral:g} {unidad})"
    return f"{etiqueta}: {texto.replace('.', ',')}"


class Vigilante:
    """Sigue las reglas activas entre una comprobación y la siguiente. Al editar una, empieza de cero."""

    def __init__(self) -> None:
        self._seguimientos: dict[int, _Seguimiento] = {}

    def revisar(self, connection: sqlite3.Connection, ahora: float) -> None:
        """Compara cada regla activa con las métricas y guarda los avisos que tocan.

        Una regla avisa cuando lleva `duracion_seg` cumpliéndose, y no repite el aviso hasta que
        pasan `cooldown_seg`.
        """
        activas = [regla for regla in regla_repository.listar(connection) if regla.activa]
        self._seguimientos = {regla.id: self._seguimiento(regla) for regla in activas}
        if not activas:
            # psutil da la media de CPU desde la lectura anterior: sin esta, la primera medida de
            # una regla nueva abarcaría todo el tiempo sin reglas.
            metrics_repository.read_cpu_percent()
            return
        metricas = metrics_service.get_metrics()
        for seguimiento in self._seguimientos.values():
            self._comprobar(connection, seguimiento, metricas, ahora)

    def _seguimiento(self, regla: Regla) -> _Seguimiento:
        anterior = self._seguimientos.get(regla.id)
        return anterior if anterior and anterior.regla == regla else _Seguimiento(regla)

    def _comprobar(
        self,
        connection: sqlite3.Connection,
        seguimiento: _Seguimiento,
        metricas: Metrics,
        ahora: float,
    ) -> None:
        regla = seguimiento.regla
        valor = _valor(metricas, regla)
        if valor is None or not _se_cumple(regla, valor):
            seguimiento.desde = None
            return
        if seguimiento.desde is None:
            seguimiento.desde = ahora
        if ahora - seguimiento.desde < regla.duracion_seg:
            return
        ultimo = seguimiento.ultimo_aviso
        if ultimo is not None and ahora - ultimo < regla.cooldown_seg:
            return
        notificacion_service.crear_de_regla(connection, regla, _mensaje(regla, valor))
        seguimiento.ultimo_aviso = ahora


def vigilar(parar: threading.Event) -> None:
    """Revisa las reglas cada pocos segundos hasta que se activa `parar`.

    Necesita un hilo propio: psutil guarda por hilo la lectura de CPU con la que compara la
    siguiente, y la primera de cada hilo es un 0 sin sentido, que aquí se descarta.
    """
    vigilante = Vigilante()
    metrics_repository.read_cpu_percent()
    with closing(database.connect()) as connection:
        while not parar.wait(INTERVALO_SEGUNDOS):
            try:
                # Si algo falla, `with` deshace lo pendiente y no deja bloqueada la base de datos.
                with connection:
                    vigilante.revisar(connection, time.monotonic())
            except Exception as error:  # noqa: BLE001
                # Un fallo puntual no debe dejar el PC sin alertas.
                logger.warning("No se han podido comprobar las reglas de alerta: %s", error)
