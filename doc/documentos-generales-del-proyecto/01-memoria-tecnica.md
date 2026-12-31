# Memoria Técnica: Sysmote

**Título del proyecto:** Sysmote — Administración remota de tu PC Linux desde el móvil
**Tipo:** Proyecto final de DAM — aplicación móvil Android con backend propio
**Plataformas:** Android (cliente) — GNU/Linux con systemd (agente)
**Entorno de referencia:** Android 7+ (probado en Android 15) · KDE Plasma 6 · systemd · Python 3.11+
**Estado:** implementación en curso; estado por fase en `04-plan-de-fases.md`. Decisiones vigentes en `07-resumen-decisiones-y-contexto.md` §3.

---

## 1. Resumen

Sysmote es una herramienta de código abierto para **administrar un PC con GNU/Linux desde el móvil cuando no estás delante de él**, tanto desde la red de casa como desde fuera (4G/5G u otra Wi-Fi), sin configurar el router ni instalar nada más en el móvil.

El sistema tiene dos piezas: **una app Android** hecha con Flutter y **un agente en el PC** escrito en Python (FastAPI) que se ejecuta como servicio de usuario de systemd. Sus funciones (terminal remota, monitorización, procesos, acciones rápidas, espacio compartido de notas y notificaciones) se detallan en §3.

La filosofía de diseño es: **solo se incluyen funciones que tienen sentido estando lejos del equipo**. Lo que únicamente es útil delante del PC (control multimedia, portapapeles, personalización del escritorio…) queda fuera del alcance y se recoge en `06-ideas-de-futuro.md`.

El desarrollo es incremental: una primera **beta (v0.1)** con la interfaz definitiva, las métricas y la conexión por iroh, y versiones posteriores que amplían el sistema sobre esa base (`04`).

---

## 2. Motivación y valor diferencial

Las herramientas existentes cubren partes del problema, pero ninguna lo resuelve completo: KDE Connect solo sirve cerca del PC y en la misma red; los clientes SSH móviles exigen exponer el PC a Internet y no monitorizan ni avisan; Cockpit no es una app móvil. Comparativa completa en §11.

**Valor diferencial:** una única app que combina terminal real, monitorización, procesos, acciones rápidas, espacio compartido y avisos, y que funciona desde cualquier sitio con una configuración mínima.

> KDE Connect es una herramienta para cuando estás cerca del PC; Sysmote es una herramienta para cuando no lo estás.

---

## 3. Módulos funcionales

### Módulo A — Terminal remota
- **La sesión es del agente, no de la conexión.** La app solo pide al agente «abre una terminal y ejecuta esto». El agente crea una sesión de **tmux** con la shell configurada del usuario (`$SHELL`) en modo login (`-l`), así que se cargan sus alias, variables y prompt (Starship, Oh My Zsh…), y la app se engancha para ver la salida en tiempo real y teclear.
- **Persistencia:** si la app se cierra, pasa a segundo plano, se limpia de recientes o se pierde la cobertura, **la sesión y el comando siguen** en el PC. Al volver, la app se reengancha y recupera la salida que se perdió. Esto permite, por ejemplo, actualizar el sistema desde el móvil sin riesgo de dejarlo a medias.
- **Ventana en el PC, opcional:** con el ajuste activado (viene desactivado), cada terminal nueva abre también una ventana de la terminal gráfica del usuario (kitty, Konsole…) conectada a la misma sesión, para que al volver al PC se vea lo ocurrido. El tamaño lo decide el móvil.
- **Cierre:** la sesión termina con `exit` (o Ctrl+D), al cerrar su ventana en la app o al cerrar su ventana en el PC. No hay caducidad por inactividad.
- **Sin sesiones activas, terminal vacía con aviso** («Toca para abrir una terminal en tu PC»): la sesión se crea al primer toque o tecla, con shell real desde ese momento.
- **Varias pestañas** (hasta seis), como las de un navegador: cada una es una terminal independiente con su propia sesión; cerrar una pestaña cierra su terminal en el PC. Al volver a la app se recuperan todas las que sigan abiertas.
- **Requisitos en el PC:** `tmux` 3.2 o posterior y, solo para la ventana, una terminal gráfica. Sin `tmux` no hay terminal y la app avisa.
- La app muestra la terminal con **xterm.dart** (secuencias ANSI, color de 24 bits), con barra de teclas especiales (Ctrl, Alt, Tab, Esc, flechas) y redimensionado dinámico. Usa la fuente monoespaciada del sistema Android, no una Nerd Font (ver `../ui/xterm-dart.md`).
- **Shells:** el agente lanza `$SHELL` de forma genérica; probado con Bash, Zsh y Fish en el PC (23/12/2026). **La shell probada en el móvil es Zsh.**
- No se guarda ni se registra lo que se teclea.
- Detalle en [`../terminal/`](../terminal/README.md).

### Módulo B — Monitorización del sistema
- Uso de CPU, temperatura de CPU, RAM y discos, leídos con **psutil** (`/proc` y `/sys/class/hwmon`).
- Gráficas en vivo en la app, actualizadas cada segundo sobre los últimos 60 s, con selector de partición (por defecto, la del sistema).
- Ampliación opcional: CPU por núcleo, swap, carga del sistema y tiempo encendido (psutil ya los da, pero ni el endpoint ni la pantalla los muestran hoy).

