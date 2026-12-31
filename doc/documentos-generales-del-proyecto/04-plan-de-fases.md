# Plan de Desarrollo por Fases: Sysmote

## Criterios de planificación

1. **Primero lo más arriesgado.** La conexión entre el móvil y el PC con iroh es la parte más crítica y con más incertidumbre, así que va justo después de la interfaz y las métricas (fase 2). Si da problemas, se descubre en noviembre, con tiempo para aplicar el plan B.
2. **Después, lo obligatorio y lo que más pesa en la nota.** Los requisitos mínimos del proyecto se completan en la fase 5 (febrero); las funciones de menor impacto, al final.
3. **Fases difíciles intercaladas con fáciles.** Así no se acumula todo lo complejo al final y cada fase difícil va seguida de un respiro.
4. **Cada fase termina con algo que funciona.** Nunca se empieza una fase dejando la anterior a medias.
5. **Dos hitos intermedios:** una beta mínima en Navidad y una versión funcional en febrero (ver sus apartados más abajo).
6. **Se parte de cero en desarrollo móvil.** Las estimaciones incluyen tiempo de aprendizaje y asumen dedicación a tiempo parcial, compaginada con clases.

*Fechas orientativas desde finales de septiembre de 2026. Calendario académico: primera evaluación, semana del 8 de diciembre; segunda evaluación, segunda semana de marzo. Cierre funcional el 14 de mayo; después, solo corrección de errores, memoria y defensa. La defensa es la primera o la segunda semana de junio de 2027. **Pendiente de revisión:** la fecha exacta del hito de febrero y la de entrega de la memoria (`07-resumen-decisiones-y-contexto.md` §3.8); ajustar el plan cuando se conozcan.*

**Leyenda de dificultad:** 🟢 fácil · 🟡 media · 🔴 difícil

---

## Calendario

Las fases van numeradas en el orden en que se hacen.

| Fase | Contenido | Dificultad | Fechas orientativas |
|---|---|---|---|
| 0 | Preparación, entorno de pruebas y Flutter | 🟢 | Sep – Oct (cerrada) |
| 1 | Agente y métricas reales (interfaz ya hecha) | 🟢🟡 | Oct – Nov (cerrada) |
| 2 | Conexión remota con iroh (prueba de concepto, integración y pruebas) | 🔴 | Nov – Dic (cerrada) |
| **Beta v0.1** | Interfaz + métricas por iroh, sin login | | **Publicada el 16/11/2026** |
| 3 | Seguridad (login, dentro de la TUI ya construida en la fase 1) | 🔴 | Dic – Ene (cerrada el 19/11/2026) |
| 4 | Instalación y servicio | 🟡 | Dic (cerrada el 23/12/2026, con tres pruebas pendientes) |
| 5 | Terminal y acciones rápidas (v0.2) | 🔴 | Dic (cerrada el 24/12/2026, con pruebas pendientes) |
| **Hito** | iroh + terminal + gráficas | | **Febrero** |
| 6 | Notificaciones, reglas de alerta y servicio en primer plano | 🟡🔴 | Dic (cerrada el 30/12/2026) |
| 7 | mDNS, escáner de QR en la app y espacio compartido | 🟡 | Dic (cerrada el 30/12/2026, con pruebas pendientes) |
| 8 | Procesos | 🟢 | Mediados – finales de abr |
| 9 (provisional) | Explorador de archivos, por decidir si entra | 🟡 | Entre la 8 y la ronda 2 |
| **Ronda 2** | Auditoría completa | | Al acabar las funciones, antes del pulido |
| 10 | Pulido | 🟢 | May (cierre funcional el 14/05) |
| Memoria | Redacción final | | May – jun |
| **Defensa** | | | **Primera o segunda semana de junio** |
| Extra | Temas de terminal (`06-ideas-de-futuro.md`) | 🟢 | Si da tiempo |

---

## Estado actual (30/12/2026)

