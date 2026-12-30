# Necesidades Tecnológicas: Sysmote

Este documento parte de **lo que el proyecto necesita** y, para cada necesidad, explica qué tipo de tecnología la cubre, cuál se ha elegido y qué alternativas se descartaron y por qué.

Cada bloque sigue el mismo esquema:

- **Necesidad:** qué problema hay que resolver.
- **Tipo de tecnología:** qué categoría de herramienta lo resuelve.
- **Elección:** la opción concreta.
- **Alternativas descartadas:** qué más se consideró y por qué no.

---

## 1. Aplicación móvil

### 1.1 Desarrollar la app Android
- **Necesidad:** una app con interfaz gráfica, gráficas en vivo, formularios de login y una terminal.
- **Tipo de tecnología:** framework de desarrollo móvil.
- **Elección:** **Flutter (lenguaje Dart).**
  - Interfaz declarativa por componentes (*widgets*) y recarga en caliente (*hot reload*): los cambios se ven al instante, lo que acelera mucho el aprendizaje.
  - Dispone de un emulador de terminal maduro (xterm.dart, ver 1.2), que es la pieza más difícil de la app.
  - Tecnología no vista en el grado, lo que aporta valor académico. La normativa cita "Android Studio, Kotlin, Java", pero el tutor aceptó Flutter (26/09/2026).
  - Permite escribir código nativo Kotlin donde haga falta mediante *platform channels* (ver 4.2).
- **Alternativas descartadas:**
  - *Kotlin + Jetpack Compose (nativo Android):* ventajas reales (binding oficial de iroh, aunque para Android hay que compilarlo igualmente; acceso directo a Android, documentación oficial de Google), pero no tiene un emulador de terminal equivalente a xterm.dart. Las librerías de Termux funcionan, pero usan el sistema de vistas antiguo y están pensadas para terminales locales, lo que exigiría adaptarlas. Además, se ve parcialmente en el grado.
  - *React Native:* ecosistema de terminal menos maduro y un lenguaje más (JavaScript/TypeScript) sin ventaja clara para este proyecto.

### 1.2 Mostrar una terminal en el móvil
- **Necesidad:** interpretar el flujo de bytes de una shell remota (colores, cursor, secuencias de control) y dibujarlo en pantalla.
- **Tipo de tecnología:** librería de emulación de terminal (VT100/xterm).
- **Elección:** **xterm.dart** (licencia MIT). Soporta True Color, caracteres anchos y emojis, temas en tiempo de ejecución y teclados de móvil.
  - **Estado del paquete:** estable, pero sin versiones nuevas desde la 4.0.0 (febrero de 2024). Se fija esa versión y se comprueba que funciona con la versión de Flutter usada en el proyecto.
- **Alternativas descartadas:**
  - *WebView con xterm.js:* funciona, pero mezcla una web dentro de la app y complica la integración con el teclado.
  - *Librerías de Termux en Kotlin:* ver 1.1.

### 1.3 Paquetes de apoyo en Flutter

| Necesidad | Paquete previsto | Motivo |
|---|---|---|
| Peticiones HTTP | `http` | Llamadas REST al agente |
| WebSocket | El de Dart (`dart:io`) | Terminal y avisos; sin dependencia extra, y funciona también sobre un *stream* de iroh |
| Persistencia local de ajustes | `shared_preferences` | Guardar la dirección del agente, el modo de conexión y el resto de ajustes en el móvil |
| Nombre del móvil | `device_info_plus` | Enviar el fabricante y el modelo como nombre del dispositivo al entrar (versión 13.3.0, comprobada en pub.dev el 19/11/2026) |
| Gráficas | `CustomPainter` (del propio Flutter) | Gráficas de área de CPU, temperatura y RAM en vivo; sin dependencia extra |
| Terminal | `xterm` | Emulador de terminal (ver 1.2) |
| Iconos | `flutter_svg` | Iconos del diseño como SVG, con el color del tema |
| Abrir enlaces | `url_launcher` | Abrir en el navegador los enlaces de las notas |
| Guardar token y huella de forma segura | `flutter_secure_storage` | Usa el Keystore de Android |
| Comprobar la huella del certificado | `crypto` | Calcula el SHA-256 del certificado para compararlo con la huella guardada |
| Descubrir el PC en la red local | `bonsoir` | Cliente mDNS/DNS-SD, sobre el buscador de servicios de Android (versión 7.1.6, comprobada en pub.dev el 30/12/2026) |
| Escanear QR | `flutter_zxing` | Registro y emparejamiento con el QR de la TUI (versión 4.2.0, comprobada en pub.dev el 30/12/2026). Lee el QR en el móvil sin ML Kit ni servicios de Google; `mobile_scanner` se descartó por depender de ML Kit. Compila su motor en C++, así que hace falta un compilador también para los tests |
| Gestión de estado (ViewModels del patrón MVVM) | `provider` | Sencillo para empezar; Riverpod como alternativa si crece |