### Módulo C — Energía y sesión
**Fuera del proyecto desde el 27/11/2026** (motivos: `07` §3.10; como idea: `06`). Solo queda un aviso al crear o ejecutar una acción rápida que apague o reinicie el PC (Módulo E).

### Módulo D — Gestión de procesos
- Sección propia de la app, «Procesos», en el menú lateral.
- Lista de todos los procesos del PC con lo que consumen (CPU y memoria), ordenados por nombre, con una barra de búsqueda para encontrarlos por nombre o PID. Se actualiza con la misma frecuencia que las métricas (cada segundo).
- Acciones sobre un proceso, ambas con confirmación: **finalizarlo** en dos pasos (primero SIGTERM, cierre ordenado; si sigue vivo tras unos segundos, SIGKILL, cierre forzado) y **congelarlo** (pausarlo), con opción de reanudarlo después.
- El agente se ejecuta sin privilegios: ve todos los procesos, pero **solo puede finalizar o congelar los del propio usuario**. La app lo indica claramente.

### Módulo E — Acciones rápidas (CRUD)
Comandos guardados, organizados en grupos, que se ejecutan con un toque desde el móvil. Por ejemplo:
- grupo "Proyecto" → acción "Actualizar repo" (`cd ~/proyecto && git pull`);
- grupo "Mantenimiento" → acción "Copia de seguridad" (`~/scripts/backup.sh`).

En la app se llaman **macros** y aparecen como una **cuadrícula de botones** en la pantalla de inicio; los grupos son **carpetas** que se abren con un toque.

**Funciones:**
- **CRUD completo de grupos y de acciones:** crear, consultar, editar y borrar.
- **Ejecutar una acción es abrir una terminal con su comando** (Módulo A), sin un motor de ejecución aparte: el comando sigue en el PC aunque la app se cierre o pierda la red. Usa la shell y la configuración del usuario.
  - Si termina bien enseguida, la app se queda en Inicio y enseña lo que ha escrito.
  - Si tarda, abre su terminal, donde se ve en directo y se puede escribir o cortar con Ctrl+C. Se cierra sola al acabar y la app enseña su salida.
  - Si falla, la terminal se queda abierta para leer el error.
- **Historial de ejecuciones:** comando, inicio, fin, estado (en curso, correcta, error, cancelada o interrumpida), código de salida y los últimos 2000 caracteres de la salida. De una acción o de todas, con borrado individual o completo.
- **Organización por arrastre** en la cuadrícula:
  - mantener pulsado un botón lo levanta y permite **reordenarlo**;
  - soltarlo sobre otro botón **crea una carpeta** con los dos;
  - soltarlo sobre una carpeta lo **añade** a ella;
  - arrastrarlo a la papelera lo **elimina**;
  - mantenerlo pulsado sin moverlo abre su edición.
- **Orden persistente:** se guarda en el agente, así que es el mismo desde cualquier sesión.

**Reglas de negocio y validaciones** (en la app, para respuesta inmediata, y en el agente, para la seguridad real):
- nombre obligatorio, de 1 a 50 caracteres y único dentro de su grupo, sin distinguir mayúsculas;
- comando obligatorio, de hasta 4000 caracteres;
- al borrar un grupo con acciones, el usuario elige entre dejarlas sueltas o borrarlas;
- al borrar una acción se borra su historial;
- una carpeta solo contiene acciones (no hay carpetas dentro de carpetas);
- la cuadrícula admite como máximo 40 elementos de primer nivel (carpetas y acciones sin carpeta).

**Aviso de apagado:** si el comando parece apagar o reiniciar el PC (`shutdown`, `poweroff`, `reboot`, `halt`, `init 0` o `init 6`), la app avisa al escribirlo y pide siempre confirmación, porque no podrá volver a encenderlo. No detecta lo que haga un script.

**Seguridad:** una acción ejecuta comandos con los permisos del usuario, igual que la terminal. No amplía lo que puede hacer quien ya tiene acceso a la app.

**Pantallas de la app:** Inicio (cuadrícula), carpeta, edición de carpeta, creación de acción, ficha de la acción (editar, historial y eliminar), historial y detalle de una ejecución. Detalle en [`../ui/interfaz-app.md`](../ui/interfaz-app.md) §3; el funcionamiento por dentro, en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md).

### Módulo F — Espacio compartido
- Un **espacio común entre el móvil y el PC** donde dejar **notas de texto y enlaces**, accesible desde los dos lados, para pasar información de uno a otro. Ejemplos: guardar un enlace en el móvil para abrirlo luego en el PC, o dejar desde el PC un texto o un comando para consultarlo fuera de casa.
- **CRUD completo desde la app:** crear, editar, borrar y buscar notas.
- **Tipo deducido por el agente:** el usuario solo pega o escribe el contenido. Al guardar, el agente marca la nota como `enlace` si incluye alguna dirección web (`http://`, `https://` o `www.`) en cualquier parte del texto, y como `texto` en caso contrario. La app usa la misma regla solo para mostrar los enlaces como pulsables.
- **Pantalla:** lista de tarjetas con texto seleccionable y enlaces que se abren al pulsarlos, botones de copiar y editar, y un formulario de un único campo.
- **En el PC:** desde la TUI (`sysmote`), en una ventana con su propia tecla para añadir y ver notas. Editar, borrar y buscar se hace desde la app.
- **Compartir desde otras apps:** Sysmote aparece en el menú «Compartir» de Android para textos y enlaces. Abre una nota nueva con el texto, que se guarda solo al pulsar «Guardar».
- La app pide las notas al agente al abrir la pantalla del espacio compartido y al deslizar hacia abajo para recargar; no hace falta actualización al momento, porque es una app pensada para usarla lejos del PC.
- **Longitud máxima:** 10 000 caracteres por nota.
- Las imágenes quedan fuera del alcance (ver `06`).
- El explorador y la transferencia de archivos no forman parte del alcance por ahora: son una fase provisional (`04`, fase 9; detalle en `06` §2).