- **Cerradas:** fases 0 a 7; de la 4 a la 7, con pruebas pendientes (ver sus apartados). Beta v0.1 publicada el 16/11/2026; agente publicado en PyPI como `sysmote` 0.1.0 (19/11/2026).
- **Interfaz:** pantalla de bienvenida del primer inicio y avisos de sesión caducada y no válida, implementados (27/11/2026).
- **Agente:** caducidad de la sesión a 7 días y error `sesion_caducada`, fusionados (PR 25).
- **Fase 5:** la terminal remota y las acciones rápidas funcionan en un móvil físico, por red local y por iroh con datos móviles.
- **Fase 6:** los avisos del PC llegan a un móvil físico bloqueado, por iroh con datos móviles.
- **Fase 7:** en un móvil físico, el QR crea la cuenta y las notas van en los dos sentidos.
- **Siguiente:** la fase 8 (Procesos).
- **Sin probar de punta a punta:** el aviso de `sesion_caducada` con el agente real; el cliente HTTPS tras dejar la app parada más de 5 s; qué camino usa iroh (directo o relé) y el cambio de Wi-Fi a datos con la app abierta.

---

## BLOQUE 1: Beta v0.1 (objetivo: Navidad)

### Fase 0 — Preparación y aprender Flutter 🟢
**Duración:** ~3 semanas (finales de septiembre – mediados de octubre)

**Estado (12/10/2026): fase cerrada.** Además, la interfaz definitiva de la app quedó hecha con *placeholders* y datos simulados (ver `doc/ui/estructura-app.md`).

**Objetivos:**
- Instalar Flutter y Android Studio.
- Configurar el **entorno de pruebas**: depuración USB en el móvil, `adb reverse` y emulador.
- Crear el repositorio Git con la estructura `App-movil/` + `agent/` y la rama `main`.
- Aprender lo básico de Dart: variables, clases, `async`/`await`, `Future`, `Stream`.
- Hacer el tutorial oficial de Flutter (widgets, estado, navegación entre pantallas).

**Terminada cuando:** la app se ejecuta en tu móvil conectado por USB y el repositorio tiene sus primeros commits.

---

### Fase 1 — Agente y métricas reales 🟢🟡
**Duración:** ~3 semanas (mediados de octubre – principios de noviembre)

**Estado (20/10/2026): fase cerrada.** Todos los objetivos cumplidos, más el comando `sysmote` instalable y el aviso «No se puede conectar con el agente» con reintento. Probado por USB con `adb reverse` contra el agente real y con el APK release en el móvil.

**Objetivos:**
- Crear el agente (`agent/`), en capas, con endpoint de métricas (CPU, RAM, discos, temperatura).
- Construir la TUI definitiva de `sysmote` (banner, cuatro secciones fijas: Emparejamiento, Historial, Base de datos, Notas), vacías o con solo lo que ya existe en la BD.
- App: repositorio real de métricas, pantalla de dirección del agente, gráficas con datos reales cada 1 s.
- Probar por USB con `adb reverse`.

Detalle técnico: `01-memoria-tecnica.md` §3 (Módulo B) y `doc/agente/tui.md`.

**Terminada cuando:** la pantalla de métricas muestra el estado real del portátil en vivo, con gráficas, el resto de pantallas siguen funcionando con datos simulados, y `sysmote` abre la TUI definitiva con sus cuatro secciones.

**Si vas con retraso:** cifras reales sin gráficas en vivo; las gráficas se completan para el hito de febrero.

---

### Fase 2 — Conexión remota con iroh 🔴
**Duración:** ~6 semanas (principios de noviembre – mediados de diciembre)

**Estado (12/11/2026): fase cerrada.** Túnel iroh en el agente, repositorio iroh en la app con el selector local/iroh de Ajustes, matriz de pruebas hecha en casa (los 5 casos) y conexión probada en una red restrictiva real. Detalle y resultados: `doc/iroh/`.

**Por qué va aquí:** es la parte más crítica y con más incertidumbre del proyecto. Hacerla pronto deja margen para resolver problemas o aplicar el plan B sin poner en riesgo la beta ni el hito de febrero.