*Las versiones de los paquetes que aún no se usan se verifican al empezar su fase.*

---

## 2. Agente en el PC

### 2.1 Lenguaje y servidor
- **Necesidad:** un programa que se ejecute en segundo plano, acceda al sistema (procesos, métricas, sesiones de terminal) y atienda peticiones del móvil de forma concurrente.
- **Tipo de tecnología:** lenguaje con buen acceso al sistema + framework web asíncrono.
- **Elección:** **Python 3.11+ con FastAPI y Uvicorn.**
  - Python tiene las librerías de sistema más maduras para este caso (psutil, zeroconf, bindings de iroh) y permite desarrollar rápido.
  - FastAPI es asíncrono (*asyncio*): una misma instancia puede atender REST y varios WebSocket (terminal y avisos) a la vez sin bloquearse. Valida los datos automáticamente (con **Pydantic**, declarado como dependencia directa). La documentación de la API que genera (`/docs`) está desactivada en el agente.
- **Alternativas descartadas:**
  - *Go:* muy buen rendimiento y binario único, pero menos librerías listas para D-Bus y un segundo lenguaje nuevo que aprender a la vez que Dart.
  - *Rust:* máximo rendimiento y acceso nativo a iroh, pero curva de aprendizaje demasiado alta para el plazo.
  - *Flask:* síncrono por defecto; los WebSocket y la concurrencia son más incómodos.

### 2.2 Pseudoterminal (PTY)
- **Necesidad:** ejecutar la shell real del usuario de forma interactiva, como si fuera un emulador de terminal.
- **Tipo de tecnología:** interfaz de pseudoterminal del sistema operativo.
- **Elección:** el PTY lo crea **tmux** (2.2.1); el agente no maneja ninguno.
- **Alternativas descartadas:**
  - *Módulos estándar `pty`, `os`, `fcntl` y `termios`:* eran la elección inicial. En el prototipo, enganchar tmux a través de un PTY propio repetía parte del historial al volver (`../terminal/03-problemas-y-soluciones.md` §1).
  - *ptyprocess / pexpect:* cómodos, pero pensados para automatizar programas más que para una terminal interactiva asíncrona.
  - *Ejecutar comandos sueltos (subprocess):* no es interactivo, no carga el prompt ni los alias y no permite programas como `htop` o `vim`.

### 2.2.1 Sesiones persistentes de terminal (tmux)
- **Necesidad:** que un comando lanzado desde la app siga ejecutándose si la app se cierra, se limpia de recientes o se pierde la cobertura, y que el usuario pueda ver la misma terminal en la ventana del PC.
- **Tipo de tecnología:** multiplexor de terminal.
- **Elección:** **tmux**, instalado en el PC. Cada terminal es una sesión de tmux; la ventana del PC y la app son clientes de esa sesión. tmux guarda la salida, y su modo control (`tmux -C`) permite recuperarla sin repetir ni perder líneas.
- **Alternativas:**
  - *Cliente propio en el agente (PTY propio, buffer circular y `sysmote attach`):* sin dependencias nuevas, pero hay que programar y mantener lo que tmux ya hace. **Aplazada a muy largo plazo** (ver `06-ideas-de-futuro.md`).
  - *Zellij:* alternativa equivalente, menos extendida; no se elige.
  - *PTY ligado a la conexión (diseño inicial):* el comando se corta al desconectar. Tampoco se usa como alternativa si falta tmux: serían dos implementaciones de lo mismo.
  - *Abrir una terminal gráfica y leer su salida:* los emuladores no ofrecen una forma genérica de leer su pantalla desde fuera.