Rutas de la API: ver «API REST (resumen)» al final de esta sección.

### Módulo G — Notificaciones y reglas de alerta
- **Avisos manuales:** el comando `sysmote notify "mensaje"` envía una notificación al móvil desde cualquier script o programa. Ejemplos:
  - `make && sysmote notify "Compilación terminada"`;
  - un *hook* de Claude Code al terminar de trabajar.
- **Avisos de acciones rápidas:** opción global «Notificar al terminar» de Ajustes; la app la envía al ejecutar cada acción.
- **Reglas de alerta (CRUD completo desde la app):** métrica (CPU, RAM, temperatura, disco), operador, umbral, duración sostenida, tiempo mínimo entre avisos y activa/inactiva. Ejemplo: "CPU > 90 % durante 2 minutos".
- **Historial de notificaciones** con búsqueda, filtros, marcar como leída y borrar.
- En el móvil, un **servicio en primer plano** mantiene la conexión abierta y muestra los avisos como notificaciones de Android. No se usa Firebase ni ningún servidor externo.
- **Requisitos de Android:**
  - desde Android 13 la app debe pedir el permiso `POST_NOTIFICATIONS` en tiempo de ejecución; sin él, los avisos no se muestran;
  - tipo del servicio en primer plano: `connectedDevice` (justificación en `02-necesidades-tecnologicas.md` §4.1);
  - algunos fabricantes, como Xiaomi, cierran las apps en segundo plano por su cuenta: `doc/ui/segundo-plano.md`.

Rutas de la API: ver «API REST (resumen)» al final de esta sección.

### Módulo H — Conectividad
- **En red local:** conexión directa, con autodescubrimiento del PC por **mDNS**. El agente anuncia solo su IP, su puerto y la versión de la API, con un nombre genérico; se puede desactivar (6.3). La app lo busca en la conexión manual y, si el PC emparejado deja de responder en modo local, por si ha cambiado de IP.
- **Emparejamiento por QR:** la app escanea con la cámara el código que muestra la TUI del agente (ver 5.1).
- **Desde fuera de casa:** túnel P2P cifrado con **iroh** (ver 4.4).
- El resto de la app no distingue entre ambos modos: usa exactamente el mismo código de comunicación.

### Navegación y pantallas de la app
La app se organiza con un **menú lateral (drawer)** con seis secciones, contando Procesos, que llega en la fase 8: **Inicio** (cuadrícula de acciones rápidas, Módulo E), **Métricas** (Módulo B), **Procesos** (Módulo D), **Terminal** (Módulo A), **Notas** (espacio compartido, Módulo F) y **Avisos** (historial de notificaciones, con las reglas de alerta en el icono de arriba a la derecha, Módulo G). En el pie del menú están el botón de **Ajustes** (engranaje) y el estado de conexión ("Conectado" / "Desconectado").

- **Ajustes:** unidades de temperatura (°C / °F) y de almacenamiento (GB / GiB), tamaño de fuente de la terminal, tema claro u oscuro, color de acento (uno de seis), modo de conexión **Local / iroh** con la dirección del agente (`host:puerto` en Local, identificador a mano en iroh) y emparejar o desemparejar el móvil. Se guardan en el propio móvil. También permite cerrar la sesión.
- **Pantallas secundarias de Inicio:** carpeta, edición de carpeta, creación rápida, ficha de la acción e historial de ejecuciones (ver Módulo E). A la ficha se llega manteniendo pulsada la acción, y al historial, desde el icono de Inicio o desde la ficha.
- **Escáner de QR:** se abre con «Escanear QR», en la bienvenida y en Ajustes (ver 5.1).

### API REST (resumen)
Rutas de los módulos con CRUD completo, todas implementadas. Las de grupos, acciones y ejecuciones se detallan en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md); las de reglas, el historial de notificaciones y `/ws/events`, en [`../agente/notificaciones.md`](../agente/notificaciones.md); las de notas, en [`../agente/notas.md`](../agente/notas.md).

Fuera de este resumen están las de seguridad y métricas ([contrato](../agente/contrato-api-fase3.md) §2) y las de la terminal ([`../terminal/02-implementacion.md`](../terminal/02-implementacion.md) §2). Las de procesos se definen en la fase 8.

```
GET    /grupos                         POST   /grupos
PUT    /grupos/{id}                    DELETE /grupos/{id}?modo=mover|borrar

GET    /acciones                       POST   /acciones
PUT    /orden                          (guarda el orden de la cuadrícula y de cada carpeta)
PUT    /acciones/{id}                  DELETE /acciones/{id}
POST   /acciones/{id}/ejecutar

GET    /ejecuciones?accion=
GET    /ejecuciones/{id}               DELETE /ejecuciones/{id}
DELETE /ejecuciones?accion=            (limpiar historial)

GET    /notas?q=                       POST   /notas
PUT    /notas/{id}                     DELETE /notas/{id}

GET    /reglas                         POST   /reglas
PUT    /reglas/{id}                    DELETE /reglas/{id}
GET    /notificaciones?origen=&leida=&q=&desde=&hasta=
PATCH  /notificaciones/{id}            (marcar como leída o sin leer)
DELETE /notificaciones/{id}            DELETE /notificaciones   (limpiar historial)
WS     /ws/events?desde=               (avisos pendientes y en tiempo real)
```

