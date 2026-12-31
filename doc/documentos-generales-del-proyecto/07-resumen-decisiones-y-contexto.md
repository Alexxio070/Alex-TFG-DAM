# Resumen de la conversación de diseño: decisiones y contexto

Este documento complementa a los archivos 01–06, 08 y 09. Aquellos describen **qué** es el proyecto; este recoge **por qué** se ha llegado a cada decisión, qué se descartó y con qué motivo, qué queda pendiente y cómo quiere trabajar el autor. Sirve como contexto para cualquier conversación futura sobre el proyecto.

---

## 1. Quién soy y qué es esto

- Estudiante de **DAM (Desarrollo de Aplicaciones Multiplataforma)**. Este es mi proyecto final.
- **No tengo experiencia en desarrollo Android ni en Flutter.** En clase he visto Kotlin a un nivel muy básico que apenas aporta a este proyecto. Voy a aprender sobre la marcha, así que necesito metas pequeñas y asequibles y explicaciones claras.
- Mi entorno personal es **KDE Plasma** sobre Linux.
- El punto de partida fueron tres documentos generados con otra IA (memoria técnica, justificación del stack y un "system context" en inglés). Tenían incoherencias entre sí y errores técnicos, y se rehicieron por completo en los documentos 01–06.

---

## 2. La idea central (lo más importante)

**Sysmote es una app para administrar mi PC Linux desde el móvil cuando NO estoy delante de él**, desde casa o desde cualquier sitio.

**Criterio de alcance:** si una función solo tiene sentido estando delante o cerca del PC, **queda fuera del TFG**. Este criterio decidió qué se mantenía y qué se descartaba.

**Frase para la defensa:** *KDE Connect es una herramienta para cuando estás cerca del PC; Sysmote es para cuando no lo estás.*

**Requisito de experiencia de usuario:**
- En el móvil, **solo descargar la app**; nada de instalar VPNs ni otras apps.
- En el PC se aceptan dependencias.
- **Nunca configurar el router.**
- Flujo deseado: instalar agente → abrir la TUI y hacer la configuración inicial → instalar app → escanear el QR → crear la cuenta → conectar desde cualquier parte. También se pueden escribir los datos a mano. La TUI no crea la cuenta.

**Filosofía de desarrollo:** la primera versión (beta) debe tener **pocas funciones, pero todas funcionando**: una base sólida sobre la que ampliar. La beta es mínima: la interfaz definitiva con *placeholders*, las métricas y la conexión por iroh, sin login.

---

## 3. Registro de decisiones

### 3.1 Tecnología