- **Dependencia del sistema:** `tmux` no lo instala `pipx`. Versión mínima: **3.2**, según su registro de cambios (consultado el 23/12/2026); solo se ha ejecutado la 3.8a. Su licencia no se ha verificado.
- Detalle en [`../terminal/`](../terminal/README.md).

### 2.3 Métricas del sistema
- **Necesidad:** leer CPU, RAM, swap, discos, temperaturas y carga.
- **Tipo de tecnología:** librería de telemetría del sistema.
- **Elección:** **psutil.** Unifica la lectura de `/proc` y `/sys` con una API sencilla y muy probada.
- **Alternativas descartadas:** *leer `/proc` a mano:* más trabajo y más errores sin ventaja real.

### 2.4 Energía y sesión
*Fuera del proyecto desde el 27/11/2026 (`07` §3.10). Se conserva como referencia.*

- **Necesidad:** apagar, reiniciar, suspender, hibernar y bloquear la sesión sin privilegios de root.
- **Tipo de tecnología:** comunicación entre procesos del sistema (IPC).
- **Elección:** **D-Bus con la librería dbus-fast**, hablando con **systemd-logind**. Es la interfaz oficial para estas acciones desde un usuario normal y respeta las políticas de polkit.
- **Alternativas descartadas:**
  - *Ejecutar `systemctl` o `loginctl` con subprocess:* funciona, pero es más frágil (parseo de texto, errores menos claros). Útil como plan B.
  - *dbus-python:* más antiguo, no asíncrono.

### 2.5 Ejecutar acciones rápidas
- **Necesidad:** lanzar comandos guardados sin bloquear el agente, ver su salida en directo, poder cortarlos y guardar cómo han acabado, aunque la app se cierre o el agente se reinicie.
- **Tipo de tecnología:** ejecución de procesos en sesiones persistentes.
- **Elección (23/12/2026):** **las mismas sesiones de tmux que la terminal** (§2.2). El comando se ejecuta en el shell del usuario y, al terminar, un aviso de tmux (*hook* `pane-died`) lanza un proceso que guarda el código de salida y el final de la salida en SQLite. Detalle en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md).
- **Alternativas descartadas:**
  - *`asyncio.create_subprocess_shell`:* era la elección inicial. Obligaba a un motor de ejecución propio (salida, cancelación y grupos de procesos) que repetía lo que ya hace la terminal, y el comando no sobrevivía a un reinicio del agente.
  - *Colas de tareas (Celery, RQ):* requieren un broker externo; excesivo para ejecuciones de un solo usuario.

### 2.6 Interfaz del agente en el PC (TUI y comandos)
- **Necesidad:** manejar el agente desde el PC: configuración inicial y QR de registro, QR de emparejamiento, instalar o quitar el servicio, estado, cambiar la contraseña, cerrar la sesión, notas del espacio compartido y exportaciones de la base de datos. Además, dos comandos que no puede lanzar una persona desde una interfaz: `sysmote serve` (lo arranca systemd) y `sysmote notify "mensaje"` (scripts y *hooks*).
- **Tipo de tecnología:** framework de interfaz de texto (TUI) y framework de CLI.
- **Elección (decidida el 12/10/2026):**
  - **Textual** para la TUI: al escribir `sysmote` se abre un panel que se maneja con el teclado. Es un framework de Python para aplicaciones de terminal (licencia MIT), con widgets como `DataTable`, pantallas modales y una API de *workers* para tareas largas o de red sin bloquear la interfaz.
  - **Typer** solo para `sysmote serve` y `sysmote notify`.
  - **qrcode** para dibujar el QR en la terminal (licencia BSD; el agente usa su matriz, `get_matrix()`, y la pinta con bloques de texto).
- **Alternativas descartadas:**
  - *Solo CLI con Typer:* el autor prefiere botones para no tener que recordar comandos.
  - *curses* (estándar de Python): de bajo nivel, hay que dibujar a mano cada elemento.
  - *urwid:* librería de interfaces de terminal más antigua y con menos componentes listos para usar.
  - *segno* en lugar de qrcode: también válida; qrcode es suficiente.

---

## 3. Comunicación