---

## 4. Arquitectura

### 4.1 Vista general

```
App Android (Flutter): Vistas → ViewModels (provider) → Repositorios → Servicios de red
  xterm.dart · HTTP/REST · WebSocket · notificaciones locales
  iroh_flutter (Dart): conexión iroh · Kotlin (platform channel): servicio en 1er plano (*)
        │
  LAN: conexión directa TLS, descubrimiento mDNS  │  WAN: túnel iroh (QUIC cifrado; relé → directa si el NAT lo permite)
        └──────────────────────────┬──────────────────────────┘
Agente PC (Python): Rutas API (FastAPI) → Servicios → Repositorios → SQLite
  tmux · psutil · iroh · TUI "sysmote" · socket Unix para "sysmote notify"
        │
GNU/Linux: /proc y /sys · systemd (usuario)
```

*(\*) Servicio propio en Kotlin (`02` §4.1).*

### 4.2 Arquitectura en capas

**App (patrón MVVM):**
- **Vistas:** pantallas y *widgets*; solo muestran datos y recogen acciones del usuario.
- **ViewModels:** estado de cada pantalla y lógica de presentación (gestionados con `provider`).
- **Repositorios:** punto único de acceso a los datos. Cada repositorio tiene una versión real (llama al agente) y una **versión simulada** en memoria, que hoy solo usan los tests.
- **Servicios de red:** cliente HTTP/WebSocket, gestión del token y del certificado fijado.

**Agente:**
- **Rutas de la API:** reciben peticiones, validan datos de entrada (Pydantic) y devuelven respuestas.
- **Servicios:** lógica de negocio (ejecución de acciones, evaluación de reglas de alerta, gestión de sesiones…).
- **Repositorios:** único punto de acceso a los datos: SQLite, las métricas (`psutil`) y las sesiones de tmux (para SQLite, un módulo por tabla: `usuario_repository.py`, `grupo_repository.py`, `accion_repository.py`, `nota_repository.py`…).
- **Modelos:** clases de datos que representan cada entidad.

### 4.3 Comunicación
- **REST (HTTP/JSON):** peticiones puntuales, como el login y el CRUD de grupos, acciones, notas, reglas y notificaciones.
- **WebSocket:** canales continuos para la terminal y los avisos.
- **Métricas:** por consulta periódica REST (cada 1 s), por simplicidad.

### 4.4 Diseño del acceso remoto: túnel local
Para no duplicar código entre LAN y WAN, el acceso remoto funciona como un **túnel transparente**, siguiendo el patrón de la herramienta *dumbpipe* del proyecto iroh:

1. **En el PC,** el agente crea un punto de conexión iroh que reenvía todo lo que recibe a su propio servidor FastAPI local.
2. **En el móvil,** la app usa el plugin `iroh_flutter` desde Dart, sin puente en Kotlin: `IrohMetricsRepository` abre una conexión iroh con el identificador del PC y, por cada petición, un *stream* en el que escribe la petición HTTP y lee la respuesta. Detalle en `doc/iroh/02-implementacion.md` y `02` §4.2.
3. **El resto de la app** no cambia: `ConnectionModeMetricsRepository` elige entre el repositorio HTTP (LAN) y el de iroh según el modo de Ajustes, y los ViewModels y vistas usan la misma interfaz. El login, la terminal y las acciones rápidas eligen el transporte del mismo modo. El TLS propio solo se aplica en red local (§5.1).

iroh identifica a cada equipo por su clave pública. La conexión empieza a través de un relé cifrado y después intenta pasar a directa atravesando el NAT; si no lo consigue, sigue por el relé. Se usan los relés públicos del proyecto (límites en §10). Cada arranque genera una identidad nueva por defecto, así que el agente guarda su clave secreta (`SecretKey`) y la carga al arrancar para conservar el mismo identificador.

**Plan B:** si el acceso remoto no pudiera completarse, el sistema es plenamente funcional en red local. Las notificaciones tampoco dependen de iroh.

---

## 5. Seguridad

### 5.1 Configuración inicial, registro y emparejamiento
El usuario escribe `sysmote` en el PC y se abre la **TUI** (interfaz de texto, ver 8.1). Si no hay ningún móvil con sesión, se abre sola la ventana de emparejamiento. El agente crea la primera vez que arranca un certificado TLS autofirmado propio del equipo. Cuando aún no hay cuenta, la ventana además:
- abre el **modo registro** y muestra en la terminal un **código QR** con la dirección, la huella del certificado, el identificador iroh y un **código de registro de un solo uso** con caducidad corta.

La app escanea el QR con la cámara (`flutter_zxing`), comprueba su formato, guarda la huella del certificado (**certificate pinning**) y busca el PC en la red local y, si no responde, por iroh. Después abre el formulario para crear el usuario y la contraseña, sin pedir el código. El código no se guarda en el móvil. Si el móvil ya estaba emparejado, pide confirmación antes de cambiar nada. El agente comprueba el código de registro, guarda la contraseña con hash **Argon2** y **cierra el modo registro** en cuanto se crea la primera cuenta. Un código caducado o ya usado no sirve.

