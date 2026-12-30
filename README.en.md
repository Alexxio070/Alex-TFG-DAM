# Sysmote

**English** | [Español](README.md)

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/app-Flutter-02569B.svg)
![Python 3.11+](https://img.shields.io/badge/agent-Python%203.11%2B-3776AB.svg)
![Status: in development](https://img.shields.io/badge/status-in%20development-orange.svg)

**Manage your Linux PC from your phone, wherever you are, without opening router ports or setting up a VPN.**

> [!WARNING]
> **Work in progress: reviewed by the author with AI assistance, without an external audit, and only tested on one physical phone (Xiaomi Redmi 13C, Android 15).** There is now a login (Argon2 passwords and token sessions) and connections are encrypted: HTTPS with the certificate fingerprint pinned on the local network, and iroh's own encryption from outside. It is still a beta: use it for testing only. The agent listens on the whole local network (`0.0.0.0:8443`); without a session only `/estado`, registration, login and checking or cancelling a pending login request respond.

Sysmote has two parts that are developed together:

- **An Android app** (Flutter) that is the client: it shows the PC's status and sends it commands.
- **An agent on the PC** (Python) that does the real work: it measures the system, opens terminals, runs actions and stores the data. It includes a terminal interface (`sysmote`) to configure it.

To reach the PC from outside your home network it uses [iroh](https://www.iroh.computer/), a peer-to-peer (P2P) connection library that gets through routers and firewalls without configuring them.

It is a final-year project for the Cross-Platform Application Development (DAM) vocational degree, and it is open source.

## Screenshots

The app interface is currently in Spanish.

### App

<div align="center">

<table>
  <tr>
    <td align="center"><img src="doc/img/app-inicio.png" width="200" alt="Home"><br><sub>Home (quick actions)</sub></td>
    <td align="center"><img src="doc/img/app-metricas.png" width="200" alt="Metrics"><br><sub>Live metrics</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="doc/img/app-terminal.png" width="200" alt="Terminal"><br><sub>Terminal</sub></td>
    <td align="center"><img src="doc/img/app-notas.png" width="200" alt="Notes"><br><sub>Notes</sub></td>
  </tr>
</table>

</div>

All screens work with the real agent, after logging in.

### PC TUI (`sysmote`)

<div align="center">

<table>
  <tr>
    <td align="center"><img src="doc/img/tui-panel.png" width="420" alt="Panel"><br><sub>Panel</sub></td>
    <td align="center"><img src="doc/img/tui-emparejar.png" width="420" alt="Pairing the phone"><br><sub>Pairing the phone</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="doc/img/tui-servicio.png" width="420" alt="Service"><br><sub>Service</sub></td>
    <td align="center"><img src="doc/img/tui-base-de-datos.png" width="420" alt="Database"><br><sub>Database</sub></td>
  </tr>
</table>

</div>

Everything is on one screen and each action has a key. The screenshots use sample data.

## Features

| Feature | Status |
|---|---|
| Live PC metrics: CPU, temperature, RAM and disks, with charts | Available |
| Access from outside your home network through iroh (relay and direct connection) | Available |
| Login, one-time registration code, single session and unpairing | Available; tested on a physical phone over the local network and over iroh |
| App settings (units, theme, connection mode) | Available |
| Remote terminal with the user's real shell (persistent tmux sessions) | Available; tested on a physical phone over the local network and over iroh |
| Quick actions (saved commands, with history) | Available; tested on a physical phone over the local network and over iroh |
| PC notifications: `sysmote notify`, quick action finished and alert rules (CPU, RAM, temperature and disk) | Available; tested on a physical phone over iroh, with the phone locked |
| Shared space for notes and links between phone and PC | Available; tested on a physical phone over iroh |
| Pairing by scanning a QR | Available; tested on a physical phone |
| Finding the PC on the local network (mDNS) | Available; tested on a physical phone, except for a change of the PC's IP |

## Current status

December 2026. The app and the agent now have a login: the account is created with a one-time code given by the TUI, and the PC's real metrics only show with a session open, both over the local network (with HTTPS) and from another network through iroh. Both paths have been tested with the login on a physical phone. The remote terminal opens the PC's real shell over both paths, and its sessions keep running even if the app is closed. Quick actions run saved commands with one tap and keep their history. Notifications from the PC reach the phone even when it is locked; whether some manufacturers cut them off after hours in the background is still to be checked. Notes are shared between the phone and the PC, and a new installation pairs and creates the account by scanning a QR. The agent is installed with `pipx` and can keep running as a user service (see below); the service has not been tested on a clean machine yet.

> [!IMPORTANT]
> The APK in the `v0.1-beta` release **predates the login** and does not work with the current agent. Until a new one is published, build the app from the source code (see below).

## Roadmap

- [x] Complete app interface, with sample data
- [x] Agent with real metrics and TUI
- [x] Remote access through iroh
- [x] Login, secure pairing and encryption (TLS)
- [x] Agent installation as a user service
- [x] Real remote terminal
- [x] Quick actions
- [x] Notifications and alert rules
- [ ] Processes
- [x] Shared notes between phone and PC (also from other apps' Share menu)
- [x] QR scanner in the app
- [x] Automatic discovery on the local network

## Known limitations

- **Unpairing on uninstall:** uninstalling the app from the phone or the agent from the PC does not unpair them automatically. Android does not notify an app when it is uninstalled, and the app cannot tell an uninstalled agent from a PC that is switched off or offline. Use "Unpair" (the `d` key in the TUI or the button in the app); the session also expires by itself 7 days after login.
- **Lockout by attempts:** the login attempt limit is per account, not per address, because over iroh every connection arrives from `127.0.0.1`. Anyone who can reach the agent can lock the owner out of login for a few minutes with five failed attempts. The `r` key in the TUI lifts the lockout.
- **Changing networks:** the app only chooses between the local network and iroh when it scans the QR. If it was paired over the local network, switch to iroh in Ajustes (Settings) when away from home.

## Installation and usage

**Requirements:** a 64-bit Linux PC (glibc 2.28 or later) with Python 3.11 or later, Git and [pipx](https://pipx.pypa.io/), and an Android 7 or later phone (arm64). Keeping the agent running as a service requires systemd. The remote terminal needs `tmux` 3.2 or later and, only to also see it in a window on the PC, a graphical terminal (kitty, Konsole…); both are installed with your distribution's package manager.

### 1. Install the agent

```bash
git clone https://github.com/Alexxio070/Alex-TFG-DAM.git
pipx install ./Alex-TFG-DAM/agent
sysmote
```

> [!NOTE]
> The agent is also on PyPI (`pipx install sysmote`), but the published version, 0.1.0, predates the service: with it, the TUI must stay open while you use the app.

`sysmote` opens the TUI and starts the agent: HTTPS on port 8443, an internal HTTP only on `127.0.0.1:8444`, and the iroh tunnel. It stops when you leave the TUI, unless you install the service.

### 2. Keep it running (optional)

In the TUI, press `s` and choose **Instalar servicio** (Install service). It is a systemd service of your own user, without root or sudo: it starts when you log in, restarts if it fails, and the TUI no longer needs to be open.

- **Arrancar sin iniciar sesión** (Start without logging in, *linger*): the agent starts when the PC boots, before anyone logs in. It is needed to connect after a remote reboot.
- **Status:** the same window shows whether the service is running and which dependencies are missing. The log is available with `journalctl --user -u sysmote`.
- **Quitar servicio** (Remove service): stops and deletes it, without touching your account. The app gets no notice: if you want it to forget the PC, press «Desemparejar» (Unpair) in its settings first. Remove the service before uninstalling the agent with `pipx uninstall sysmote`.

### 3. Install the app

> [!IMPORTANT]
> The APK in the `v0.1-beta` release predates the login and does not work with the current agent. Until a new one is published in [Releases](https://github.com/Alexxio070/Alex-TFG-DAM/releases), build the app (see "Building from source").

Once there is an APK with the login in Releases, download it and install it on your phone. Android will warn you because the APK is signed with the debug key and comes from outside the store: you need to allow installation from that source.

### 4. Create the account and test the connection

1. Open the TUI: if no phone is connected, the **Emparejar el móvil** (Pair the phone) window opens by itself (also with the `e` key). It shows a one-time registration code that expires after 10 minutes, next to the PC's address, the certificate fingerprint and the iroh identifier.
2. In the app, tap **Escanear QR** (Scan QR) and point at the PC's screen. The app saves the connection, tries the local network and, if there is no answer, iroh. To type the data instead, use **Conectar con el agente** (Connect to the agent):
   - **Over the local network:** **Local** mode, with the phone on the same network as the PC. Type the address shown in the TUI (for example, `192.168.1.20:8443`) or tap **Buscar en la red** (Search the network), and type the 64-character fingerprint. If it does not connect, check that the PC's firewall allows port 8443 (TCP) and, for the search, 5353 (UDP).
   - **From any network, through iroh:** **iroh** mode, and paste the identifier. To test it, turn off the phone's Wi-Fi and use mobile data.
3. Register with the code (not needed if you scanned the QR: the app does not ask for it), a username and a password (at least 5 characters, a number and a capital letter). Once logged in, **Métricas** (Metrics) shows the PC's real data.

> [!NOTE]
> On 19/11/2026 this was tested with a physical phone (Xiaomi Redmi 13C, Android 15) and the TUI open: registration, login and metrics over the local network, and a full login over iroh with mobile data.

### Building from source

To build the app yourself, on top of the above you need [Flutter](https://docs.flutter.dev/get-started/install) (Dart `^3.13.4`), the Android SDK with NDK `29.0.14206865` and [Rust](https://rustup.rs/), because the `iroh_flutter` plugin compiles its Rust core the first time, which takes a few minutes.

```bash
cd App-movil
flutter pub get
flutter run                                          # phone connected or emulator
flutter build apk --release --target-platform android-arm64   # builds the APK
```

To work on the agent, install it in a virtual environment with the development tools:

```bash
cd agent
python3 -m venv .venv && .venv/bin/pip install -e ".[dev]"
.venv/bin/sysmote
```

Tests are run with `.venv/bin/pytest` (in `agent/`) and `flutter test` (in `App-movil/`). Code is formatted with `.venv/bin/ruff format` (Python, in `agent/`) and `dart format -l 100` (Dart); `agent/uv.lock` pins the development versions for anyone using `uv`.

## How it works

```
 Android phone              Internet / local network              Linux PC
 (Flutter app)   <---- iroh (encrypted QUIC) ---->   Python agent (FastAPI)
                                                      metrics, terminal, notes...
```

The app does not know which path the data takes: a single data repository chooses between a local connection (HTTP) and an iroh connection according to the Settings. On the PC, the agent exposes a local API and a small iroh tunnel that forwards the requests it receives to that API. iroh starts by using an encrypted relay and, when it can, switches to a direct connection between phone and PC.

## Documentation

The whole design is in [`doc/`](doc/) (written in Spanish):

- [`doc/documentos-generales-del-proyecto/`](doc/documentos-generales-del-proyecto/): technical report, technology needs, phase plan, decisions made and future ideas.
- [`doc/ui/`](doc/ui/): interface specification and app structure.
- [`doc/agente/`](doc/agente/): agent and TUI specification, and its tests.
- [`doc/iroh/`](doc/iroh/): what iroh is, how it is implemented, the problems found and the tests.
- [`doc/terminal/`](doc/terminal/): the remote terminal and quick actions.

## Repository structure

| Folder | Contents | Stack |
|---|---|---|
| [`App-movil/`](App-movil/) | Android client | Flutter/Dart, MVVM with `provider`, `xterm.dart` |
| [`agent/`](agent/) | PC agent | Python, FastAPI, Textual, `psutil`, iroh |
| [`doc/`](doc/) | Documentation | Markdown |

## Contributing

Read the [contributing guide](CONTRIBUTING.md).

## License

Sysmote is distributed under the [GNU GPL v3.0](LICENSE) license.

Sysmote is not related to the product of the same name by Priente Software ([sysmote.com](https://sysmote.com/)) or to the [freol35241/sysmote](https://github.com/freol35241/sysmote) project.