| Decisión | Elegido | Motivo | Descartado |
|---|---|---|---|
| Framework móvil | **Flutter** (aceptado por el tutor el 26/09/2026) | Se valora usar tecnología no vista en clase; xterm.dart resuelve la terminal (la pieza más difícil); *hot reload* ayuda a aprender | Kotlin + Compose: más fácil para iroh (binding oficial), pero sin emulador de terminal equivalente |
| Agente PC | Python 3.11 + FastAPI | Mejores librerías de sistema; asíncrono | Go, Rust (curva), Flask (síncrono) |
| Acceso remoto | **iroh**, túnel local (patrón dumbpipe), en la fase 2 (adelantado el 02/10/2026 por ser la parte más crítica) | Cero configuración para el usuario, sin servidores propios, y si falla se cae automáticamente a "solo LAN" | Tailscale y WireGuard (VPN del sistema en el móvil: Android permite una sola y exigen app y cuenta, o un extremo alcanzable), relé propio (cifrado propio y servidor que pagar), Cloudflare Tunnel. Razonamiento completo y fuentes: `02` §3.3. WebRTC con STUN/TURN **queda como respaldo** solo si iroh da problemas reales (27/09/2026) |
| Puente Flutter ↔ iroh | Plugin **`iroh_flutter`** (pub.dev) llamado desde Dart, sin puente en Kotlin | La app tiene un `IrohMetricsRepository` con la misma interfaz que el repositorio HTTP; `ConnectionModeMetricsRepository` elige uno u otro según Ajustes, así que ViewModels y vistas no cambian | Platform channel con módulo Kotlin: el binding publicado no incluye Android y habría que compilarlo igualmente |
| Red restrictiva real | Probado en una red restrictiva real, que no era la del centro: iroh conecta y funciona (confirmado por el autor, 12/11/2026) | Confirma que iroh funciona por el relé en una red restrictiva. La red del centro sigue sin probarse (§3.8) | — |
| Tokens | Opacos, con hash en SQLite | Revocables al instante («Cerrar sesión» en la TUI) | JWT (no revocables; innecesarios con un solo dispositivo) |
| BD | SQLite con `sqlite3` + patrón repositorio + `schema.sql` | Sencillo, sin servidor, cumple la normativa. El tutor confirmó que SQLite local es válido (28/09/2026) | SQLAlchemy (excesivo), MySQL, Firebase |
| Instalación del agente | **pipx**, con el agente publicado en PyPI (`sysmote`) | Usa el Python de la distro; evita atar el agente a la glibc con la que se compila, aunque iroh exige glibc ≥ 2.28 | PyInstaller (atado a la glibc de compilación), pip directo (bloqueado en distros modernas), Flatpak (su aislamiento impide PTY y D-Bus) |
| Servicio | systemd de usuario con `default.target` + linger opcional | Al quitar lo gráfico, no hace falta la sesión gráfica | `graphical-session.target` |
| Herramienta del PC | **TUI (Textual)** al escribir `sysmote`; **Typer** solo para `sysmote serve` y `sysmote notify`; QR con `qrcode` (ver §3.7) | Todo a la vista en lugar de comandos que recordar; Textual es la opción mejor soportada para paneles y formularios | Solo CLI con Typer, curses y urwid (bajo nivel), prompt_toolkit (pensado para REPL), py_cui (abandonado) |
| Arquitectura app | MVVM con provider + repositorios simulados | Capas claras (requisito); permite trabajar sin el agente | BLoC (demasiado para quien empieza) |

### 3.2 Seguridad
- **Registro por QR (12/10/2026):** la TUI muestra un QR con un código de registro de un solo uso (desde la fase 3); la app lo escanea y crea la cuenta. La TUI no crea la cuenta. Detalle en `01-memoria-tecnica.md` §5.1.
- **Tras escanear (30/12/2026):** se prueba la red local y, si no responde, iroh; solo en ese momento. El cambio automático entre redes es de la fase 10. Lector: `flutter_zxing`, sin ML Kit.
- **mDNS (30/12/2026):** el agente se anuncia por defecto, sin datos que identifiquen al PC. mDNS no autentica, así que solo aporta la dirección. Si el PC emparejado cambia de IP, la app guarda la nueva solo si coincide la huella, y solo en modo local.
- **TLS autofirmado con certificate pinning.** La huella llega en el QR o se escribe a mano comparándola con la que muestra la TUI. Solo en red local (USB/LAN): por iroh no hay TLS propio, porque iroh ya cifra y autentica al agente con su identificador (decisión del 17/11/2026, ver `08`).
- **2FA descartado** porque choca con la configuración mínima. Se compensa con contraseña robusta, límite de intentos y revocación.
- **Un solo dispositivo.**
- **Caducidad de la sesión (19/11/2026):** 7 días desde el inicio de sesión, sin renovarse con el uso (antes, 30 días sin uso). Se prefiere la caducidad absoluta porque limita lo que dura un token robado y obliga a una confirmación periódica de la contraseña; el coste, un login semanal, se asume con una sola persona usuaria.
- **Historial de sesiones (19/11/2026):** la tabla `sesion` conserva todas las sesiones, con su fecha de creación y de caducidad, y guarda el hash del token, no el token. Guardar el token en claro dejaría iniciar sesión a quien leyera la base de datos, y eso contradice el diseño de tokens opacos.
- **El agente nunca usa root ni sudo.** Para operaciones de root, la app avisa de que hay que usar la terminal.