### 3.1 Protocolo de comunicación entre app y agente
- **Necesidad:** peticiones puntuales (login, métricas, guardar una nota) y flujos continuos (terminal, avisos).
- **Tipo de tecnología:** API HTTP + canal bidireccional persistente.
- **Elección:** **REST (HTTP/JSON)** para lo puntual y **WebSocket** para lo continuo. Ambos los ofrece FastAPI de forma nativa; para WebSocket hay que instalar además el paquete `websockets`.
- **Alternativas descartadas:**
  - *gRPC:* potente, pero añade generación de código y complejidad innecesaria.
  - *MQTT:* requiere un broker intermedio.

### 3.2 Descubrimiento en red local
- **Necesidad:** que la app encuentre el PC en la Wi-Fi de casa sin escribir la IP.
- **Tipo de tecnología:** mDNS / DNS-SD (Zeroconf).
- **Elección:** **zeroconf** (Python) para anunciar el servicio y **bonsoir** (Flutter) para encontrarlo. Es el mismo estándar que usan impresoras y Chromecast. `zeroconf` (versión 0.154.1, comprobada en PyPI el 30/12/2026; LGPL-2.1 o posterior) convive con Avahi, el servicio mDNS habitual en Linux.
- **Alternativas descartadas:** *broadcast UDP propio:* reinventar un estándar existente.
- **Nota sobre Android 17 (`ACCESS_LOCAL_NETWORK`):** detalle y estado en `01-memoria-tecnica.md` §10.

### 3.3 Acceso desde fuera de casa
- **Necesidad:** conectar desde 4G/5G u otra red sin abrir puertos del router, sin VPN y sin instalar nada más en el móvil.
- **Criterio de elección:** el requisito de producto es que el usuario solo instale la app, sin tocar el router, sin VPN y sin cuentas. De ahí salen cinco criterios: (1) que vaya dentro de la app, (2) que no pida permisos de red del sistema, (3) que atraviese el NAT sin configuración, (4) que el cifrado sea de extremo a extremo y (5) que no dependa de una cuenta de terceros.
- **Tipo de tecnología:** librería P2P con travesía de NAT y relé de respaldo.
- **Elección:** **iroh (1.x).** Identifica cada equipo por su clave pública. La conexión empieza a través de un relé cifrado y después iroh intenta convertirla en directa atravesando el NAT; si no lo consigue, sigue por el relé. Ofrece bindings oficiales para Python (agente) y Kotlin y relés públicos gratuitos (según iroh, solo para desarrollo y uso personal, con límite de tráfico; suficientes para el TFG). Licencia MIT/Apache-2.0.
  - **Versiones (consultadas el 02/10/2026):** núcleo 1.3.0 (28/09/2026); bindings de Python y Kotlin 1.1.0 (16/07/2026). El agente usa ya el binding de Python 1.2.0 (`agent/pyproject.toml` exige `iroh>=1.2.0`, desde la fase 2). La app no usa el de Kotlin, que no publica paquete para Android, sino el plugin `iroh_flutter` (ver 4.2). El de Python, en Linux, solo tiene paquetes `manylinux_2_28` (glibc 2.28 o superior, x86_64 y aarch64): no hay versión para musl ni para ARM de 32 bits.
- **Alternativas descartadas:**
  - *WireGuard:* es un protocolo de túnel; no incluye descubrimiento de equipos ni relé, así que alguien tiene que repartir endpoints y claves y mantener un extremo alcanzable. En Android funciona como VPN del sistema (`VpnService`) y Android solo permite **una VPN activa** a la vez (consultado el 24/11/2026 en la documentación de Android): si el usuario ya usa otra, habría conflicto.
  - *Tailscale:* resuelve el NAT con un servidor de coordinación y relés DERP y funciona bien, pero requiere una app aparte, el permiso de VPN del sistema y una cuenta con un proveedor de identidad (consultado el 24/11/2026 en su documentación). No es una librería que se pueda integrar en la app Flutter.
  - *WebRTC con STUN/TURN propios:* exige programar la señalización y alojar y pagar servidores. Queda como **respaldo** solo si iroh da problemas reales (decisión del 27/09/2026).
  - *Relé propio:* exige programar el cifrado de extremo a extremo y mantener un servidor indefinidamente.
  - *Cloudflare Tunnel:* requiere cuenta y dominio, y el cifrado TLS termina en Cloudflare.
  - *Abrir puertos del router:* contradice el requisito de configuración mínima y expone el agente a Internet.