A partir de entonces la app solo confía en ese certificado. Esto vale para la conexión por red local. **Por iroh no se añade un TLS propio:** la conexión de iroh ya va cifrada de extremo a extremo (QUIC con TLS 1.3) y autentica al agente por su clave pública, el identificador iroh, que viaja en el QR. El identificador cumple así el papel de la huella, y el login sigue siendo obligatorio. El túnel reenvía a un puerto HTTP interno que solo escucha en `127.0.0.1`. Para volver a emparejar la app (por ejemplo, reinstalada), la tecla `e` de la TUI muestra el QR de emparejamiento (sin código de registro); tras escanearlo, la app pide el login.

La TUI no crea la cuenta: solo abre el modo registro. La cuenta la crea la app con `POST /registro` y el código de registro (16 caracteres en base32, un solo uso, 10 minutos; se acepta sin guiones y en minúsculas). La contraseña debe tener como mínimo 5 caracteres, un número y una mayúscula. Sin cámara, la dirección, la huella y el código se escriben a mano y la huella se compara a ojo con la de la TUI.

### 5.2 Autenticación
- Login con usuario y contraseña; el agente devuelve un **token de sesión** aleatorio que se guarda con hash en SQLite.
- El token se guarda en el móvil en almacenamiento cifrado (Android Keystore) y en memoria para las peticiones. Sin sesión, la app solo muestra el login. Si el agente no responde, un token guardado no se borra (puede ser solo un fallo de red); sí se borra con un `401`.
- **Una sola sesión activa:** si ya hay una, un nuevo login no la sobrescribe hasta que el usuario lo confirme en la TUI del PC (diálogo «… quiere entrar. ¿Cerrar la sesión de … y dejarlo pasar?»). La anterior se cierra cuando la nueva entra: si se cancela en el móvil, se mantiene.
- **Revocación:** «Cerrar sesión» en la TUI (tecla `x`) invalida la sesión y cierra las terminales; cambiar la contraseña desde la TUI también.
- **Límite de intentos:** se permiten 5 intentos fallidos seguidos y el 6.º queda bloqueado (`429`) durante 10 minutos por defecto, configurable (`doc/agente/contrato-api-fase3.md` §5).
- **Mínimo privilegio:** el agente se ejecuta como servicio de usuario, nunca como root ni con `sudo`.

### 5.3 Modelo de amenazas

| Amenaza | Riesgo | Mitigación |
|---|---|---|
| Alguien en la misma Wi-Fi intercepta el tráfico o suplanta al PC | Robo de credenciales, acceso a la shell | TLS con certificado fijado en la primera conexión |
| Ataque de fuerza bruta a la contraseña | Acceso completo como el usuario | Contraseña robusta obligatoria, Argon2, límite de intentos: 5 fallos seguidos bloquean el login 10 minutos |
| Robo o pérdida del móvil | Acceso con la sesión guardada | Token en almacenamiento cifrado; revocación desde la TUI («Cerrar sesión»). Riesgo residual aceptado: si el móvil está desbloqueado, la app es accesible (mitigación futura: desbloqueo biométrico) |
| Alguien usa el QR de registro antes que el usuario | Crear la cuenta en su lugar | Código de un solo uso con caducidad corta; el QR solo se muestra en la pantalla del PC; el modo registro se cierra tras la primera cuenta |
| Un equipo de la red se anuncia por mDNS como si fuera el PC | Que el móvil se conecte a él y le envíe la contraseña o el token | El anuncio solo aporta la dirección: la huella sale del QR o se escribe a mano. Una dirección nueva se guarda solo si allí responde el certificado de esa huella, comprobado sin enviar ningún dato |
| Acceso desde Internet a través de iroh | Conexiones no autorizadas | El túnel solo da acceso al servidor de la aplicación, que exige login (desde la fase 3). La conexión va cifrada de extremo a extremo y autenticada con la clave pública del agente, así que nadie puede hacerse pasar por él sin su clave secreta |
| Acceso al agente durante la beta (hasta la fase 3, sin TLS de aplicación ni login) | Cualquiera que conozca el identificador iroh llega al agente | El agente solo expone métricas de solo lectura, el identificador no se comparte y el agente se arranca a mano solo para probar |
| Acciones rápidas con comandos maliciosos | Ejecución de comandos arbitrarios | Solo las crea y ejecuta un usuario autenticado, con sus propios permisos; no amplía lo que ya permite la terminal |
| Otro usuario local del PC | Uso del agente ajeno, lectura de la base de datos o de las claves | El agente crea `~/.config/sysmote` y `~/.local/share/sysmote` con permisos `0700`, y la base de datos, la clave privada TLS y la clave secreta de iroh con `0600` (la especificación XDG no garantiza por sí misma que esas carpetas sean privadas); socket Unix de `sysmote notify`, `0600` |
| Escalada de privilegios mediante la app | Control de root | El agente no tiene más permisos que el usuario; nunca eleva privilegios |

Sin 2FA, a propósito (motivo en `02` §5.2).

---

## 6. Diseño de la base de datos

Base de datos **SQLite** en el agente (`~/.local/share/sysmote/sysmote.db`), creada con `agent/sysmote/schema.sql` y accesible solo a través de la capa de repositorios. El esquema tiene versión (`PRAGMA user_version`): cuando una actualización del agente cambia una tabla, las bases de datos que ya tienen los usuarios se migran al abrirse con los cambios de `agent/sysmote/migraciones.py`, y una base de una versión más nueva que el agente se rechaza con un error claro (detalles de SQLite, como `PRAGMA foreign_keys`, en `02` §6.1).