### 3.3 Terminal
- Se lanza `$SHELL -l` de forma genérica. **No hay que programar soporte por shell**: el agente no distingue entre Bash, Zsh y Fish. **Shell probada en el móvil: Zsh**; Bash y Fish, solo en el PC (23/12/2026).
- La paleta y la fuente las pone el móvil, no la shell. **Decisión del 15/10/2026:** se descarta la Nerd Font; la app usa la fuente monoespaciada del sistema Android.
- Temas de terminal: "si da tiempo".
- **Sesiones persistentes con tmux (14/10/2026):** la sesión es del agente y no de la conexión, así que un comando sigue en el PC aunque se cierre la app o se pierda la red. Detalle en `01` §3 (Módulo A) y [`../terminal/`](../terminal/README.md).
- **tmux como dependencia del PC (14/10/2026):** se acepta (en el PC se aceptan dependencias). **Sin tmux no hay terminal (23/12/2026)**, solo un aviso: mantener aparte una terminal ligada a la conexión sería implementar lo mismo dos veces.
- **Ventana en el PC, desactivada por defecto (23/12/2026):** un interruptor en Ajustes. Cerrar esa ventana cierra la terminal; que se caiga el escritorio, no.
- **Manda el tamaño del móvil (23/12/2026):** si mandara el del PC, el móvil recibiría líneas más anchas que su pantalla. En la ventana del PC, lo que sobra queda vacío.
- **Se recuperan todas las terminales abiertas (23/12/2026)**, sin elegir de una lista. Cerrar la sesión de usuario en la app no las cierra.
- **Lo tecleado sin conexión se descarta (23/12/2026)**, para que no se ejecute más tarde a ciegas.
- **No se registra lo que se teclea (23/12/2026):** ahí se escriben también contraseñas. Descarta el historial de comandos previsto el 15/10/2026.

### 3.4 Notificaciones (dentro del TFG)
- Quiero recibir en el móvil avisos del PC, por ejemplo cuando **Claude Code termine de trabajar**, cuando un proceso de terminal termine o arranque bien, o si hay **CPU o RAM elevadas**.
- Diseño:
  - `sysmote notify "mensaje"` por socket Unix (sirve para scripts y *hooks* de Claude Code);
  - reglas de alerta por umbral;
  - servicio en primer plano en Android, de tipo `connectedDevice` y en Kotlin, que comparte la conexión con la app (`02` §4.1). Se activa con «Recibir avisos», apagado por defecto.
- **Sin Firebase.** Funciona también en LAN, sin iroh.

### 3.5 Espacio compartido (dentro del TFG, decidido el 12/10/2026)
- **Sustituye al explorador y la transferencia de archivos**, que pasan a `06-ideas-de-futuro.md`.
- Notas de texto y enlaces entre el móvil y el PC, en la fase 7, reutilizando el patrón del CRUD de la fase 5. Sin actualización al momento (es una app para usar lejos del PC); si los dos lados editan la misma nota, gana el último cambio. Detalle en `01` §3 (Módulo F).
- **«Compartir con…» (30/12/2026):** entra en la fase 7, solo con texto y enlaces. Nunca guarda sin pulsar «Guardar», y después la app se queda en Notas. Con código nativo en Kotlin, sin un paquete nuevo.
- **Sin imágenes (30/12/2026):** quedan como idea futura (`06`).
- **Máximo de 10 000 caracteres por nota (30/12/2026):** de sobra para un texto o una lista de comandos, y evita guardar archivos enteros.
- **En la TUI, solo ver y añadir (30/12/2026):** es lo que hace falta en el PC; el CRUD completo está en la app.
- **Pantalla de Notas:** lista de tarjetas con búsqueda y formulario aparte, en lugar del campo de texto único del prototipo v1. Detalle en `../ui/historico/ui-v2/design.md`.

### 3.6 Requisitos mínimos de DAM
Se evaluó el proyecto contra la normativa del centro. Huecos detectados y cómo se resolvieron:
- **CRUD de 2 entidades relacionadas:** se añadieron las **acciones rápidas**: `grupo` 1:N `accion_rapida` 1:N `ejecucion`, con CRUD completo de grupos y acciones. Refuerzo con `regla_alerta` 1:N `notificacion` y con `nota` (espacio compartido).
- **BD de 3–4 tablas:** el diseño tiene 11 tablas, con `schema.sql` y repositorios.
- **Diseño de BD, casos de uso, pruebas y capturas en la memoria:** incluidos en la documentación y en el plan.
- **Elemento diferenciador:** cubierto de sobra (cámara/QR, servicio en segundo plano con notificaciones, P2P, terminal remota).
- **Flutter:** la normativa cita "Android Studio, Kotlin, Java" y Flutter no aparece, pero **el tutor lo aceptó (26/09/2026)**. Riesgo cerrado.
- **Agente en Python:** es parte fundamental del proyecto; sin él la app no funciona (02/10/2026).