- **El relé es el punto de encuentro, no solo un respaldo.** El agente está detrás de un NAT: para que dos equipos se conecten directamente tienen que enviarse paquetes a la vez, y para ponerse de acuerdo necesitan un canal, que es el relé. Por eso una conexión nueva (arranque, reconexión, cambio de red) empieza siempre por él y solo pasa a directa si la travesía del NAT lo consigue; si no, sigue por el relé. La app conecta con el identificador del agente, sin sus direcciones directas, porque estas cambian en cada arranque. Es el mismo principio que usan Tailscale (coordinación y DERP) y WebRTC (señalización y STUN/TURN). Una conexión ya directa sobrevive a una caída del relé, pero crear una nueva no.
- **Limitaciones asumidas:** WireGuard y Tailscale son más maduros y más auditados que iroh 1.x. Según la documentación de iroh (consultada el 24/11/2026), sus relés públicos son para desarrollo, sin garantías de disponibilidad y con límite de tráfico; para un producto real harían falta relés propios o de pago. Mejoras posibles en `06-ideas-de-futuro.md`.
- **Pruebas que lo respaldan:** conexión en una red restrictiva real y con el UDP saliente bloqueado, que cae al relé y sigue funcionando (`doc/iroh/04-pruebas.md`). No está medido cuánto tiempo pasa la conexión en directa y cuánto en relé.

---

## 4. Integración con Android

### 4.1 Mantener la conexión en segundo plano
- **Necesidad:** recibir notificaciones del PC y mantener el túnel aunque la app esté minimizada.
- **Tipo de tecnología:** servicio en primer plano de Android (*foreground service*) + notificaciones locales.
- **Elección:** un **servicio en primer plano** propio, en Kotlin, que también muestra las notificaciones (30/12/2026).
  - **Tipo:** `connectedDevice`, que no tiene límite de horas. Exige los permisos `FOREGROUND_SERVICE_CONNECTED_DEVICE` y, para una conexión por red, `CHANGE_NETWORK_STATE`.
  - **Permisos que concede el usuario:** mostrar notificaciones (Android 13+) y quitar la optimización de batería.
  - Cómo funciona, límites de Android y de los fabricantes (Xiaomi y otros) y pruebas: [`doc/ui/segundo-plano.md`](../ui/segundo-plano.md).
- **Alternativas descartadas:**
  - *Firebase Cloud Messaging:* requiere cuenta de Firebase y un servidor intermediario que envíe los avisos.
  - *`flutter_local_notifications` 23.2.0:* pide `compileSdk` 37 y AGP 9.1.1, y el proyecto usa 36 y 9.1.0.
  - *Tipo `dataSync`:* con `targetSdk` 35 o superior se detiene tras 6 horas cada 24.

### 4.2 Usar iroh desde Flutter
- **Necesidad:** llamar a la librería iroh desde la app. iroh no tiene binding oficial para Flutter.
- **Tipo de tecnología:** plugin de Flutter que expone la API de iroh en Dart.
- **Elección:** plugin **`iroh_flutter`** de pub.dev (1.3.0 en `pubspec.yaml`; comunitario, no de n0). Compila el núcleo Rust para Android con cargokit y `cargo-ndk` en el primer build y exige fijar el NDK (`ndkVersion` en `App-movil/android/app/build.gradle.kts`). Elegido en la fase 2; cómo se usa y los problemas encontrados: `doc/iroh/02-implementacion.md` y `03-problemas-y-soluciones.md`.
- **Alternativas descartadas:**
  - *Platform channel con un módulo Kotlin mínimo sobre el binding oficial de Kotlin:* el binding publicado no incluye Android y habría que compilar iroh-ffi con Rust y el NDK igualmente.
  - *flutter_rust_bridge con el núcleo Rust de iroh, escrito a mano:* más trabajo que el plugin.

---

## 5. Seguridad