Los comandos escritos en la terminal remota no se guardan, ni en esta base de datos ni en ningún archivo (`07` §3.3).

### 6.1 Diagrama entidad-relación (simplificado)

```
                    ┌──────────────┐
                    │   usuario    │
                    └──────┬───────┘
      ┌───────────┬────────┼─────────────┬────────────────┐
      │1:N        │1:N     │1:N          │1:N             │1:N
┌─────▼─────┐┌────▼─────┐┌─▼──────┐┌─────▼───────┐┌───────▼──────┐
│  sesion   ││ intento_ ││ grupo  ││regla_alerta ││ notificacion │
│           ││  login   │└─┬──────┘└─────┬───────┘└──▲────────▲──┘
└───────────┘└──────────┘  │1:N          │1:N (0..1)  │        │
                         ┌─▼────────────┐└────────────┘        │
                         │accion_rapida │                      │
                         └─┬────────────┘                      │
                           │1:N                     1:N (0..1) │
                         ┌─▼────────────┐                      │
                         │  ejecucion   ├──────────────────────┘
                         └──────────────┘
```

*(`accion_rapida` también referencia a `usuario` para las acciones "Sin grupo". Para no complicar el diagrama no se dibujan `nota` y `solicitud_login`, que cuelgan de `usuario` con relación 1:N, ni `codigo_registro`, que no tiene relaciones.)*

### 6.2 Tablas

| Tabla | Campos principales | Relaciones |
|---|---|---|
| **usuario** | id, nombre_usuario (único), hash_contrasena, creado_en | — |
| **sesion** | id, usuario_id, hash_token (el token en claro no se guarda), dispositivo, creado_en, caduca_en (7 días después de creado_en), ultimo_acceso, revocada, motivo_revocacion (distingue el `401 desemparejado` del `401 no_autenticado`). No se borran filas: es también el historial de inicios de sesión | N:1 usuario |
| **solicitud_login** (efímera) | id (32 bytes aleatorios en base64url), usuario_id, dispositivo, creada, estado (pendiente / aprobada / rechazada / caducada), caduca_en. Es el canal entre la TUI y el agente: ambos la leen y la escriben | N:1 usuario |
| **codigo_registro** (efímera) | id, hash_codigo (SHA-256), creado, caduca_en, usado. Código de 16 caracteres en base32, un solo uso, 10 minutos | — |
| **intento_login** | id, usuario_id (nulo si el usuario no existe), nombre_usuario, origen, fecha, exito | N:1 usuario |
| **grupo** | id, usuario_id, nombre, color, orden, creado_en · único (usuario_id, nombre) | N:1 usuario · 1:N accion_rapida |
| **accion_rapida** | id, usuario_id, grupo_id (nulo = "Sin grupo"), nombre, comando, icono, confirmar, orden, creado_en, actualizado_en · nombre único en su grupo | N:1 usuario · N:1 grupo · 1:N ejecucion |
| **ejecucion** | id, accion_id, terminal_id (único), comando (el que se ejecutó, aunque la acción se edite después), inicio, fin, estado, codigo_salida, salida (los últimos 2000 caracteres), notificar | N:1 accion_rapida (borrado en cascada) |
| **regla_alerta** | id, usuario_id, nombre, metrica, particion (nulo; solo en las de disco), operador, umbral, duracion_seg, cooldown_seg, activa, creado_en | N:1 usuario · 1:N notificacion |
| **notificacion** | id, usuario_id, origen (manual / regla / acción), regla_id (nulo), ejecucion_id (nulo), titulo, mensaje, fecha, leida | N:1 usuario · N:1 regla_alerta · N:1 ejecucion |
| **nota** | id, usuario_id, tipo (texto / enlace), contenido, origen (móvil / PC; no cambia al editarla), creado_en, actualizado_en | N:1 usuario |

**Entidades con CRUD completo desde la app:** grupo, accion_rapida, regla_alerta y nota.

**Campos que sostienen la cuadrícula de inicio:**
- `grupo.color`: color de la carpeta, como posición (0 a 5) en la paleta de la app;
- `accion_rapida.icono`: icono del botón (`volume`, `lock`, `moon` o `bolt`, por defecto `bolt`);
- `orden`: posición. En `grupo` y en las `accion_rapida` sin grupo comparten una misma secuencia (el primer nivel de la cuadrícula); en las acciones con grupo es la posición dentro de la carpeta.

**Entidades de historial:** ejecucion (creación automática, consulta y borrado) y notificacion (además, filtrado y marcado).

La configuración editable a mano se guarda aparte en `~/.config/sysmote/config.toml`: la duración del bloqueo por intentos (`[seguridad] bloqueo_minutos`) y si el agente se anuncia en la red local (`[red] anuncio`, activado por defecto).

