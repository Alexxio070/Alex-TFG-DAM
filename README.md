# Sysmote

[English](README.en.md) | **Español**

[![Licencia: GPL-3.0](https://img.shields.io/badge/licencia-GPL--3.0-blue.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/app-Flutter-02569B.svg)
![Python 3.11+](https://img.shields.io/badge/agente-Python%203.11%2B-3776AB.svg)
![Estado: en desarrollo](https://img.shields.io/badge/estado-en%20desarrollo-orange.svg)

**Administra tu PC Linux desde el móvil, estés donde estés, sin abrir puertos en el router ni montar una VPN.**

> [!WARNING]
> **Proyecto en desarrollo: revisado por el autor con ayuda de IA, sin auditoría externa, y probado solo en un móvil físico (Xiaomi Redmi 13C, Android 15).** Ya hay login (contraseña con Argon2 y sesiones con token) y las conexiones van cifradas: por HTTPS con la huella del certificado fijada en red local, y por el cifrado de iroh desde fuera. Aun así es una beta: úsala solo para probar. El agente escucha en toda la red local (`0.0.0.0:8443`); sin sesión solo responden `/estado`, el registro, el login y la consulta o cancelación de una solicitud de login.

Sysmote tiene dos piezas que se desarrollan juntas:

- **Una app Android** (Flutter) que es el cliente: muestra el estado del PC y le manda órdenes.
- **Un agente en el PC** (Python) que hace el trabajo real: mide el sistema, abre terminales, ejecuta acciones y guarda los datos. Incluye una interfaz de terminal (`sysmote`) para configurarlo.

Para llegar al PC desde fuera de casa usa [iroh](https://www.iroh.computer/), una librería de conexión directa entre equipos (P2P) que atraviesa routers y cortafuegos sin configurarlos.

Es un proyecto de fin de grado de Desarrollo de Aplicaciones Multiplataforma (DAM), de código abierto.

## Capturas

### App

<div align="center">

<table>
  <tr>
    <td align="center"><img src="doc/img/app-inicio.png" width="200" alt="Inicio"><br><sub>Inicio (acciones rápidas)</sub></td>
    <td align="center"><img src="doc/img/app-metricas.png" width="200" alt="Métricas"><br><sub>Métricas en vivo</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="doc/img/app-terminal.png" width="200" alt="Terminal"><br><sub>Terminal</sub></td>
    <td align="center"><img src="doc/img/app-notas.png" width="200" alt="Notas"><br><sub>Notas</sub></td>
  </tr>
</table>

</div>

Todas las pantallas funcionan con el agente real, tras iniciar sesión.

### TUI del PC (`sysmote`)

<div align="center">

<table>
  <tr>
    <td align="center"><img src="doc/img/tui-panel.png" width="420" alt="Panel"><br><sub>Panel</sub></td>
    <td align="center"><img src="doc/img/tui-emparejar.png" width="420" alt="Emparejar el móvil"><br><sub>Emparejar el móvil</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="doc/img/tui-servicio.png" width="420" alt="Servicio"><br><sub>Servicio</sub></td>
    <td align="center"><img src="doc/img/tui-base-de-datos.png" width="420" alt="Base de datos"><br><sub>Base de datos</sub></td>
  </tr>
</table>

</div>

Todo se ve en una sola pantalla y cada acción tiene una tecla. Las capturas usan datos de ejemplo.

## Funciones

| Función | Estado |
|---|---|
| Métricas del PC en vivo: CPU, temperatura, RAM y discos, con gráficas | Disponible |
| Acceso desde fuera de casa por iroh (relé y conexión directa) | Disponible |
| Login, registro con código de un solo uso, sesión única y desemparejar | Disponible; probado en un móvil físico por red local y por iroh |
| Ajustes de la app (unidades, tema, modo de conexión) | Disponible |
| Terminal remota con la shell real del usuario (sesiones persistentes con tmux) | Disponible; probada en un móvil físico por red local y por iroh |
| Acciones rápidas (comandos guardados, con historial) | Disponible; probada en un móvil físico por red local y por iroh |
| Notificaciones del PC: `sysmote notify`, fin de una acción rápida y reglas de alerta (CPU, RAM, temperatura y disco) | Disponible; probadas en un móvil físico por iroh, con el móvil bloqueado |
| Espacio compartido de notas y enlaces entre móvil y PC | Disponible; probado en un móvil físico por iroh |
| Emparejamiento escaneando un QR | Disponible; probado en un móvil físico |
| Búsqueda del PC en la red local (mDNS) | Disponible; probada en un móvil físico, salvo el cambio de IP del PC |

## Estado actual

Diciembre de 2026. La app y el agente ya tienen login: se crea la cuenta con un código de un solo uso que da la TUI, y las métricas reales del PC solo se ven con la sesión iniciada, tanto por red local (con HTTPS) como desde otra red a través de iroh. Las dos vías se han probado con el login en un móvil físico. La terminal remota abre la shell real del PC por las dos vías, y sus sesiones siguen en marcha aunque se cierre la app. Las acciones rápidas ejecutan comandos guardados con un toque y conservan su historial. Los avisos del PC llegan al móvil aunque esté bloqueado; falta comprobar si algunos fabricantes los cortan tras horas en segundo plano. Las notas se comparten entre el móvil y el PC, y una instalación nueva se empareja y crea la cuenta escaneando un QR. El agente se instala con `pipx` y puede quedarse en marcha como servicio de usuario (ver más abajo); el servicio todavía no se ha probado en un equipo limpio.

> [!IMPORTANT]
> El APK de la release `v0.1-beta` es **anterior al login** y no funciona con el agente actual. Hasta que se publique uno nuevo, compila la app desde el código fuente (ver más abajo).

## Roadmap

- [x] Interfaz de la app completa, con datos de ejemplo
- [x] Agente con métricas reales y TUI
- [x] Acceso remoto por iroh
- [x] Login, emparejamiento seguro y cifrado (TLS)
- [x] Instalación del agente como servicio de usuario
- [x] Terminal remota real
- [x] Acciones rápidas
- [x] Notificaciones y reglas de alerta
- [ ] Procesos
- [x] Notas compartidas entre móvil y PC (también desde el menú «Compartir» de otras apps)
- [x] Escáner de QR en la app
- [x] Descubrimiento automático en red local

## Limitaciones conocidas

- **Desemparejar al desinstalar:** desinstalar la app del móvil o el agente del PC no desempareja automáticamente. Android no avisa a una app cuando se desinstala, y la app no puede distinguir un agente desinstalado de un PC apagado. Se desempareja con «Desemparejar» (tecla `d` en la TUI o botón en la app), y la sesión caduca sola a los 7 días de iniciarla.
- **Bloqueo por intentos:** el límite de intentos de login es por cuenta y no por dirección, porque por iroh todas las conexiones llegan desde `127.0.0.1`. Quien alcance el agente puede bloquear el login del dueño durante unos minutos con cinco intentos fallidos. La tecla `r` de la TUI levanta el bloqueo.
- **Cambio de red:** la app elige entre la red local e iroh solo al escanear el QR. Si se emparejó por red local, fuera de casa hay que cambiar a iroh en Ajustes.

## Instalación y uso

**Requisitos:** un PC Linux de 64 bits (glibc 2.28 o superior) con Python 3.11 o superior, Git y [pipx](https://pipx.pypa.io/), y un móvil Android 7 o superior (arm64). Para dejar el agente como servicio hace falta systemd. La terminal remota necesita `tmux` 3.2 o superior y, solo para verla también en una ventana del PC, una terminal gráfica (kitty, Konsole…); se instalan con el gestor de paquetes de tu distribución.

### 1. Instalar el agente

```bash
git clone https://github.com/Alexxio070/Alex-TFG-DAM.git
pipx install ./Alex-TFG-DAM/agent
sysmote
```

> [!NOTE]
> El agente también está en PyPI (`pipx install sysmote`), pero la versión publicada, la 0.1.0, es anterior al servicio: con ella hay que dejar la TUI abierta mientras uses la app.

`sysmote` abre la TUI y arranca el agente: HTTPS en el puerto 8443, un HTTP interno solo en `127.0.0.1:8444` y el túnel iroh. Al salir de la TUI se para, salvo que instales el servicio.

### 2. Dejarlo en marcha (opcional)

En la TUI, pulsa `s` y elige **Instalar servicio**. Es un servicio de systemd de tu usuario, sin root ni sudo: arranca al iniciar sesión, se reinicia si falla y ya no hace falta tener la TUI abierta.

- **Arrancar sin iniciar sesión** (*linger*): el agente arranca al encender el PC, antes de que nadie entre. Hace falta para conectar tras un reinicio remoto.
- **Estado:** la misma ventana muestra si el servicio está en marcha y qué dependencias faltan. El registro se ve con `journalctl --user -u sysmote`.
- **Quitar servicio:** lo para y lo borra, sin tocar tu cuenta. La app no recibe ningún aviso: si quieres que olvide el equipo, pulsa antes «Desemparejar» en sus Ajustes. Quita el servicio antes de desinstalar el agente con `pipx uninstall sysmote`.

### 3. Instalar la app

> [!IMPORTANT]
> El APK de la release `v0.1-beta` es anterior al login y no funciona con el agente actual. Hasta que se publique uno nuevo en [Releases](https://github.com/Alexxio070/Alex-TFG-DAM/releases), compila la app (ver «Compilar desde el código fuente»).

Cuando haya un APK con login en Releases, descárgalo e instálalo en el móvil. Android avisará porque el APK está firmado con la clave de depuración y viene de fuera de la tienda: hay que permitir la instalación desde esa fuente.

### 4. Crear la cuenta y probar la conexión

1. Abre la TUI: si no hay ningún móvil conectado, la ventana **Emparejar el móvil** sale sola (también con la tecla `e`). Muestra un código de registro de un solo uso que caduca a los 10 minutos, junto a la dirección del PC, la huella del certificado y el identificador de iroh.
2. En la app, pulsa **Escanear QR** y apunta a la pantalla del PC. La app guarda la conexión, prueba la red local y, si no responde, iroh. Si prefieres escribir los datos, usa **Conectar con el agente**:
   - **Por red local:** modo **Local**, con el móvil en la misma red que el PC. Escribe la dirección que muestra la TUI (por ejemplo, `192.168.1.20:8443`) o pulsa **Buscar en la red**, y escribe la huella de 64 caracteres. Si no conecta, comprueba que el cortafuegos del PC permite el puerto 8443 (TCP) y, para la búsqueda, el 5353 (UDP).
   - **Desde cualquier red, por iroh:** modo **iroh**, y pega el identificador. Para probarlo, apaga el Wi-Fi del móvil y usa los datos.
3. Regístrate con el código (si escaneaste el QR, no hace falta: la app no lo pide), un usuario y una contraseña (mínimo 5 caracteres, un número y una mayúscula). Con la sesión iniciada, **Métricas** muestra los datos reales del PC.

> [!NOTE]
> El 19/11/2026 se probó con un móvil físico (Xiaomi Redmi 13C, Android 15) y la TUI abierta: registro, login y métricas por red local, y login completo por iroh con datos móviles.

### Compilar desde el código fuente

Para compilar la app tú mismo, además de lo anterior necesitas [Flutter](https://docs.flutter.dev/get-started/install) (Dart `^3.13.4`), el Android SDK con el NDK `29.0.14206865` y [Rust](https://rustup.rs/), porque el plugin `iroh_flutter` compila su núcleo en Rust la primera vez y tarda unos minutos.

```bash
cd App-movil
flutter pub get
flutter run                                          # móvil conectado o emulador
flutter build apk --release --target-platform android-arm64   # genera el APK
```

Para trabajar en el agente, instálalo en un entorno virtual con las herramientas de desarrollo:

```bash
cd agent
python3 -m venv .venv && .venv/bin/pip install -e ".[dev]"
.venv/bin/sysmote
```

Las pruebas se ejecutan con `.venv/bin/pytest` (en `agent/`) y `flutter test` (en `App-movil/`). El código se formatea con `.venv/bin/ruff format` (Python, en `agent/`) y `dart format -l 100` (Dart); `agent/uv.lock` fija las versiones de desarrollo para quien use `uv`.

## Cómo funciona

```
 Móvil Android            Internet / red local              PC Linux
 (app Flutter)   <---- iroh (QUIC cifrado) ---->   agente Python (FastAPI)
                                                    métricas, terminal, notas...
```

La app no sabe por qué vía llega la información: un mismo repositorio de datos elige entre conexión local (HTTP) y conexión por iroh según los Ajustes. En el PC, el agente expone una API local y un pequeño túnel iroh que reenvía las peticiones recibidas a esa API. iroh empieza usando un relé cifrado y, cuando puede, pasa a una conexión directa entre móvil y PC.

## Documentación

Todo el diseño está en [`doc/`](doc/):

- [`doc/documentos-generales-del-proyecto/`](doc/documentos-generales-del-proyecto/): memoria técnica, necesidades tecnológicas, plan de fases, decisiones tomadas e ideas de futuro.
- [`doc/ui/`](doc/ui/): especificación de la interfaz y estructura de la app.
- [`doc/agente/`](doc/agente/): especificación del agente y de su TUI, y sus tests.
- [`doc/iroh/`](doc/iroh/): qué es iroh, cómo está implementado, los problemas encontrados y las pruebas.
- [`doc/terminal/`](doc/terminal/): la terminal remota y las acciones rápidas.

## Estructura del repositorio

| Carpeta | Contenido | Stack |
|---|---|---|
| [`App-movil/`](App-movil/) | Cliente Android | Flutter/Dart, MVVM con `provider`, `xterm.dart` |
| [`agent/`](agent/) | Agente del PC | Python, FastAPI, Textual, `psutil`, iroh |
| [`doc/`](doc/) | Documentación | Markdown |

## Contribuir

Lee la [guía de contribución](CONTRIBUTING.md).

## Licencia

Sysmote se distribuye bajo la licencia [GNU GPL v3.0](LICENSE).

Sysmote no tiene relación con el producto del mismo nombre de Priente Software ([sysmote.com](https://sysmote.com/)) ni con el proyecto [freol35241/sysmote](https://github.com/freol35241/sysmote).