### 5.1 Cifrado del tráfico
- **Necesidad:** que nadie pueda leer ni modificar el tráfico, incluida la terminal.
- **Tipo de tecnología:** TLS con certificado autofirmado y fijado (*certificate pinning*).
- **Elección:** **TLS** (el servidor acepta 1.2 y 1.3: no se fuerza la 1.3 para no dejar fuera a clientes antiguos) con un certificado que el agente genera la primera vez que arranca (librería `cryptography` 50.0, versión comprobada en PyPI el 18/11/2026). La app guarda su huella al escanear el QR. Dentro del túnel iroh no se añade este TLS: iroh ya cifra con QUIC (TLS 1.3) y autentica al agente por su clave pública, así que el identificador iroh cumple el papel de la huella y el login sigue siendo obligatorio. Se descartó repetir el TLS dentro del túnel porque `SecureSocket` de Dart está pensado para sockets y no para un *stream* arbitrario como el de iroh (no se ha comprobado con una prueba).
- **Alternativas descartadas:** *certificados de una autoridad pública (Let's Encrypt):* requieren dominio público; no aplica a un PC doméstico.

### 5.2 Autenticación
- **Necesidad:** que solo el propietario pueda usar el agente.
- **Tipo de tecnología:** contraseña con hash + tokens de sesión.
- **Elección:** **contraseña con Argon2** (`argon2-cffi` 25.1, versión comprobada en PyPI el 18/11/2026) y **tokens de sesión opacos** (aleatorios) guardados con hash en SQLite. Se pueden revocar al instante («Cerrar sesión» en la TUI).
- **Alternativas descartadas:**
  - *JWT:* no se pueden revocar hasta que caducan; con un único dispositivo no aportan nada frente a tokens opacos.
  - *2FA (TOTP):* descartado para mantener la configuración mínima; se compensa con límite de intentos y contraseña robusta.

---

## 6. Persistencia

### 6.1 Base de datos
- **Necesidad:** guardar de forma persistente y relacionada los usuarios, sesiones, intentos y solicitudes de login, códigos de registro, grupos, acciones rápidas, ejecuciones, reglas de alerta, notificaciones y notas (11 tablas; diseño en `01` §6).
- **Tipo de tecnología:** base de datos relacional embebida.
- **Elección:** **SQLite** con el módulo estándar `sqlite3`, en `~/.local/share/sysmote/sysmote.db`, creada con el script `agent/sysmote/schema.sql`. Sin servidor que instalar ni mantener, con transacciones, claves foráneas y borrado en cascada. SQLite trae las claves foráneas desactivadas por defecto, así que el agente ejecuta `PRAGMA foreign_keys = ON` en cada conexión; sin eso no se aplican ni las claves foráneas ni el `ON DELETE CASCADE`.
- **Alternativas descartadas:**
  - *MySQL / PostgreSQL:* requieren un servidor aparte; excesivo para un agente de un solo usuario y contrario a la instalación mínima.
  - *Firebase:* los datos saldrían del PC a un servicio externo, en contra del diseño sin servidores de terceros.
  - *Todo en JSON:* sin relaciones ni transacciones; riesgo de corrupción con escrituras concurrentes.

### 6.2 Acceso a los datos
- **Necesidad:** que el resto del agente no dependa de cómo se guardan los datos y que el acceso esté organizado por entidades.
- **Tipo de tecnología:** patrón repositorio.
- **Elección:** **un módulo repositorio por entidad** (`usuario_repository.py`, `grupo_repository.py`, `accion_repository.py`…), con funciones que reciben la conexión y ejecutan consultas SQL parametrizadas. No guardan estado, así que no necesitan ser clases. Los servicios de negocio solo usan los repositorios.
- **Alternativas descartadas:** *ORM (SQLAlchemy):* añade otra herramienta que aprender; con pocas tablas sencillas, SQL directo en repositorios es más claro y más fácil de explicar en la memoria.

### 6.3 Configuración
- **Necesidad:** ajustes editables a mano. Hoy son dos: la duración del bloqueo por intentos de login y si el agente se anuncia en la red local.
- **Elección:** fichero **TOML** en `~/.config/sysmote/config.toml` (lectura con `tomllib`, estándar desde Python 3.11). El agente solo lo lee: ni la TUI ni la app lo escriben.
- **Alternativas descartadas:** *guardarlo en la BD:* menos cómodo de editar y de documentar.

---

## 7. Ejecución y distribución

### 7.1 Ejecutar el agente en segundo plano
- **Necesidad:** que el agente arranque solo y se recupere si falla.
- **Tipo de tecnología:** gestor de servicios del sistema.
- **Elección:** **servicio de usuario de systemd**, con *linger* opcional para que arranque sin iniciar sesión (necesario para el reinicio remoto).
- **Alternativas descartadas:** *autostart del escritorio (.desktop):* solo arranca con sesión gráfica; *cron `@reboot`:* no reinicia el agente si falla.

### 7.2 Instalar el agente
- **Necesidad:** instalación sencilla en cualquier distribución.
- **Tipo de tecnología:** gestor de paquetes de aplicaciones Python.
- **Elección:** **pipx**, con el agente publicado en PyPI con el nombre `sysmote` (como alternativa, `pip install sysmote` dentro de un entorno virtual). `pipx` crea un entorno aislado automáticamente y usa el Python de la distribución. El binding de iroh (ver 3.3) solo publica paquetes para Linux `manylinux_2_28` y no publica código fuente, así que el agente no es compatible con distribuciones basadas en musl (como Alpine). Las otras dependencias compiladas (cryptography, argon2) sí tienen paquetes para musl.
- **Dependencias del sistema:** `pipx` solo instala paquetes de Python. `tmux` y la terminal gráfica del usuario se instalan con el gestor de la distribución (ver 2.2.1).
- **Alternativas descartadas:**
  - *PyInstaller:* el binario queda ligado a la glibc de la máquina de compilación.
  - *`pip install` directo:* bloqueado en distribuciones modernas fuera de entornos virtuales.
  - *Flatpak / Snap:* para acceder al PTY del sistema y a D-Bus habría que desactivar su aislamiento, lo que anula su ventaja.
  - *Paquetes nativos (.deb, AUR…):* uno por distribución; trabajo futuro.

### 7.3 Distribuir la app
- **Necesidad:** que el usuario instale la app fácilmente.
- **Tipo de tecnología:** distribución de APK.
- **Elección:** **APK en las releases del repositorio.**
- **Alternativas descartadas (para el TFG):** *Google Play* (requiere cuenta de desarrollador y revisión) y *F-Droid* (proceso de inclusión largo). Ambas quedan como trabajo futuro.

---

## 8. Calidad: arquitectura, versiones y pruebas

### 8.1 Organización del código
- **Necesidad:** capas diferenciadas y código mantenible (requisito del proyecto).
- **Tipo de tecnología:** patrones de arquitectura.
- **Elección:**
  - **App:** patrón **MVVM** (vistas → ViewModels con `provider` → repositorios → servicios de red). Cada repositorio tiene una versión simulada, que hoy solo usan los tests.
  - **Agente:** capas **rutas de la API → servicios → repositorios → modelos**.
- **Alternativas descartadas:** *BLoC (Flutter):* más potente pero con más código repetitivo; excesivo para quien empieza.

### 8.2 Control de versiones
- **Necesidad:** historial del trabajo y uso adecuado de ramas y commits (requisito del proyecto).
- **Elección:** **Git**, un repositorio (`App-movil/` + `agent/`) alojado en GitHub, que además sirve para publicar el APK en *releases*. Ramas: `07` §7. Formato de los commits: [`CONTRIBUTING.md`](../../CONTRIBUTING.md).
- **Alternativas descartadas:** *dos repositorios separados:* complica mantener sincronizadas app y agente.

### 8.3 Pruebas automáticas
- **Necesidad:** comprobar que la lógica funciona y no se rompe al añadir cambios.
- **Elección:** **pytest** en el agente (repositorios, reglas de negocio, autenticación, reglas de alerta) y **flutter_test** en la app (validaciones de formularios). Los tests de la API usan `httpx2` en vez de `httpx`, que Starlette marca como obsoleto.
- **Alternativas descartadas:** *unittest* (estándar, pero más verboso que pytest).

### 8.4 Entorno de pruebas
- **Necesidad:** probar la app aunque la red del centro bloquee la comunicación entre el móvil y el PC.
- **Tipo de tecnología:** conexión directa entre dispositivos sin red externa.
- **Elección:**
  - **móvil físico por red local** (método principal): el móvil y el portátil en la misma Wi-Fi;
  - **emulador de Android Studio** (`10.0.2.2` apunta al anfitrión); iroh también funciona en él (30/12/2026), pero la red real solo se prueba en el móvil físico;
  - **punto de acceso del móvil** para probar como LAN real.
- **Alternativas descartadas:** *`adb reverse` por USB:* se usó en la fase 1 y está obsoleto desde el 19/11/2026, porque la red local y iroh ya funcionan en el móvil; *usar la red del centro:* no garantizada; *máquina virtual accesible por red:* mismo problema de red.