### 6.3 Exportación desde la TUI
La ventana Base de datos de la TUI tiene dos teclas de exportación, `d` y `e` (fase 5). Los archivos se guardan en el escritorio del usuario (`XDG_DESKTOP_DIR`, normalmente `~/Escritorio`) o, si no está definido, en la carpeta personal, con la fecha y la hora en el nombre. Si ya hay una exportación del mismo minuto, no se sobrescribe: la TUI avisa. Solo puede leerlos el usuario, porque los datos incluyen los comandos guardados y su salida.
- **Exportar datos:** un único archivo JSON, `sysmote-datos-AAAAMMDD-HHMM.json`, con una sección por tabla. Se excluyen las tablas `sesion`, `intento_login`, `solicitud_login` y `codigo_registro` (datos de seguridad sin utilidad fuera del agente) y el hash de la contraseña. Alternativas descartadas: CSV (un archivo por tabla y se pierden los tipos) y SQL con `INSERT` (mezcla datos y estructura).
- **Exportar estructura:** una carpeta `sysmote-estructura-AAAAMMDD-HHMM/` con `tablas.sql`, `indices.sql`, `vistas.sql` y `triggers.sql`, generados a partir de la tabla `sqlite_schema` de SQLite, que guarda la sentencia de creación de cada tabla, índice, vista y trigger. Los índices que SQLite crea automáticamente no tienen sentencia y no aparecen. Los *joins* no se guardan en la base de datos, porque forman parte de las consultas; las relaciones están como claves foráneas dentro de `tablas.sql`. Si un archivo no tiene contenido (el diseño actual no tiene vistas ni triggers), lleva un comentario que lo explica.

---

## 7. Casos de uso

**Actores:**
- **Usuario:** la persona propietaria del PC, que usa la app.
- **Programa del PC:** un script o herramienta que llama a `sysmote notify`.
- **Sistema:** el agente, cuando evalúa las reglas de alerta.

| Caso de uso | Actor | Módulo |
|---|---|---|
| Configurar el agente desde la TUI | Usuario (en el PC) | Seguridad |
| Escanear el QR de registro y crear la cuenta en la app | Usuario | Seguridad |
| Emparejar el móvil (QR) | Usuario | Conectividad |
| Iniciar y cerrar sesión | Usuario | Seguridad |
| Consultar métricas del sistema | Usuario | B |
| Buscar, congelar y finalizar procesos | Usuario | D |
| Gestionar grupos (crear, editar, borrar) | Usuario | E |
| Gestionar acciones rápidas (crear, editar, borrar) | Usuario | E |
| Ejecutar una acción rápida y ver su salida | Usuario | E |
| Consultar y borrar el historial de ejecuciones | Usuario | E |
| Usar la terminal remota | Usuario | A |
| Gestionar notas del espacio compartido (crear, editar, borrar, buscar) | Usuario (en el móvil) | F |
| Ver y añadir notas del espacio compartido | Usuario (en el PC) | F |
| Gestionar reglas de alerta | Usuario | G |
| Consultar y gestionar notificaciones | Usuario | G |
| Enviar una notificación (`sysmote notify`) | Programa del PC | G |
| Generar una alerta por umbral | Sistema | G |
| Exportar los datos o la estructura de la base de datos | Usuario (en el PC) | Base de datos |
| Recibir una notificación en el móvil | Usuario | G |

El diagrama de casos de uso y la descripción detallada de los principales se incluyen en la memoria final.

---

## 8. Despliegue e instalación

### 8.1 Agente en el PC
```bash
pipx install ./Alex-TFG-DAM/agent   # desde el repositorio clonado; instala el agente en un entorno aislado
sysmote                             # abre la TUI: estado del agente, QR de registro, servicio…
```
Escribir `sysmote` abre una **TUI** hecha con **Textual**, con todo el estado del agente en una sola vista y una tecla para cada acción. Especificación completa: `doc/agente/tui.md`.

Solo quedan como comandos de terminal (con **Typer**) `sysmote serve`, que es lo que arranca systemd, y `sysmote notify "mensaje"`, pensado para scripts y *hooks* (detalle en [`../agente/notificaciones.md`](../agente/notificaciones.md)).

**Dependencias del sistema** (las instala el gestor de paquetes de la distribución, no `pipx`): `tmux` para la terminal remota y, solo para su ventana en el PC, una terminal gráfica (kitty, Konsole…). La ventana Servicio de la TUI avisa si faltan.

Elección de **pipx** y límites de compatibilidad del binding de iroh (glibc, arquitecturas): ver `02` §7.2.

### 8.2 Servicio systemd
El botón «Instalar servicio» de la TUI crea `~/.config/systemd/user/sysmote.service`:

```ini
[Unit]
Description=Agente de Sysmote

[Service]
ExecStart="/home/<usuario>/.local/bin/sysmote" serve
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
```

El agente arranca con el gestor de usuario de systemd y se reinicia automáticamente, a los 5 segundos, si falla. `ExecStart` lleva la ruta del comando con el que se abrió la TUI. Como casi todas las funciones no dependen del escritorio gráfico, no necesita esperar a la sesión gráfica.

### 8.3 Reinicio remoto (nota para el README)
Por defecto, el gestor de usuario de systemd solo se ejecuta mientras el usuario tiene una sesión abierta. **Tras un reinicio remoto, el agente no volvería hasta que alguien iniciara sesión en el PC.** Para mantener el acceso después de reiniciar se activa el interruptor «Arrancar sin iniciar sesión» de la TUI, que equivale a:

```bash
loginctl enable-linger $USER
```

Con *linger* activado, el agente arranca al encender el PC aunque nadie inicie sesión. Limitaciones en ese estado y posible solución: ver §10.

### 8.4 App móvil
- Distribución como **APK** en las *releases* del repositorio. La publicación en tiendas queda como trabajo futuro.
- El usuario solo instala la app, introduce o escanea los datos de conexión e inicia sesión.

---

## 9. Metodología, control de versiones y pruebas