**Objetivos:**
- Prueba de concepto del túnel iroh (primera semana): reenviar el puerto local del agente a través de iroh.
- Integrar iroh en el agente (punto de conexión, identificador estable) y en la app (el túnel real; el selector local/iroh de Ajustes ya existe).
- Matriz de pruebas en casa:
  1. Móvil y PC en la misma Wi-Fi: la conexión debe pasar a directa.
  2. Móvil con datos móviles y PC en casa: empieza por el relé y debe intentar pasar a directa.
  3. Bloquear el UDP saliente en el cortafuegos del PC (red restrictiva simulada): todo el tráfico debe ir por el relé.
  4. Cambiar de Wi-Fi a datos móviles en mitad del uso: comprobar la reconexión.
  5. Reiniciar el agente y el PC: el identificador iroh debe ser el mismo.
- Después, repetir la conexión desde una red restrictiva real (centro o Wi-Fi pública): probada y funciona (12/11/2026). No era la red del centro, que sigue pendiente (`07` §3.8).

Detalle técnico: `02-necesidades-tecnologicas.md` §3.3 y §4.2.

**⚠️ Seguridad hasta la fase 3 (incluida la beta):** hasta que exista el login, cualquiera que conozca el identificador iroh puede llegar al agente. Mientras tanto, el agente solo expone las métricas (solo lectura), el identificador no se comparte y el agente se arranca a mano solo para probar.

**Al terminar:** generar el APK y publicarlo como release `v0.1-beta`.

**Terminada cuando:** las métricas de la fase 1 se ven en el móvil desde datos móviles contra el PC de casa, y la matriz de pruebas está documentada.

**Plan B:** si iroh no funciona, documentar por qué en la memoria, seguir en modo LAN (USB, punto de acceso o misma Wi-Fi) y dejar el acceso remoto como trabajo en curso, con la prueba de concepto como evidencia.

---

### ✅ Qué es la beta v0.1 (mediados de diciembre – Navidad)
> Una app Android con la interfaz definitiva (lo que aún no está hecho muestra *placeholders*) que se conecta al PC de casa desde cualquier red a través de iroh y muestra las métricas en vivo con gráficas. Sin login: el agente solo expone métricas de solo lectura y se arranca a mano.

La conexión por iroh ya está hecha (fase 2) y la release `v0.1-beta` está publicada desde el 16/11/2026.

La beta **no** necesita cumplir los requisitos mínimos del proyecto (qué fase cubre cada uno: «Cobertura de los requisitos mínimos», al final).

---

## BLOQUE 2: Núcleo del TFG (mediados de diciembre – mayo)

### Fase 3 — Seguridad 🔴
**Duración:** ~3 semanas (mediados de diciembre – principios de enero, con las vacaciones de Navidad)

**Por qué va aquí:** la terminal (fase 5) da acceso a tu shell, así que no puede exponerse por iroh sin login.

**Objetivos:**
- Activar dentro de «Emparejamiento» (TUI ya construida en la fase 1): configuración inicial (certificado TLS y modo registro con el QR y el código de un solo uso; la cuenta la crea la app con `POST /registro`), cambiar contraseña, cerrar todas las sesiones, reiniciar los intentos de login y QR de emparejamiento en «Dispositivo». Hasta la fase 7, sin escáner, la dirección, la huella y el código se escriben a mano en la app.
- Base de datos: primeras tablas (`usuario`, `sesion`, `intento_login`).
- Agente: HTTPS, login con token de sesión, todas las rutas protegidas, límite de intentos.
- App: pantalla de login (se diseña en esta fase), certificate pinning, token seguro y botón «Desemparejar» en Ajustes.
- Comprobar que todo funciona igual por red local y por iroh. (El USB con `adb reverse` ya no se usa como método de prueba: obsoleto desde el 19/11/2026.)

Detalle técnico: `01` §5 (Seguridad).

**Terminada cuando:** sin login no se puede hacer nada (tampoco por iroh), un certificado distinto es rechazado y «Cerrar todas las sesiones» expulsa al móvil.

**Lo que no se recorta:** el login y el TLS.

