"""La evaluación de las reglas de alerta, con métricas y reloj simulados."""

import threading
import time

import pytest

from sysmote.models.metrics import Metrics, Partition
from sysmote.models.notificacion import FiltroNotificaciones
from sysmote.models.regla import DatosRegla
from sysmote.repositories import (
    metrics_repository,
    notificacion_repository,
    regla_repository,
    usuario_repository,
)
from sysmote.services import metrics_service, vigilancia_service


@pytest.fixture
def metricas(monkeypatch):
    """Métricas que cada test cambia a su gusto."""
    lectura = Metrics(
        cpu_percent=50,
        cpu_temp_c=60,
        ram_used_gb=8,
        ram_total_gb=16,
        partitions=[
            Partition(id="/", mount="/", device="/dev/sda1", used_gb=50, total_gb=100),
            Partition(id="/home", mount="/home", device="/dev/sda2", used_gb=95, total_gb=100),
        ],
    )
    monkeypatch.setattr(metrics_service, "get_metrics", lambda: lectura)
    return lectura


@pytest.fixture
def crear(connection):
    """Crea una regla: por defecto, CPU > 90 % sin espera y con diez minutos entre avisos."""
    usuario = usuario_repository.crear(connection, "alex", "hash")

    def _crear(**cambios) -> int:
        datos = {
            "nombre": "Regla",
            "metrica": "cpu",
            "operador": "mayor",
            "umbral": 90,
            "duracion_seg": 0,
            "cooldown_seg": 600,
            **cambios,
        }
        return regla_repository.crear(connection, usuario.id, DatosRegla(**datos))

    return _crear


@pytest.fixture
def revisar(connection):
    """Revisa las reglas en el segundo indicado y devuelve cuántos avisos hay en total."""
    vigilante = vigilancia_service.Vigilante()

    def _revisar(segundo: float) -> int:
        vigilante.revisar(connection, segundo)
        return len(_avisos(connection))

    return _revisar


def _avisos(connection):
    return notificacion_repository.listar(connection, FiltroNotificaciones())


def test_el_aviso_lleva_la_regla_y_lo_medido(connection, metricas, crear, revisar):
    regla = crear(nombre="CPU alta")
    metricas.cpu_percent = 93.4

    assert revisar(0) == 1

    [aviso] = _avisos(connection)
    assert (aviso.origen, aviso.regla_id, aviso.titulo) == ("regla", regla, "CPU alta")
    assert aviso.mensaje == "CPU: 93,4 % (límite: más de 90 %)"


@pytest.mark.parametrize(
    ("regla", "mensaje"),
    [
        ({"metrica": "ram", "umbral": 40}, "RAM: 50,0 % (límite: más de 40 %)"),
        (
            {"metrica": "temperatura", "operador": "menor", "umbral": 60.5},
            "Temperatura: 60,0 °C (límite: menos de 60,5 °C)",
        ),
        (
            {"metrica": "disco", "particion": "/home"},
            "Disco /home: 95,0 % (límite: más de 90 %)",
        ),
    ],
)
def test_cada_metrica_mide_lo_suyo(connection, metricas, crear, revisar, regla, mensaje):
    crear(**regla)

    revisar(0)

    assert [aviso.mensaje for aviso in _avisos(connection)] == [mensaje]


@pytest.mark.parametrize(
    "regla",
    [
        {"umbral": 50},
        {"umbral": 50, "operador": "menor"},
        {"metrica": "disco", "particion": "/"},
        {"metrica": "disco", "particion": "/desmontada", "operador": "menor"},
        {"umbral": 10, "activa": False},
    ],
)
def test_no_avisa_si_no_se_cumple_no_se_puede_medir_o_esta_desactivada(
    metricas, crear, revisar, regla
):
    crear(**regla)

    assert revisar(0) == 0


def test_sin_sensor_de_temperatura_no_avisa(metricas, crear, revisar):
    crear(metrica="temperatura", operador="menor")
    metricas.cpu_temp_c = None

    assert revisar(0) == 0


def test_solo_avisa_si_se_cumple_seguido_toda_la_duracion(metricas, crear, revisar):
    crear(duracion_seg=10)
    metricas.cpu_percent = 95
    assert [revisar(0), revisar(5)] == [0, 0]

    metricas.cpu_percent = 80
    revisar(8)
    metricas.cpu_percent = 95

    assert [revisar(10), revisar(15), revisar(20)] == [0, 0, 1]


def test_repite_el_aviso_solo_al_pasar_el_tiempo_entre_avisos(metricas, crear, revisar):
    crear(cooldown_seg=60)
    metricas.cpu_percent = 95
    assert [revisar(0), revisar(30)] == [1, 1]

    metricas.cpu_percent = 80
    revisar(40)
    metricas.cpu_percent = 95

    assert [revisar(50), revisar(60)] == [1, 2]


def test_editar_una_regla_la_empieza_de_cero(connection, metricas, crear, revisar):
    regla = crear()
    metricas.cpu_percent = 95
    assert [revisar(0), revisar(5)] == [1, 1]

    datos = regla_repository.obtener(connection, regla).model_copy(update={"umbral": 80})
    regla_repository.actualizar(connection, regla, datos)

    assert revisar(10) == 2


def test_borrar_la_regla_conserva_sus_avisos(connection, metricas, crear, revisar):
    regla = crear()
    metricas.cpu_percent = 95
    revisar(0)

    regla_repository.eliminar(connection, regla)

    assert revisar(5) == 1
    assert _avisos(connection)[0].regla_id is None


@pytest.fixture
def vigilar(monkeypatch):
    """La vigilancia real en su hilo, con comprobaciones muy seguidas."""
    monkeypatch.setattr(vigilancia_service, "INTERVALO_SEGUNDOS", 0.02)
    parar = threading.Event()
    hilo = threading.Thread(target=vigilancia_service.vigilar, args=(parar,))
    yield hilo
    parar.set()
    hilo.join(timeout=5)
    assert not hilo.is_alive()


def _esperar_aviso(connection) -> None:
    limite = time.monotonic() + 5
    while not _avisos(connection):
        assert time.monotonic() < limite, "no ha llegado ningún aviso"
        time.sleep(0.02)


def test_un_fallo_no_detiene_la_vigilancia_ni_bloquea_la_base(
    connection, metricas, crear, vigilar, monkeypatch
):
    crear()
    metricas.cpu_percent = 95
    fallos = []
    guardar = notificacion_repository.crear

    def _falla_una_vez(conexion, *argumentos):
        if not fallos:
            fallos.append(True)
            conexion.execute("UPDATE regla_alerta SET umbral = 1")
            raise RuntimeError("fallo de prueba")
        guardar(conexion, *argumentos)

    monkeypatch.setattr(notificacion_repository, "crear", _falla_una_vez)
    vigilar.start()

    _esperar_aviso(connection)
    assert regla_repository.listar(connection)[0].umbral == 90


def test_descarta_la_primera_lectura_de_cpu_del_hilo(monkeypatch, vigilar):
    lecturas = []
    monkeypatch.setattr(vigilancia_service, "INTERVALO_SEGUNDOS", 0.5)
    monkeypatch.setattr(
        metrics_repository, "read_cpu_percent", lambda: lecturas.append(threading.get_ident())
    )
    vigilar.start()
    time.sleep(0.2)

    assert lecturas == [vigilar.ident]