### 3.7 TUI del agente y exportaciones
- **TUI en lugar de CLI (12/10/2026; Textual confirmado el 15/10/2026):** al escribir `sysmote` se abre una TUI con botones para todo, en vez de comandos que recordar.
- **Construida entera en la fase 1 (15/10/2026):** igual que la interfaz de la app, con cuatro secciones fijas (Emparejamiento, Historial, Base de datos y Notas). Las fases posteriores activan contenido dentro de ellas, no añaden botones. Sustituido por el panel el 24/12/2026.
- **Panel de una sola vista (24/12/2026):** una TUI se usa sin fricciones, así que lo útil se ve todo a la vez y solo se pulsa una tecla o se cambia de vista para lo que se usa poco. Sin menú, pestañas ni botones de navegación. Especificación en `../agente/tui.md`.
- **Exportar la base de datos (12/10/2026), en la fase 5:** dos teclas de la ventana Base de datos de la TUI que dejan los archivos en el escritorio. Los datos van en un JSON (descartados CSV, que pierde los tipos, y SQL con `INSERT`, que mezcla datos y estructura); la estructura, en archivos `.sql` leídos de `sqlite_schema`. Detalle en `01` §6.3.

### 3.8 Decisiones abiertas

Con su fecha límite para resolverlas. Cuando una se cierre, se pasa a la sección que le corresponda de §3 y se quita de aquí.

| Decisión | Estado | Cuándo resolverla |
|---|---|---|
| Fecha exacta del hito de febrero y fecha oficial de entrega de la memoria | **Pendiente de revisión** | Cuando se conozcan |
| ¿La red del centro deja salir el tráfico de iroh hacia los relés? (forma prevista de probarlo: abajo) | **Pendiente de revisión** (14/11/2026) | Antes de la defensa |
| Nombre «Sysmote» y marcas: comprobación preliminar en TMview (EUIPO, noviembre de 2026, solo marcas activas): ningún resultado idéntico. Existen un producto de Priente Software (`sysmote.com`) y el proyecto `freol35241/sysmote` en GitHub (Apache-2.0, 2021-2022). TMview no es una fuente oficial ni asesoría legal | **Pendiente de decidir** si hace falta una consulta legal o cambiar de nombre | Antes de publicar la primera versión |

**Red del centro.** Aún no se sabe en qué condiciones se podrá probar en el centro. Forma prevista, si el centro la permite: dejar el agente en marcha en el PC de casa, vigilarlo desde el centro con una sesión de AnyDesk y conectar el móvil por iroh desde la Wi-Fi del centro. AnyDesk también sale por la red del centro, así que, aunque funcione, no garantiza que funcione iroh: lo que cuenta es la conexión del móvil.

### 3.9 Pantalla de bienvenida de la app (implementada el 27/11/2026)

- **Avisos:** un `AlertDialog` nativo con el botón «Aceptar». Los fallos de conexión no usan popup: son un mensaje gris pequeño bajo los botones, sin botón de reintentar.
- **Marca de emparejada:** solo la borran un cambio real de dirección, huella o identificador iroh, y desemparejar. Cambiar entre Local e iroh no la borra.
- **Arranque:** la comprobación empieza por el token guardado; si el agente lo acepta, se entra sin pasar por la bienvenida. Sin emparejar no se avisa de nada al arrancar: el aviso gris sale tras guardar la hoja de conexión.
- **Avisos de sesión (27/11/2026, PR 24):** los dos son un popup nativo con «Aceptar»: «Tu sesión ha caducado. Inicia sesión de nuevo.» con `sesion_caducada`, y «Tu sesión ya no es válida. Inicia sesión de nuevo.» con `no_autenticado` (por ejemplo, un token revocado desde la TUI). Se decidió dar más información al usuario final, y el desvío que había respecto al diseño quedó cerrado. No avisan sin token guardado, con `desemparejado` ni con un login fallido, y cada uno sale una sola vez. «Cerrar sesión» y «Desemparejar» con un token que el agente ya no reconoce olvidan igualmente la sesión local.
- **Sin probar de punta a punta:** `sesion_caducada` solo con dobles de prueba, aunque el agente ya la envía (PR 25); la corrección de las conexiones paradas solo con un uvicorn de prueba.