**Estado (19/11/2026): fase cerrada.** El agente y la app tienen login, registro con código de un solo uso, token en el Keystore, huella del certificado fijada, «Cerrar sesión» y «Desemparejar», y la TUI de emparejamiento con configuración inicial, cambio de contraseña, cierre de todas las sesiones y reinicio de intentos. Probado por el autor en un móvil físico (Xiaomi Redmi 13C, Android 15) por red local y por iroh con datos móviles, con los tres criterios de «Terminada cuando» comprobados: sin login no se puede hacer nada, una huella distinta es rechazada y «Cerrar todas las sesiones» expulsa al móvil. El USB con `adb reverse` queda fuera: ya no se usa como método de prueba. Las limitaciones conocidas del túnel iroh (IPv6, relé caído, fugas de memoria y la falta de un test automático de la conexión real) se dan por cerradas sin probarlas, porque el autor no puede reproducirlas, y quedan documentadas como limitaciones conocidas en `doc/iroh/04-pruebas.md`.

---

### Fase 4 — Instalación y servicio 🟡
**Duración:** ~2 semanas (primera quincena de diciembre; la semana del 8 es de exámenes)

**Por qué va aquí:** es corta y deja el agente instalable con `pipx` y activo desde el arranque, sin tener la TUI abierta, que es lo que necesita la terminal para usarse desde fuera de casa.

**Objetivos:**
- Empaquetar el agente para instalarlo con `pipx install` (el agente está publicado en PyPI como `sysmote` desde el 19/11/2026, con publicación automática desde GitHub Actions); comprobar las dependencias del sistema (`tmux`, terminal gráfica).
- Activar dentro de «Emparejamiento» los botones «Instalar servicio», «Quitar servicio» y «Estado»: servicio systemd de usuario con el punto de conexión iroh activo desde el arranque. «Quitar servicio» avisa a la app si está conectada, para que olvide el equipo.
- Completar el README (ya tiene una guía de instalación manual) con la instalación por `pipx`, el uso básico y la prueba por red local y por iroh.
- Probar la instalación desde cero, repetir la prueba 5 de la matriz de la fase 2 (el identificador iroh sobrevive al reinicio) y hacer capturas para la memoria.

Detalle técnico: `01` §8 (Despliegue) y `02` §7.

**Terminada cuando:** en un equipo limpio, con `pipx install`, la TUI y el APK, todo funciona, también por iroh, y sobrevive a un reinicio.

**Estado (23/12/2026): fase cerrada, con tres pruebas manuales pendientes.** El agente se instala con `pipx` desde el repositorio y se queda en marcha como servicio de usuario, que se instala, se quita y se consulta desde la TUI, con *linger* opcional y aviso de las dependencias que faltan. La versión de PyPI sigue siendo la 0.1.0, anterior al servicio; la 0.2 sale con el hito de febrero.

- **Probado por el autor** en su PC y en un móvil físico (Xiaomi): instalar el servicio desde la TUI, que siga activo con la TUI cerrada, login y métricas por iroh, conexión por red local y reinicio automático a los 5 segundos tras cortar el proceso, sin perder la sesión de la app.
- **Pendiente de probar:**
  1. Abrir `sysmote` con el servicio en marcha: debe avisar de que ya hay un agente y no arrancar otro.
  2. Reiniciar el PC, sin y con *linger*: el agente debe volver solo, con el mismo identificador iroh.
  3. «Quitar servicio».
- **Sin comprobar:** la instalación en un equipo limpio, porque el autor no dispone de uno. Esa parte de «Terminada cuando» no se ha cumplido.
- **Cambio respecto al objetivo:** «Quitar servicio» no avisa a la app; el diálogo recomienda pulsar antes «Desemparejar» en ella.

---

### Fase 5 — Terminal y acciones rápidas (v0.2) 🔴
**Duración:** ~8 semanas (mediados de diciembre – principios de febrero, con las vacaciones de Navidad)

**Por qué van juntas:** una acción rápida es un comando que se ejecuta en una sesión de terminal. Ejecutarla es abrir esa sesión con su comando, así que no hace falta un motor de ejecución aparte y las dos piezas comparten agente, WebSocket y pantalla de la app.

**Objetivos, terminal** (hecha el 23/12/2026; lo que falta por probar está en «Pendientes de cada fase»)**:**
- Agente: sesiones de terminal sobre tmux (crear, listar, cerrar), WebSocket que engancha la sesión y recupera el historial. La ventana en la terminal gráfica del PC es opcional: un interruptor en Ajustes, desactivado por defecto, la abre o no.
- App: xterm.dart conectado al WebSocket y reenganche al volver a abrir la app; cada pestaña se engancha a su propia sesión de tmux.
- Pruebas con Zsh y programas a pantalla completa, por red local y por iroh. `vim` funciona; `btop` necesita una configuración con menos paneles, porque con todos pide 80×24 (`doc/terminal/03-problemas-y-soluciones.md` §9).
- Pruebas de persistencia: un comando largo sigue tras cerrar la app y cortar la red, y se recupera al volver.