### 9.1 Control de versiones
Un repositorio Git con `App-movil/` (Flutter) y `agent/` (Python). Ramas: `07` §7. Formato de los commits: [`CONTRIBUTING.md`](../../CONTRIBUTING.md).

### 9.2 Entorno de pruebas
Métodos y alternativas descartadas: `02` §8.4. Tabla operativa del entorno de pruebas: `07` §6; matriz de pruebas de iroh: `doc/iroh/04-pruebas.md`.

### 9.3 Pruebas
- **Agente:** pruebas automáticas con **pytest** de la lógica de negocio (repositorios, reglas de negocio de grupos y acciones, evaluación de reglas de alerta, autenticación y límite de intentos).
- **App:** pruebas de *widgets* de los formularios principales (validaciones) con `flutter_test`.
- **Pruebas manuales:** tabla de casos de prueba por fase (entrada, resultado esperado, resultado obtenido, captura).
- **Pruebas de instalación:** instalación desde cero en una máquina limpia o virtual.

---

## 10. Compatibilidad y limitaciones conocidas

- **Distribución:** cualquier distribución con systemd y Python 3.11+. El entorno de pruebas oficial es KDE Plasma 6.
- **Temperaturas:** dependen de los sensores que exponga el kernel en `/sys/class/hwmon`. Las GPU NVIDIA con controlador propietario no aparecen ahí; su soporte (vía `nvidia-smi`) es opcional.
- **Apagado o reinicio con una acción rápida:** el control de energía queda fuera del proyecto (`07` §3.10), pero el usuario puede guardar un comando como `systemctl poweroff`. Con la política por defecto de systemd, polkit lo permite si el usuario tiene una sesión activa, pero pide autorización si no la tiene (por ejemplo, con *linger* y nadie conectado) o si la distribución endurece la política.
- **Batería del móvil:** el servicio en primer plano consume algo de batería y muestra una notificación persistente, que es el comportamiento estándar de Android. Desde Android 14 el usuario puede descartarla, y sin el permiso `POST_NOTIFICATIONS` solo aparece en el gestor de tareas.
- **Desemparejamiento al desinstalar:** desinstalar la app del móvil o el agente del PC **no desempareja automáticamente**. Android no avisa a una app cuando se desinstala, y la app no puede distinguir un agente desinstalado de un PC apagado. El emparejamiento se deshace con «Desemparejar» en la TUI o en la app o por caducidad de la sesión (7 días); quitar el servicio no avisa a la app; la TUI muestra la última conexión del móvil que tiene la sesión (contrato en `doc/agente/contrato-api-fase3.md`).
- **Relés públicos de iroh:** gratuitos pero con límites de tráfico que pueden cambiar y sin garantía de disponibilidad; el propio proyecto iroh los considera aptos solo para desarrollo y uso aficionado (para un producto real recomienda relés gestionados o propios). El agente usa siempre los públicos: un relé propio queda como idea de futuro (`06` §6).
- **Android 17 y red local:** las apps que declaren `targetSdk` 37 o superior deben pedir el permiso `ACCESS_LOCAL_NETWORK` para conectar con equipos de la red local y usar mDNS. Flutter 3.47 declara `targetSdk` 36 y el móvil de pruebas usa Android 15, así que de momento no aplica; al subir a 37 habrá que pedirlo en la pantalla de conexión. *Pendiente de confirmar:* si afecta a iroh cuando la conexión pasa a directa dentro de la red local.

---

## 11. Estado del arte (resumen)

| Herramienta | Uso fuera de casa sin configurar red | Terminal interactiva completa | Monitorización | Procesos | App móvil | Avisos del PC al móvil |
|---|---|---|---|---|---|---|
| KDE Connect | No (requiere VPN) | No | Muy limitada | Parcial | Sí | Sí (notificaciones del escritorio) |
| Clientes SSH (Termius, ConnectBot) | No (requiere IP accesible o VPN) | Sí | No | Solo vía comandos | Sí | No |
| Cockpit | No (requiere exponerlo o VPN) | Sí (web) | Sí | Sí | No (web) | No |
| RustDesk | Sí (servidor de encuentro/relé) | Sí (desde la versión 1.4.1; su función principal es el escritorio remoto) | No | No | Sí | No |
| **Sysmote** | **Sí (iroh)** | **Sí** | **Sí** | Sí (fase 8) | **Sí** | **Sí** |

*Tabla orientativa; revisar cada entrada en la redacción final. Detalle de proyectos y licencias en 05-referencias-y-proyectos.md.*

---

## 12. Elemento diferenciador

El proyecto incluye varias funcionalidades no vistas en clase, entre ellas algunas que la normativa cita expresamente como ejemplo:

- **Uso de la cámara:** registro y emparejamiento escaneando el código QR que muestra la TUI.
- **Servicios en segundo plano y notificaciones:** servicio en primer plano que mantiene la conexión y muestra avisos del PC.
- **Comunicación P2P con travesía de NAT (iroh):** acceso remoto sin configurar el router.
- **Terminal remota con sesiones persistentes (tmux):** la shell real del usuario, que sigue en marcha aunque se cierre la app.
- **Seguridad avanzada:** TLS con *certificate pinning*, hash Argon2 y límite de intentos.
- **Integración con el sistema operativo:** servicio de usuario de systemd, sin root.
- **Flutter** como framework de desarrollo (aceptado por el tutor).

---

## 13. Trabajo futuro
Las funciones descartadas del alcance y las ideas de evolución posterior se recogen en `06`.