### 3.10 Plan de fases: terminal y acciones rápidas, y la energía fuera (27/11/2026)

- **Fases en orden de ejecución.** Se renumeran de modo que el número de fase es el orden en que se hacen: 4 Instalación y servicio, 5 Terminal y acciones rápidas, 6 Notificaciones, 7 Descubrimiento, emparejamiento y espacio compartido, 8 Procesos, 9 Explorador de archivos (provisional), 10 Pulido (la 7 y la 8 se intercambiaron el 30/12/2026; la 9 se añadió el 31/12/2026). Detalle y fechas: `04`.
- **Terminal y acciones rápidas, en una sola fase.** Ejecutar una acción rápida es abrir una sesión de terminal con su comando, así que no hay un motor de ejecución aparte (ni `os.killpg` propio). Cómo ha quedado: §3.12.
- **Historial de acciones (tabla `ejecucion`).** Sin tasa de éxito ni duración media. Qué guarda: §3.12.
- **Notificar al terminar.** Es una opción global de Ajustes, no una casilla por acción. Se guarda desde la fase 5 y funciona desde la fase 6 (30/12/2026).
- **Ventana en el PC, opcional.** Abrir una ventana en el PC por cada sesión no compensa; se decide en Ajustes (§3.3).
- **El control de energía queda fuera del proyecto** (apagar, reiniciar, suspender, hibernar, bloquear). Motivos: una vez apagado el PC no se puede volver a encender desde el móvil (Wake-on-LAN descartado); sin sesión activa polkit puede denegarlo y exigiría una regla manual con sudo; hibernar suele no estar configurado. Solo hay un aviso al crear o ejecutar una acción rápida que apague o reinicie el PC. Pasa a `06`.

### 3.11 Servicio del agente (fase 4, 23/12/2026)

- **Un solo juego de servidores.** Los puertos son fijos, así que la TUI no arranca los suyos si ya hay un agente en marcha, y los para antes de instalar el servicio.
- **`sysmote serve` para systemd.** Es el mismo agente sin la TUI. Si no puede abrir sus puertos termina con error, y systemd lo reintenta a los 5 segundos. El túnel iroh se reinicia solo si falla.
- **Linger opcional, con un interruptor.** Afecta a todos los servicios del usuario, por eso no se activa al instalar.
- **«Quitar servicio» no avisa a la app.** Se recomienda desemparejar antes desde ella.
- **Fase cerrada con pruebas pendientes.** La instalación en un equipo limpio no se puede hacer por falta de equipo; las otras tres pruebas están en `04` (fase 4).

### 3.12 Acciones rápidas (fase 5, 23/12/2026)

- **La salida se enseña al terminar.** Si el comando acaba bien enseguida, la app se queda en Inicio y muestra lo que ha escrito en una hoja; si tarda, abre su terminal y la hoja sale al cerrarse. Con solo un aviso breve no se veía el resultado.
- **Si falla, su terminal se queda abierta** para leer el error. Si termina bien o se corta con Ctrl+C, se cierra.
- **Solo nombre, comando, icono, carpeta y confirmación.** Sin tiempo máximo ni carpeta de trabajo: el comando puede hacer lo mismo con `timeout` y `cd`.
- **La ficha se abre manteniendo pulsada la acción**, igual que la edición de una carpeta. El historial, desde un icono en Inicio, y el de una acción, desde su ficha.
- **El historial guarda** el comando ejecutado, inicio, fin, estado, código de salida y los últimos 2000 caracteres de la salida. tmux ya da el código de salida, así que se guarda, aunque el plan no lo prometía.
- **«Notificar al terminar» solo cubre las acciones rápidas**, no los comandos escritos en la terminal.
- **La cuadrícula empieza vacía**, sin acciones de ejemplo.

---

## 4. Lo descartado y por qué