**Objetivos, acciones rápidas** (implementados el 23/12/2026 y probados en el móvil el 24/12/2026)**:**
- BD: tablas `grupo`, `accion_rapida` y `ejecucion`, con repositorios. El historial recoge el comando ejecutado, el inicio y el fin, el estado, el código de salida y el final de la salida.
- Agente: CRUD completo de grupos y acciones. Ejecutar una acción es crear una sesión de terminal con su comando; cuando el comando termina bien, la pestaña se cierra sola; si falla, se queda abierta.
- App: cuadrícula de inicio conectada al agente (crear, editar, borrar, reordenar), ficha de acción e historial. Al pulsar una acción (y confirmar, si lo pide), la app enseña su salida si termina enseguida; si tarda o falla, abre su pestaña en Terminal.
- Aviso al crear o ejecutar una acción que apague o reinicie el PC: no se podrá volver a encender desde el móvil.
- Ajustes: la opción «Notificar al terminar», solo para las acciones rápidas, se guarda aquí; empieza a funcionar en la fase 6.
- Exportaciones desde la TUI (datos y estructura de la BD).

Detalle técnico: `01` §3 (Módulos A y E) y §6.3 (exportaciones), `doc/terminal/` y `07` §3.3 y §3.10.

**Terminada cuando:** puedes trabajar con tu shell real desde el móvil, incluidos `htop` y `vim`, desde fuera de casa, y un comando largo sigue ejecutándose tras cerrar la app y se recupera al volver a abrirla; y puedes crear el grupo "Proyecto", añadirle la acción "Actualizar repo", pulsarla y ver su salida en directo en una pestaña de la terminal que se cierra sola al terminar, consultar el historial, editarla y borrarla, y las dos teclas de exportación de la TUI dejan sus archivos en el escritorio.

**Estado (24/12/2026): fase cerrada, con pruebas pendientes.** La terminal, las acciones rápidas con su historial y la sección «Base de datos» de la TUI están hechas.

- **Probado por el autor** en un móvil físico (Xiaomi), por red local y por iroh con datos móviles: la terminal, recuperar un comando largo tras cerrar la app, y las acciones rápidas con su ficha e historial.
- **Pendiente:** las pruebas de «Pendientes de cada fase» y las sueltas de conexión, que pasan a la ronda 1.
- **Se publica después:** la versión 0.2 del agente y el APK salen con el hito de febrero.

**Nunca se recorta:** la terminal (función estrella del proyecto) ni el CRUD de acciones rápidas (requisito mínimo).

---

### 🎯 Hito de febrero
> La app se conecta al agente Python del PC a través de iroh y ofrece la terminal y las gráficas de rendimiento.

Requiere las gráficas (fase 1), el login (fase 3) y la terminal por iroh (fase 5). Si la fecha es antes de mediados de febrero, la terminal no llega y hay que ajustar.

---

### Fase 6 — Notificaciones, reglas de alerta y servicio en primer plano 🟡🔴
**Duración:** ~3 semanas (mediados de febrero – principios de marzo; la segunda evaluación es la segunda semana de marzo)

**Objetivos:**
- Agente: WebSocket de eventos, comando `sysmote notify`, BD de reglas de alerta y notificaciones.
- Reglas de alerta con CRUD completo desde la app; historial de notificaciones con filtros.
- App: servicio en primer plano (mantiene el túnel iroh y la conexión de eventos) y notificaciones locales. *Cubre el elemento diferenciador "notificaciones / servicios en segundo plano".*
- Activar la opción de Ajustes «Enviar notificación cuando un comando termine» (se guarda desde la fase 5), que avisa al terminar una acción rápida.

Detalle técnico: `01` §3 (Módulo G) y `02` §4.1 (servicio en primer plano) y `doc/ui/segundo-plano.md`.

