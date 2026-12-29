import subprocess

import pytest

from sysmote import database, rutas
from sysmote.services import servicio_service


@pytest.fixture(autouse=True)
def entorno_aislado(tmp_path, monkeypatch):
    """Ningún test toca la configuración, el certificado, la clave iroh ni la base de datos reales."""
    # Los procesos que lanza el agente calculan sus rutas a partir de HOME.
    monkeypatch.setenv("HOME", str(tmp_path))
    monkeypatch.setattr(rutas, "CONFIG_PATH", tmp_path / "config.toml")
    monkeypatch.setattr(rutas, "DB_PATH", tmp_path / ".local" / "share" / "sysmote" / "sysmote.db")
    monkeypatch.setattr(rutas, "SOCKET_PATH", tmp_path / "datos" / "avisos.sock")
    monkeypatch.setattr(rutas, "CERT_PATH", tmp_path / "tls" / "cert.pem")
    monkeypatch.setattr(rutas, "KEY_PATH", tmp_path / "tls" / "key.pem")
    monkeypatch.setattr(rutas, "IROH_KEY_PATH", tmp_path / "iroh" / "iroh_secret_key.bin")
    monkeypatch.setattr(rutas, "UNIDAD_PATH", tmp_path / "systemd" / "user" / "sysmote.service")
    # Un servidor de tmux propio de cada test: nunca se ven las terminales reales del agente.
    monkeypatch.setenv("TMUX_TMPDIR", str(tmp_path))


class SystemdFalso:
    """Sustituye a `systemctl` y `loginctl`: apunta las órdenes y responde lo que diga el test."""

    def __init__(self) -> None:
        self.ordenes: list[str] = []
        self.salidas: dict[str, str] = {}
        self.fallos: dict[str, str] = {}

    def ejecutar(self, *orden: str) -> subprocess.CompletedProcess[str]:
        texto = " ".join(orden)
        self.ordenes.append(texto)
        salida = next((s for clave, s in self.salidas.items() if clave in texto), "")
        error = next((e for clave, e in self.fallos.items() if clave in texto), "")
        return subprocess.CompletedProcess(orden, 1 if error else 0, salida, error)


@pytest.fixture(autouse=True)
def systemd(monkeypatch):
    """Ningún test ejecuta `systemctl` ni `loginctl`, ni mira si hay un agente real en marcha."""
    falso = SystemdFalso()
    monkeypatch.setattr(servicio_service, "_ejecutar", falso.ejecutar)
    monkeypatch.setattr(servicio_service, "PUERTO_INTERNO", 1)
    return falso


@pytest.fixture
def connection():
    """Conexión a una base de datos vacía en la carpeta temporal del test, abierta como la abre el agente."""
    connection = database.connect()
    yield connection
    connection.close()