**Descartado por no tener sentido estando lejos del PC** (va a `06` como posible "modo cercanía"):
- control multimedia (MPRIS);
- mezclador de volumen por aplicación y cambio de salida de audio. Mi motivo: "¿para qué querría modificar el volumen de una app si no estoy delante del PC?";
- batería de periféricos;
- abrir URLs en el PC;
- notificaciones del móvil al escritorio;
- ricing de KDE y personalización en general;
- portapapeles compartido. Se reconvirtió en **espacio compartido** de notas de texto y enlaces, que el 12/10/2026 pasó a formar parte del TFG (ver 3.5).
- explorador y transferencia de archivos (12/10/2026): sustituido por el espacio compartido. Desde el 31/12/2026 es la fase 9, provisional: falta decidir si entra (`04`).
- **Campo de texto único compartido para Notas (12/10/2026):** era la pantalla del prototipo v1. Se descartó porque no cubría notas de texto y enlaces con CRUD y búsqueda. Lo sustituye la lista de notas de `../ui/historico/ui-v2/`.

**Descartado por complejidad o por chocar con otros requisitos:**
- Terminal ligada a la conexión del móvil como comportamiento por defecto (14/10/2026): el comando se cortaba al cerrar o limpiar la app. Sustituida por sesiones persistentes con tmux.
- Historial de los comandos escritos en la terminal (23/12/2026): guardaría contraseñas (§3.3).
- Cliente de sesiones propio en lugar de tmux (14/10/2026): **aplazado a muy largo plazo** para eliminar la dependencia; por plazo no entra en el TFG (ver 06).
- Wake-on-LAN;
- 2FA;
- alertas con Firebase;
- soporte para otros escritorios o gestores de ventanas (solo KDE; expandir en el futuro);
- iOS (muy a futuro, fuera del alcance).

---

## 5. Planificación

Calendario, criterios, orden de recortes y lo que nunca se recorta: `04-plan-de-fases.md`. Lo esencial:
- **Beta v0.1 (mediados de diciembre – Navidad):** interfaz definitiva, métricas y conexión por iroh, sin login. No necesita cumplir los mínimos de DAM.
- **Hito de febrero:** la app se conecta al PC por iroh y ofrece la terminal y las gráficas.
- **Defensa:** primera o segunda semana de junio de 2027. Fechas pendientes: §3.8.

---

## 6. Entorno de pruebas

Métodos y alternativas descartadas: `02-necesidades-tecnologicas.md` §8.4. La matriz de pruebas de iroh está en `04` (fase 2) y en `doc/iroh/04-pruebas.md`.

El desarrollo diario **no depende de ninguna red externa**, porque la red del centro puede bloquear la comunicación entre el móvil y el PC:

| Método | Cómo funciona | Cuándo usarlo |
|---|---|---|
| **Emulador de Android** | Emulador de Android Studio en el mismo portátil; `10.0.2.2` apunta al portátil | Desarrollo sin móvil físico. Requiere virtualización activada. iroh también funciona en él (30/12/2026), pero los datos móviles se prueban en el móvil físico |
| **Móvil físico por red local** | El móvil y el portátil en la misma Wi-Fi, con la dirección, la huella y el código de registro de la TUI | Probar el flujo completo: emparejar, registrar, iniciar sesión |
| **Punto de acceso del móvil** | El portátil se conecta al punto de acceso del móvil; ambos quedan en una red privada propia | Probar como LAN real (incluido mDNS). Puede requerir abrir el puerto en el cortafuegos del portátil |
| **Repositorio simulado** | Versión falsa del repositorio de la app que devuelve datos inventados | Trabajar en pantallas sin el agente arrancado |
| **iroh (desde la fase 2)** | Túnel P2P que empieza por un relé y luego intenta pasar a conexión directa (detalle y versiones: `02` §3.3) | Acceder al PC desde fuera de casa, con un móvil físico. *Pendiente de revisión: confirmar con el centro que deja salir HTTPS con WebSocket y que no hay un proxy que inspeccione el tráfico (§3.8)* |
| **USB con `adb reverse`** | Obsoleto desde el 19/11/2026 como método de prueba; solo sigue sirviendo para instalar la app con `adb install` | — |

**Cuenta de pruebas (27/11/2026).** El agente de desarrollo se trata como entorno de pruebas: su base de datos y su cuenta se pueden rehacer cuando haga falta para ensayar el flujo completo, dentro y fuera de casa.