**Terminada cuando:** con el móvil bloqueado y fuera de casa recibes un aviso al terminar un comando en el PC y cuando salta una regla de alerta.

**Estado (30/12/2026): fase cerrada, con pruebas pendientes.** Están hechos todos los objetivos: historial, `sysmote notify`, reglas de alerta, avisos de las acciones rápidas, servicio en primer plano y las pantallas de la app.

- **Probado** con las pruebas automáticas y en el emulador (Android 15), con un agente aislado: por iroh y con la pantalla apagada llegan el aviso de una macro y el de una regla.
- **Probado en un móvil físico** (Xiaomi Redmi 13C), por iroh con datos móviles: con el móvil bloqueado llegan, en unos 2 segundos, el aviso al terminar una macro y el de una regla de alerta. El móvil estaba cargando y llevaba bloqueado alrededor de un minuto.
- **Pendiente:** saber si Xiaomi corta los avisos con el tiempo y lo demás de «Pendientes de cada fase».

---

### Fase 7 — Descubrimiento, emparejamiento y espacio compartido 🟡
**Duración:** ~3 semanas (mediados de marzo – principios de abril)

**Objetivos:**
- mDNS: el agente se anuncia y la app lo encuentra sin escribir la dirección.
- Escáner de QR en la app (la TUI ya muestra el QR desde la fase 3): la app lo escanea, guarda la huella y crea la cuenta sin escribir a mano la dirección, la huella ni el código. *Cubre el elemento diferenciador "uso de sensores/cámara".*
- Espacio compartido: BD y CRUD de notas, vista «Notas» de la TUI, con su propia tecla, y pantalla de notas de la app conectada al agente (la interfaz ya existe con datos simulados).
- «Compartir con…» de Android: crear una nota con el texto o el enlace compartido desde otra app.

Detalle técnico: `01` §3 (Módulo F) y §5.1 (registro por QR).

**Estado (30/12/2026): fase cerrada, con pruebas pendientes.** Están hechos todos los objetivos: las notas en el agente, en la TUI y en la app, el escáner de QR, mDNS y «Compartir con…».

- **Probado en un móvil físico** (Xiaomi Redmi 13C), con una copia de la app y un agente aislado:

  | Prueba | Conexión |
  |---|---|
  | Escanear el QR con la cámara, crear la cuenta y guardar una nota que llega al PC | iroh, sin acceso por red local |
  | Notas en los dos sentidos | iroh con datos móviles, y modo Local por USB |
  | Una huella falsa se rechaza | Modo Local por USB |
  | «Buscar en la red» encuentra el PC y no rellena la huella | Wi-Fi |
  | «Compartir con…» con la app abierta, cerrada, sin sesión y con el PC sin responder | iroh con datos móviles |

- **Cómo se probó:** las notas del PC se crearon con el mismo servicio que usa la TUI, no desde su ventana. El QR se probó antes de acortar los formularios de la cuenta.
- **Pendiente:** las dos pruebas de «Pendientes de cada fase».

**Terminada cuando:** una instalación nueva se empareja y crea la cuenta escaneando un QR, y una nota guardada desde el móvil aparece en el PC al consultarla (y al revés).

---

### Fase 8 — Procesos 🟢
**Duración:** ~2 semanas (mediados – finales de abril)

**Objetivos:**
- Agente: lista de procesos con consumo (CPU y memoria), búsqueda por nombre o PID, finalizar (SIGTERM → SIGKILL) y congelar.
- App: sección «Procesos» en el menú lateral, con confirmación al finalizar o congelar.

Detalle técnico: `01` §3 (Módulo D). El control de energía (apagar, reiniciar, suspender, hibernar, bloquear) queda fuera del proyecto (`07` §3.10); solo se avisa al crear acciones rápidas que apaguen o reinicien el PC.

**Terminada cuando:** puedes ver qué procesos consumen más, buscar uno, congelarlo y finalizarlo desde el móvil.

---

### Fase 9 (provisional) — Explorador de archivos 🟡
**Duración:** sin estimar. **Todavía no está decidido que entre en el proyecto.** Si no entra, se pasa de la fase 8 a la ronda 2; la numeración no cambia.

**Condición para entrar:** una prueba de velocidad con un archivo de 50 MB, por red local y por el relé de iroh, y que el autor lo confirme.

**Objetivos, si entra:** navegar por los archivos del PC desde el móvil, descargarlos y subirlos. Detalle: `06` §2.

---

### Fase 10 — Pulido 🟢
**Duración:** ~2 semanas (mayo, hasta el cierre funcional del 14/05)

**Objetivos:**
- Revisión general:
  - mensajes de error comprensibles;
  - estados de carga;
  - reconexión automática y cambio automático entre conexión local y túnel iroh;
  - pruebas de instalación desde cero.
- Completar las pruebas automáticas y la tabla de casos de prueba.
- Manual de usuario (uso de cada pantalla, con capturas).

**Terminada cuando:** la app se siente como un producto terminado, no como un prototipo.

---

## Si vas con retraso después de la beta

La fase 9 es provisional: es lo primero que se quita. Después, recortar en este orden (lo primero es lo que menos se pierde):

1. **Reglas de alerta con CRUD** (fase 6): mantener solo `sysmote notify`.
2. **Resumen de la salida en el historial** (fase 5): dejar solo el comando y la fecha.
3. **mDNS** (fase 7): el QR ya evita escribir la dirección.
4. **Escáner de QR** (fase 7): mantener la introducción a mano de la dirección, la huella y el código.

**Nunca se recortan:** conexión por iroh (o su plan B documentado), terminal (función estrella), CRUD de acciones rápidas (requisito mínimo), login y TLS, y pulido mínimo de errores.

---

## Sueltas y cierres

Lo que no entra estrictamente en ninguna fase (pulidos, auditorías, pruebas pendientes, limpieza) se hace al cerrar cada fase o en una de las tres rondas fijas.

### Al cerrar cada fase

- Pruebas automáticas pasando (`pytest` y `ruff` en el agente; `flutter test` y `dart format` en la app).
- Documentación al día: estructura del agente y de la app, pruebas, decisiones (`07`) y una entrada en `08` si algo cambió.
- Capturas y casos de prueba para la memoria.
- Probado en el móvil físico, por red local y por iroh.
- Rama de la función fusionada y conservada, ramas parciales sincronizadas y carpetas de trabajo temporales borradas.

### Tres rondas fijas

| Ronda | Cuándo | Qué se revisa |
|---|---|---|
| 1 | Hito de febrero (al cerrar la fase 5) | Seguridad y código de lo hecho; coherencia de la documentación; prueba completa por iroh fuera de casa; versión 0.2 del agente en PyPI y release del APK |
| 2 | Al acabar las funciones (fase 8, o la 9 si entra) y antes del pulido (fase 10) | Auditoría completa: seguridad, complejidad innecesaria, módulos, código muerto, arquitectura, funciones que no hacen lo esperado y errores visuales; documentación entera. Primero un informe, sin tocar nada; después, los arreglos que elija el autor. La instalación desde cero se prueba en la fase 10 |
| 3 | Final, antes de entregar la memoria | README, licencias e historial de git; APK firmado y versión final del agente; copia de seguridad de los informes de auditoría |

### Cajón de sueltas

| Suelta | Se hace con |
|---|---|
| Pruebas pendientes del servicio (fase 4): TUI con el servicio en marcha, reinicio del PC sin y con *linger*, y «Quitar servicio» | Ronda 1 |
| Probar de punta a punta `sesion_caducada` con el agente real | Ronda 1 |
| Probar el cliente HTTPS tras dejar la app parada más de 5 s | Ronda 1 |
| Comprobar qué camino usa iroh (directo o relé) y el cambio de Wi-Fi a datos con la app abierta | Ronda 1 |
| Comprobación legal del nombre «Sysmote» (`07` §3.8) | Antes de publicar la primera versión |
| Limpieza del historial de git (autores, etiqueta `v0.1-beta`) | Ronda 3 |
| Firma y versionado del APK | Ronda 3 |

### Pendientes de cada fase