**Para la defensa:** punto de acceso del móvil como opción principal y un vídeo grabado como respaldo. No depender de la red del tribunal.

---

## 7. Forma de trabajar con Claude

- **Proyecto de Claude (organización actual):**
  - la fuente de los documentos 01–09 es `doc/` en el repositorio de GitHub (Alexxio070/Alex-TFG-DAM); la carpeta "Documentacion TFG" del proyecto de Claude es un espejo que se actualiza desde el repo;
  - el trabajo se organiza en hilos con prefijo **PROYECTO:** (desarrollo del TFG), **APRENDIZAJE:** (unidades de estudio) y **PREGUNTAS:** (dudas sueltas);
  - alex abre una sesión de Claude Code por rama `feature/*` o por tarea de documentación; cada sesión propone sus commits antes de hacerlos.
- **Ramas (27/11/2026):** `main` es la estable. Las ramas parciales `feature/agent`, `feature/interfaz` y `feature/iroh` son vistas de `main` con solo su parte, que se sincronizan con un commit de copia tras cada fusión y nunca se fusionan en `main`. Cada función o tarea va en su propia rama abierta desde `main` y fusionada por PR, con tres categorías de prefijo: `feature/` (funciones nuevas), `docs/` (solo documentación) y `refactor/` (todo lo demás: arreglos, mantenimiento, empaquetado y reestructuración), más un nombre descriptivo. Las ramas anteriores con otros prefijos (`fix/`, `chore/`, `build/`) conservan su nombre, porque coincide con los mensajes de fusión de `main`; y **la rama no se borra al fusionar**: da trazabilidad y ayuda a entender el historial. Solo se borra la carpeta de trabajo. Riesgo asumido: exceso de ramas. La documentación sin código puede ir directa a `main`.
- **Regla de confirmación previa (01/10/2026):** antes de generar o crear nada, Claude explica cómo ha entendido la petición y su plan (qué, cómo y por qué), y espera mi confirmación explícita. Nunca toca el repositorio salvo que yo lo pida.
- **No usar el conocimiento del proyecto como repositorio manual** del código: se queda desactualizado. El repositorio real es Git/GitHub.
- **Reparto de herramientas:**
  - chat o proyecto para planificar, entender conceptos y redactar la memoria;
  - Claude Code para escribir y depurar código.
- **Aprendizaje:** usar Claude como profesor y revisor más que como autor. Tengo que entender y poder defender todo el código.
- **Preferencia de trabajo:** antes de generar documentos, quiero que se me diga **cuántos y qué contendrá cada uno**, y que las propuestas vengan **numeradas** para que yo decida qué se añade y qué no.

---

## 8. Open source y uso de IA

- Cuando termine el TFG, **la app se publicará como open source**. Preocupación: a mucha gente le echan para atrás las apps "vibecodeadas".
- **Commits sin firma de IA:** desactivar la atribución en Claude Code (`"attribution"` en `settings.json`) o hacer yo los commits; los antiguos con firma se pueden limpiar con `git filter-repo` **después de la evaluación**.
- **Lo que genera confianza de verdad:** commits pequeños y concretos, tests y CI, un README honesto escrito por mí, código coherente que sé mantener y responder a issues con criterio. Declarar el uso de IA de forma breve ("asistido por IA, revisado y mantenido por el autor") en vez de ocultarlo.
- **Para el TFG (aclarado con el tutor, 28/09/2026):** usar librerías como infraestructura está permitido (por ejemplo, `xterm.dart`), incluso para la funcionalidad estrella. Lo que hay que evitar es copiar fragmentos concretos de código de internet sin entenderlos ni integrarlos. El proyecto puede estar asistido por IA siempre que yo entienda lo que hace y pueda defenderlo ante el tribunal (explicar cualquier parte o hacer un cambio en directo). Declararlo en la memoria.

---

## 9. Qué NO está en estos documentos

- **La normativa oficial de requisitos mínimos de DAM:** aquí solo está resumida (`03` §3) y cruzada con el plan (`04`, «Cobertura de los requisitos mínimos»); el original es el del centro.
- **Los tres documentos originales generados con otra IA:** obsoletos, sustituidos por los 01–06.
- **Explicaciones didácticas** (qué es un platform channel, cómo funciona un PTY…): conocimiento general que se puede volver a preguntar.