| Fase | Qué falta |
|---|---|
| Fase 5 (Terminal) | Probar qué pasa con las terminales al cerrar la sesión del usuario en el PC, con *linger* y sin él |
| Fase 5 (Terminal) | Probar la ventana del PC con otras terminales gráficas: solo se ha probado kitty |
| Fase 5 (Terminal) | Medir desde el móvil lo que tarda en abrirse una terminal, en red local y por relé |
| Fase 5 (Terminal) | Comprobar en el móvil que el teclado no pierde letras mientras se abre una terminal |
| Fase 6 (Notificaciones) | Comprobar en el Xiaomi que llega un aviso tras una hora o más bloqueado y sin cargar |
| Fase 6 (Notificaciones) | Probar en el Xiaomi que la revisión de cada 15 minutos recupera el servicio, y los pasos de la ayuda por marca |
| Fase 6 (Notificaciones) | Medir el consumo de batería con «Recibir avisos» activado |
| Fase 7 (Emparejamiento y notas) | Probar en el Xiaomi las notas en modo Local por Wi-Fi, en los dos sentidos |
| Fase 7 (Emparejamiento y notas) | Cambiar la IP del PC con la app abierta en modo Local: debe reconectar sola en menos de un minuto |
| Agente (general) | Documentar la API, el esquema, la seguridad y la instalación en `doc/agente/` |

---

## Redacción y defensa (mayo – primera o segunda semana de junio)

**Memoria final:** introducción y justificación, planificación, tecnologías, diagrama E/R, diagrama de casos de uso, capturas, pruebas (incluida la matriz de iroh), manual de instalación y uso, estado del arte y decisiones de cada fase.

**Demo recomendada:**
1. Instalar el agente.
2. Emparejar por QR.
3. Mostrar las métricas.
4. Usar la terminal.
5. Ejecutar una acción rápida y ver su salida en directo y su historial.
6. Buscar y finalizar un proceso.
7. Recibir una notificación al terminar un comando.

Si la red lo permite, hacerlo todo desde datos móviles contra el PC de casa a través de iroh.

**Respaldo:** conexión por punto de acceso del móvil y vídeo grabado de la demo. El entorno de pruebas está en `07` §6.

---

## Cobertura de los requisitos mínimos

| Requisito | Dónde se cubre |
|---|---|
| App Android | Todo el proyecto (Flutter, aceptado por el tutor) |
| Capas, Git, manual de instalación | Tareas transversales (abajo) · Fase 4 |
| Interfaz, navegación, validaciones | Interfaz definitiva (ya hecha) · fase 3 (login) · formularios de las fases 5, 6 y 7 |
| Registro / login | Registro con código y login: fase 3 (el QR lo muestra la TUI) · Escáner de QR en la app: fase 7 |
| CRUD de 2 entidades relacionadas | **Fase 5** (grupo y acción rápida) · refuerzo en la fase 6 (regla de alerta) y la fase 7 (nota) |
| Lógica de negocio | Búsqueda de procesos (fase 8), historial de acciones (fase 5), umbrales (fase 6) |
| Gestión de errores | Todas las fases · revisión en la fase 10 |
| BD de 3–4 tablas con relaciones, `schema.sql`, repositorios | Fase 3 (5 tablas) · fase 5 (8 tablas) · fase 6 (10 tablas) · fase 7 (11 tablas) |
| Documentación completa | Material por fase · redacción final |
| Elemento diferenciador | P2P con iroh (fase 2), terminal remota (fase 5), servicios en segundo plano y notificaciones (fase 6), cámara/QR (fase 7) |

---

## Tareas transversales (en todas las fases)

Se hacen de forma continua, no como una fase aparte. Son requisitos mínimos del proyecto.

- **Git y ramas:** ver `07` §7.
- **Arquitectura en capas** (App MVVM, Agente por capas): ver `01` §4.2.
- **Base de datos:** `agent/sysmote/schema.sql`, acceso siempre a través de repositorios (ver `01` §6).
- **Pruebas:** pytest en el agente, `flutter_test` en la app (ver `02` §8.3), más una tabla de casos de prueba manuales por fase.
- **Material para la memoria:** al cerrar cada fase, capturas de pantalla, casos de prueba realizados y decisiones tomadas.

El entorno de pruebas (métodos, matriz de iroh y cuenta de pruebas) está en `07-resumen-decisiones-y-contexto.md` §6.
