# Diseño final de la interfaz

> **Estado: definitivo.** Refleja el código real de `App-movil/lib/`, verificado leyendo cada pantalla el 20/10/2026; Métricas y la conexión de Ajustes, revisadas de nuevo el 14/11/2026; login y huella del certificado, el 18/11/2026; Inicio, el 23/12/2026; Notas y el escáner de QR, el 30/12/2026. Sustituye a [`historico/ui-v1/design.md`](historico/ui-v1/design.md) y [`historico/ui-v2/design.md`](historico/ui-v2/design.md) como referencia de diseño; esos dos documentos se conservan como **historial** de cómo se llegó hasta aquí (el prototipo inicial y la primera especificación de Notas).

## 0. Cómo leer este documento

- Cada pantalla se describe tal como está implementada hoy, no como se planeó. Donde el código y un diseño anterior discrepaban, gana el código, y se anota el porqué.
- **Ya no hay nada simulado** (30/12/2026): toda la app habla con implementaciones reales, por HTTPS (con la huella del certificado fijada) o por un túnel iroh, según el modo de Ajustes (ver secciones 3, 4, 7 bis y 8), y `SharedPreferencesSettingsRepository` guarda los ajustes en el móvil.
- **Login (fase 3):** sin sesión, la app solo muestra `LoginView` (sección 7 bis); `ShellView` y todas las secciones solo aparecen con una sesión abierta.
- Las sesiones de terminal son del agente (tmux): su diseño y su API están en [`../terminal/`](../terminal/README.md). La sección 5 describe lo que hace la app con ellas.

## 1. Estructura general

- Pantalla base: `Scaffold` con `AppBar` propia arriba, cuerpo con la sección activa debajo, y el drawer y su scrim superpuestos en un `Stack`.
- **AppBar:** 64 dp + el margen superior del sistema, fondo `surface`, borde inferior 1 dp `border`. Botón de menú 44×44, título 18 sp/700, `letterSpacing -0.18`. En Inicio hay además un icono a la derecha que abre el historial de macros y, en Avisos, uno que abre las reglas de alerta.
- **Drawer** (`AppDrawer`, 280 dp de ancho, fondo `surface`, sombra lateral):
  - Se abre con el botón de menú, **o arrastrando desde una franja de 24 dp en el borde izquierdo**, y se cierra arrastrando hacia la izquierda (sobre el drawer o el scrim) o tocando el scrim. El panel sigue al dedo; al soltar, se completa la apertura o el cierre según la posición (>50 %) o la velocidad (>365 dp/s, con `AnimationController.fling`).
  - Animación de 280 ms, curva `Cubic(0.2, 0.8, 0.2, 1)`; el scrim (negro al 45 %) se desvanece en los primeros 240 ms.
  - Cabecera (64 dp + margen superior): botón X + nombre de la sección activa.
  - Opciones: Inicio, Métricas, Terminal, Notas, Avisos (48 dp de alto, radio 12; la activa va en color de acento con texto blanco).
  - Pie: botón de engranaje (abre Ajustes) a la izquierda, estado de conexión a la derecha (punto verde + «Conectado» o punto gris + «Desconectado»). Se actualiza con la comprobación de la sesión, cada 10 segundos y al volver a la app.
  - Elegir una sección cierra el drawer.
- Navegación por un `switch` sobre `ShellViewModel.active` (`Section`: `home`, `metrics`, `terminal`, `notes`, `notices`, `settings`), sin rutas con nombre.

## 2. Tema y colores

Tokens claro/oscuro (`AppTokens`), igual que en v1: `bg`, `surface`, `ink`, `muted`, `muted2`, `border`, `line`, `borderStrong`, `field`, `off`, `segOn`, además de `greenText` para el estado «Conectado» y las constantes `kRed` (`#B42318`) y `kGreen` (`#1F9D55`).

**Color de acento:** 6 opciones (`kAccentColors`), elegibles en Ajustes. **En tema oscuro se usa una versión más clara de cada uno** (`kAccentColorsDark`), calculada el 15/10/2026 aclarando solo la luminosidad (mismo tono y saturación) hasta llegar a un contraste de ~4,5:1 contra el fondo oscuro `#111316` (fórmula de contraste WCAG):

| Acento | Claro / original | Oscuro (aclarado) | Contraste logrado |
|---|---|---|---|
| Verde azulado | `#0F6B63` | `#148C81` | 4,52 |
| Azul | `#3346C7` | `#6675D8` | 4,52 |
| Frambuesa | `#B4235A` | `#DA437D` | 4,50 |
| Naranja | `#C2410C` | `#DE4A0E` | 4,51 |
| Violeta | `#6D28D9` | `#9462E3` | 4,53 |
| Grafito | `#3F4652` | `#717E92` | 4,52 |

Antes de este ajuste, el contraste del acento en oscuro rondaba 2:1–3:1 (hasta 1,96 en Grafito).

**Tipografía:** Plus Jakarta Sans para toda la interfaz (`fontFamily` del `ThemeData`). JetBrains Mono se usa en los sitios con `mono: true` de `AppTextField` (el campo de comando de una macro) y en textos sueltos con `fontFamily: 'JetBrainsMono'` (el `$ comando` de los avisos y diálogos, el punto de montaje en Métricas). La terminal real y su vista previa en Ajustes usan la fuente del sistema (ver sección 5).

## 3. Inicio — cuadrícula de macros

Las macros se guardan y se ejecutan en el agente (allí se llaman acciones rápidas); su funcionamiento está en [`../terminal/05-acciones-rapidas.md`](../terminal/05-acciones-rapidas.md).

**Carga:** indicador mientras llega la cuadrícula. Si falla, el motivo y «Reintentar». Sin macros, el texto «Pulsa «+» para guardar un comando y ejecutarlo en tu PC con un toque». Los cambios se ven al momento; si el agente rechaza uno, se avisa y se recupera lo guardado.

**Modelo:** `Macro { id, label, command, kind: volume|lock|moon|bolt, confirm }`, `Folder { id, name, color, children: [Macro] }`.

**Geometría** (`MacroGrid`): 2 columnas, separación 18 dp, margen lateral 20 dp, margen superior 24 dp. La altura de la zona de la cuadrícula es proporcional al alto disponible (misma proporción que el diseño original, 576/780). El tamaño de cada ficha se calcula a partir del ancho real del móvil. Scroll vertical solo si hay más de 6 elementos. Radio de las fichas: 24.

**Ficha** (`ItemTile`): macro con icono (64, color de acento, grosor 1.6) y nombre centrado (15 sp/600); carpeta con fondo de su color, hasta 4 miniaturas blancas arriba y nombre + «N macros» en blanco.

**Gestos** (implementados con `Listener` + posiciones absolutas, sin librería de arrastre):

| Gesto | Umbral / resultado |
|---|---|
| Mantener pulsado | 420 ms levanta el elemento (si antes se mueve más de 8 px, se interpreta como scroll) |
| Soltar sobre otro hueco | Reordena con animación de 220 ms |
| Soltar una macro sobre el centro de otra (±52 dp) | Crea una carpeta «Carpeta» con las dos («Carpeta 2»… si el nombre ya existe) |
| Soltar una macro sobre una carpeta | La añade a la carpeta |
| Mantener 1500 ms en total sin mover (1080 ms tras el levantamiento) | Cancela el arrastre y abre la ficha de la macro, o la edición de la carpeta (nombre + 6 colores) |
| Arrastrar a la papelera (radio 52 dp, centrada abajo) | Elimina el elemento; con una carpeta **que tiene macros**, antes pregunta «¿Qué hacer con «nombre»?» (mover los macros a Sin grupo / cancelar / borrar carpeta y contenido). Una carpeta vacía se borra directamente |
| Cerca del borde superior/inferior de la cuadrícula (50 px) | Autoscroll |

**Botón «+»:** circular, 60 dp, 20 dp del borde derecho, 28 dp del fondo (más el margen inferior del sistema). Oculto mientras se arrastra. Con 40 elementos o más, muestra el aviso «No caben más botones» (2,8 s) en vez de abrir el diálogo.

**Diálogo «Nueva macro»:**
- Nombre: obligatorio, **máximo 50 caracteres**, y **no puede coincidir** (sin distinguir mayúsculas) con el nombre de otra macro o carpeta ya existente en el nivel superior de la cuadrícula. Mensaje de error bajo el campo.
- Comando: monoespaciado, sin autocorrección. Si parece que apaga o reinicia el PC, debajo aparece un aviso.
- **Icono:** fila de 4 opciones (volumen, candado, luna, rayo — las mismas que usan las macros), con la seleccionada resaltada; por defecto, rayo.
- Interruptor «Pedir confirmación».
- «Crear» deshabilitado hasta que nombre, comando e icono sean válidos.

**Ejecución:** vibración ligera (`HapticFeedback.lightImpact`) y aviso inferior oscuro (2,8 s). Medio segundo después de lanzarla:

| Cómo va la macro | Qué hace la app |
|---|---|
| Ha terminado bien y ha escrito algo | Se queda en Inicio y abre una hoja con el nombre, «Correcta», la duración y la salida |
| Ha terminado bien sin escribir nada | Avisa: «nombre» ha terminado |
| Sigue en marcha | Abre su terminal; al terminar bien, la terminal se cierra y sale la misma hoja |
| Ha fallado | Abre su terminal, con el error a la vista |

Si la macro pide confirmación, o su comando parece apagar o reiniciar el PC, antes se muestra el diálogo «¿Ejecutar «nombre»?» con el comando y, en el segundo caso, el aviso de que no se podrá encender desde el móvil.

**Carpeta:** tocarla abre un diálogo con sus macros en cuadrícula de 2 columnas, que se ejecutan igual al tocarlas; mantener pulsada una abre su ficha.

**Ficha** («Editar macro», pantalla completa): los mismos campos que al crearla, «Ver historial», «Eliminar» (con confirmación; borra también su historial) y «Guardar». Al salir sin guardar se descartan los cambios.

**Historial:** el de todas las macros se abre con el icono de Inicio, y el de una, desde su ficha. Cada tarjeta muestra el nombre, el estado (En curso, Correcta, Error, Cancelada o Interrumpida), el comando y la fecha. Al tocarla se ven el código de error, el inicio, el fin y la salida, y se puede borrar. «Vaciar historial» pide confirmación.

**Salida de un comando:** fondo de terminal, seleccionable y sin partir las líneas, que se desplazan a los lados. Si es larga, avisa de que solo se guarda el final.

## 4. Métricas

Lista con scroll (`ListView`, padding 16/16/16/32+margen inferior del sistema) con 4 tarjetas, separadas 16 dp:

1. **Uso de CPU** — 0–100 %.
2. **Temperatura de CPU** — escala 30–100 °C u 86–212 °F según el ajuste. **Si el agente no encuentra sensor** (`cpu_temp_c: null`), la tarjeta se sustituye por un aviso: «No se ha podido mostrar la temperatura».
3. **Uso de RAM** — «usado / total», en GB o GiB según el ajuste.
4. **Uso de disco** (`DiskCard`): barra de progreso, usado/libre y %, con chip de partición (mantener pulsado el chip o la tarjeta 1 s —la tarjeta se encoge a 0,97 con borde de acento— abre el menú de particiones, superpuesto con `OverlayPortal`).

**Tarjeta** (`MetricSurface`): radio 20, borde 1 dp `border`, padding 16. El gráfico de área (`AreaChart`) lo dibuja un `CustomPainter` propio: 110 dp de alto, 3 líneas guía al 25/50/75 % y una línea base, sin librería de gráficos. Pie con «Hace 60 s · escala · Ahora». Actualización cada 1 s (`MetricsViewModel.watch()`).

**Datos:** en modo local, `HttpMetricsRepository` pide `GET https://<dirección>/metrics` al agente, con la huella del certificado fijada y el token de sesión como `Bearer`; en modo iroh, `IrohMetricsRepository` envía la misma petición, también con el token, por un túnel iroh (ver `doc/iroh/`). Un `401` del agente no se muestra como fallo de conexión: sin sesión (`no_autenticado`) o con la sesión caducada (`sesion_caducada`) vuelve a la bienvenida, cada caso con su popup y, si el agente avisa de que ya no está emparejado (`desemparejado`), se olvida además la dirección, la huella y el identificador iroh. `ConnectionModeMetricsRepository` elige uno u otro según el modo de conexión de Ajustes, y lo reevalúa en cada llamada (ver sección 8). Las particiones (`DiskCard`) se leen al entrar en Métricas (`loadInfo()`), no en cada segundo junto con las gráficas: si cambian con la pantalla abierta, no se reflejan hasta volver a entrar (simplificación asumida, no un error).

**Estados de la pantalla.** Mientras llegan los primeros datos, muestra un indicador con **«Conectando con el agente…»**. Si el agente no responde (tras 3 s de espera, o con cualquier otro fallo de conexión) y todavía no había datos, la pantalla muestra un aviso centrado, **«No se puede conectar con el agente»**, más el detalle del error y un botón **«Reintentar»** (`MetricsViewModel.retry()`); además, la carga se reintenta sola cada segundo. Si la conexión se pierde con los datos ya cargados, las tarjetas conservan los últimos valores y encima aparece el aviso **«Conexión perdida. Reintentando…»** con el detalle del error; no lleva botón, porque el sondeo sigue pidiendo una muestra cada segundo, y el aviso desaparece solo cuando vuelve a llegar una. Si el agente responde sin ninguna partición, la tarjeta de disco se sustituye por **«El agente no ha encontrado ninguna partición»** y el resto de tarjetas se muestra con normalidad. El sondeo se pausa al salir de la pantalla de Métricas o al pasar la app a segundo plano (`AppLifecycleListener`), y se reanuda al volver, para no seguir pidiendo datos al agente sin necesidad.

## 5. Terminal

**Dos niveles de estado.** `TerminalTabsViewModel` gestiona la lista de pestañas (cada una, un `TerminalViewModel` independiente con su propio `Terminal` de `xterm.dart`, enganchado a una sesión del agente); cada `TerminalViewModel` tiene su ciclo de vida (`TerminalSessionState`: `opening`, `ready`, `reconnecting`, `closed`). Los detalles del enganche están en [`xterm-dart.md`](xterm-dart.md).

**Al entrar en la sección** se piden al agente las terminales que siguen abiertas («Buscando terminales abiertas…») y cada una se recupera como una pestaña. Si el agente no responde no se avisa: al tocar para abrir una terminal se vuelve a intentar, y solo se crea una nueva si no había ninguna.

**Sin pestañas** (lista vacía): pantalla completa con el aviso **«Toca para abrir una terminal en tu PC»**, centrado, sin barra de pestañas. Dispara la creación de la primera pestaña el primer toque sobre esa zona, o la primera tecla que no sea un modificador solo (CTRL, ALT, SHIFT, META).

**Con una o más pestañas:** barra de pestañas (`TerminalTabsBar`, 44 dp de alto, fondo `#15171A`, borde inferior `#2B2F34`, mismo lenguaje visual que `ExtraKeysBar`) encima de la terminal activa:
- Cada pestaña es un chip con su título y un icono «×» para cerrarla; la activa se resalta con fondo `#0D0F12`.
- **Título:** «Terminal 1», «Terminal 2»… (según su posición: al cerrar una, las siguientes se renumeran; no renombrable en esta versión). La terminal de una macro lleva el nombre de la macro y, al terminar, avisa.
- Botón **«+»** al final de la barra: crea una pestaña nueva y **la deja creándose de inmediato** (sin pasar por su propio aviso «Toca para…»: pulsar «+» ya es la acción explícita de abrir una terminal).
- **Cerrar una pestaña (×) pide confirmación** («¿Cerrar esta pestaña?» / Cancelar / Cerrar) — se cierra igual tanto si hay algo en marcha como si no, porque la app no sabe si hay un proceso en primer plano. Si el agente no confirma el cierre, la pestaña se queda y avisa («No se pudo cerrar la terminal»), para no dejar en el PC una sesión olvidada.
- **Escribir `exit` o Ctrl+D con la línea vacía, o cerrar su ventana en el PC, cierra esa pestaña sola, sin confirmación** (ya es una acción explícita del usuario, a diferencia de tocar «×»).
- **Límite: 6 pestañas.** Al llegar al límite, «+» muestra el aviso «No caben más pestañas» (4 s). El agente tiene el mismo límite.
- Cerrar la última pestaña (por «×» o por `exit`) vuelve a la pantalla sin pestañas.
- **Cambiar de pestaña no corta nada:** todas siguen su curso en el PC, estén o no en pantalla; no hay indicador de actividad en segundo plano en esta versión.
- **Cerrar la app, perder la red o cerrar la sesión de usuario no cierra las terminales:** siguen en el PC y se recuperan al volver.
- **Si no se puede crear una terminal** (sin conexión, sin tmux en el PC, agente antiguo), la pestaña se quita y se avisa del motivo durante 4 s.

**Dentro de cada pestaña:**
- **`opening`:** la terminal ya está montada y enfocada por debajo (para no perder lo que se teclee, que se guarda en cola y se envía en orden al quedar lista), pero se superpone un indicador con el texto **«Abriendo terminal…»**.
- **`ready`:** `xterm.dart` (`TerminalView`) sobre el `Terminal` del `TerminalViewModel`, con hasta 10 000 líneas de historial.
- **`reconnecting`:** se conserva la última pantalla con el aviso **«Reconectando…»**. Lo que se teclee mientras tanto se descarta.
- **Fuente: la del sistema** (decisión del 15/10/2026). No se pasa `fontFamily`, así que se usa el valor por defecto del paquete, `'monospace'`, que en Android resuelve a la fuente del dispositivo. Se descartan tanto JetBrains Mono como una Nerd Font.
  - **Conflicto con el espejo de la sesión:** la ventana del PC y la app muestran el mismo contenido, pero no el mismo aspecto — la ventana del PC usa la fuente que tenga el usuario ahí (posiblemente una Nerd Font, con iconos de prompts como Starship), y la app la fuente del sistema Android. Discrepancia visual aceptada, documentada en `xterm-dart.md`.
- **Cursor sin parpadeo** (decisión del 15/10/2026: se descarta implementarlo).
- Fila de teclas extra (`ExtraKeysBar`, 44 dp de alto, solo visible con el teclado abierto en `ready`): ESC, TAB, CTRL y ALT (se quedan pulsadas y afectan a la siguiente tecla: CTRL+letra manda el código de control, ALT antepone `ESC`), `-`, `/`, ↑/↓ (historial) y ocultar teclado.
- Tamaño de fuente configurable en Ajustes (10–22, por defecto 13).
- **Disparador por tecla física:** solo abre la sesión, sin reconstruir qué carácter era (un `KeyEvent` crudo no equivale de forma fiable a texto de IME); en un móvil sin teclado físico el toque es el disparador real. No verificado en un móvil si el teclado en pantalla pierde pulsaciones durante `opening`.

## 6. Notas

Las guarda el agente ([`../agente/notas.md`](../agente/notas.md)). Se piden al entrar en la sección, al deslizar hacia abajo (también con la lista vacía) y tras cada cambio. El diseño original está en [`historico/ui-v2/design.md`](historico/ui-v2/design.md).

- Lista con búsqueda (debounce 300 ms) y tarjetas de texto **seleccionable** (`SelectableText.rich`, 13 sp) con los enlaces detectados en cualquier parte del contenido, pulsables y subrayados en color de acento.
- El tipo de nota (texto/enlace) lo calcula el agente, no la app; el modelo `Note` del cliente ni siquiera tiene ese campo.
- Pie de cada tarjeta: origen + fecha relativa, y dos iconos (copiar, siempre con el aviso «Copiado»; editar).
- Formulario de un único campo (`surface`, 16 sp, mínimo 6 líneas), sin selector de tipo y con un máximo de 10 000 caracteres; «Eliminar» solo al editar, con confirmación.
- Si no se pueden cargar, el motivo y «Reintentar», no «Aún no hay notas». Si falla el guardado, el formulario sigue abierto con lo escrito y el motivo.
- Si la sesión ya no vale, se vuelve a la bienvenida, también con el formulario abierto; en ese caso lo escrito se pierde.
- Si el PC guarda la nota pero su respuesta no llega a tiempo, al reintentar queda duplicada.

### Compartir desde otra app

Sysmote aparece en el menú «Compartir» de Android para textos y enlaces. Abre «Nueva nota» con el texto puesto, encima de lo que hubiera en la app.

- **Guardar** es siempre a mano. Después se ve la sección Notas, salvo que hubiera otra pantalla abierta: entonces se vuelve a ella, para no perder lo que se estuviera escribiendo.
- **Cerrar sin guardar** descarta el texto.
- **Sin sesión**, o si se pierde al guardar, la nota se abre tras el login con el texto que se compartió. Solo se conserva en memoria.
- **Más de 10 000 caracteres:** lo avisa y no deja guardar; no recorta el texto.
- **Sin texto** (una imagen o un archivo): si alguna app lo ofrece igualmente, avisa con «Sysmote solo admite texto y enlaces».

## 6 bis. Avisos

Historial de los avisos que guarda el agente ([`../agente/notificaciones.md`](../agente/notificaciones.md)). Se pide al entrar en la sección, al deslizar hacia abajo y, con «Recibir avisos» activado, cada vez que llega uno.

- **Buscador** (espera 300 ms, busca en el título y en el mensaje) y **filtros** que se combinan: el origen (Todos, PC, Reglas o Macros) y «Sin leer», que se activa y se desactiva al tocarlo. En una pantalla estrecha la fila de filtros se desplaza.
- **Tarjeta:** título, dos líneas del mensaje, origen y fecha relativa. Los que están sin leer llevan el título en negrita y un punto de color de acento.
- **Al tocar un aviso** se marca como leído y se abre una hoja inferior con el mensaje completo, seleccionable, la fecha exacta y los botones «Borrar» y «Dejar sin leer».
- **Papelera**, junto al buscador: borra todos los avisos del PC, también los que ocultan los filtros. Pide confirmación.
- Si falla, el motivo y «Reintentar». El agente devuelve como mucho los 200 últimos.

### Reglas de alerta

Se abren con el icono de la derecha en Avisos. Las guarda y las comprueba el agente ([`../agente/notificaciones.md`](../agente/notificaciones.md)); la app solo las crea, edita y borra.

- **Lista:** cada tarjeta tiene el nombre, la condición («CPU a más de 90 % durante 2 min»), cada cuánto puede avisar y un interruptor que la activa o desactiva al momento. Tocarla abre el formulario; «+» crea una nueva.
- **Formulario:** nombre, métrica (CPU, RAM, Temperatura o Disco), partición (solo en las de disco, con las que tiene montadas el PC), a más o a menos de, límite, minutos seguidos antes de avisar y minutos entre avisos. Admite decimales con coma o punto. Una regla nueva empieza activa y propone un límite de 90, 2 minutos seguidos y 10 entre avisos.
- «Guardar» solo se activa con valores que el agente admite; debajo de cada campo se dice el rango. La temperatura se escribe en la unidad de Ajustes y se guarda en °C.
- «Eliminar» pide confirmación. Los avisos que ya creó la regla se conservan.
- Si el PC no responde al guardar, el formulario sigue abierto con el motivo y lo escrito no se pierde.

## 7. Ajustes

Lista de grupos (`SettingsGroup`, radio 20, cabecera 13 sp `muted`), cada fila con mínimo 60 dp de alto:

| Grupo | Control | Rango / opciones |
|---|---|---|
| Unidades | Temperatura | Segmentado °C / °F |
| Unidades | Almacenamiento | Segmentado GB / GiB |
| Terminal | Tamaño de fuente | Stepper 10–22, con vista previa (misma fuente que la terminal real) |
| Terminal | Ventana en el PC | Interruptor, desactivado por defecto: cada terminal nueva abre también una ventana en el escritorio |
| Avisos | Recibir avisos | Interruptor, desactivado por defecto: mantiene la conexión con el PC en segundo plano ([`segundo-plano.md`](segundo-plano.md)). Al activarlo pide los permisos; sin el de notificaciones no se activa y lo explica |
| Avisos | Falta un permiso (solo si falta) | Botón «Permitir» |
| Avisos | Si dejan de llegar (con los avisos activados) | Botón «Ver ayuda»: pasos según la marca del móvil |
| Macros | Notificar al terminar | Interruptor, desactivado por defecto: el PC guarda un aviso al acabar cada macro lanzada desde la app. Para que llegue como notificación hace falta «Recibir avisos» |
| Apariencia | Tema | Segmentado Claro / Oscuro |
| Apariencia | Color de acento | Botón que abre una hoja inferior con los 6 colores |
| Dispositivo | Modo de conexión | Segmentado Local / iroh (`ConnectionFields`) |
| Dispositivo | Dirección del agente (modo Local) | Campo de texto monoespaciado + botón «Guardar»; valida el formato `host:puerto` |
| Dispositivo | Huella del certificado (modo Local) | Campo de texto monoespaciado; valida que sean 64 caracteres hexadecimales |
| Dispositivo | Identificador (modo iroh) | Campo de texto monoespaciado + botón «Guardar»; valida que sean 64 caracteres hexadecimales |
| Dispositivo | Cerrar sesión | Botón, solo visible con una sesión abierta |
| Dispositivo | Desemparejar | Botón; pide confirmación y borra dirección, huella e identificador iroh además de la sesión |

Controles compartidos: `AppSwitch` (pista 50×30 en área táctil 56×44), `AppSegmented`, `AppStepper` (botones 44×44).

**Conexión con el PC** (`ConnectionFields`, grupo Dispositivo, encima de Cerrar sesión/Desemparejar): selector Local/iroh con `AppSegmented` (no un desplegable nativo, para no introducir un componente que no se usa en ningún otro sitio). En Local, dos campos: la dirección `host:puerto` (por defecto `127.0.0.1:8443`) y la huella del certificado (64 caracteres hexadecimales, que si se escribe a mano se compara a ojo con la que muestra la TUI); en iroh, un único campo con el identificador del agente, que usa `IrohMetricsRepository` para conectar (ver `doc/iroh/`). «Buscar en la red», solo en Local, busca durante 4 segundos los PC que se anuncian y rellena la dirección; si hay varios, deja elegir, y si no hay ninguno lo dice. No guarda nada ni toca la huella. Un «Guardar» por modo valida y guarda sus campos a la vez en `SettingsRepository`, junto con el modo activo. Cambiar la dirección, la huella, el identificador o el modo se aplica en caliente: los repositorios de métricas los leen en cada petición, sin reiniciar la app (si el identificador cambia con una conexión iroh abierta, el repositorio la cierra y abre otra).

**Persistencia:** los ajustes se guardan localmente (`shared_preferences`) y se recuperan al reabrir la app. Mientras se cargan, la app muestra una pantalla de carga: `CircularProgressIndicator` (color de acento) y el texto «Sysmote» (`t.muted2`), centrados sobre `t.bg` — sin logo, porque el proyecto no tiene ningún asset de imagen declarado.

## 7 bis. Login (fase 3)

`LoginView` (`features/auth/`), guiada por el estado de `AuthViewModel` (`AuthStage`). Sin sesión se ve la bienvenida (§7 bis.1) y desde ella se abren los formularios y pantallas siguientes:

- **Bienvenida** (§7 bis.1): «Sysmote» y los botones para escanear el QR, conectar con el agente, iniciar sesión o registrar la cuenta; también avisa, sin botón de reintentar, de por qué no responde el PC.
- **Registro** (sin cuenta y registro abierto; se abre con «Registrar cuenta»): formulario «Crear la cuenta» con código de registro (sin guiones o con ellos, en mayúsculas o minúsculas), usuario y contraseña. Si falta el código, el usuario o la contraseña, avisa de lo que falta. Cada error del contrato tiene su mensaje: código no válido, código caducado («Pulsa N en la ventana del QR de la TUI para generar otro») y contraseña débil con sus motivos (mínimo 5 caracteres, un número y una mayúscula). Si se llega escaneando el QR, solo pide usuario y contraseña: el código va por dentro y no se muestra. Si ese código ha caducado o ya se usó, pide generar otro QR y volver a escanearlo. Si el agente responde `registro_cerrado` al enviarlo (otro móvil se adelantó), vuelve a la bienvenida con el popup de «ya tiene una cuenta».
- **Login** (con cuenta; se abre con «Iniciar sesión»): formulario con usuario y contraseña (oculta). Si falta el usuario o la contraseña, avisa de lo que falta en lugar de no hacer nada. Si `sesion_activa` es `true`, un aviso encima del formulario explica que hará falta confirmar en la TUI.
- **Nombre del dispositivo:** no se pide. En el registro y en el login, la app envía el fabricante y el modelo del móvil (`Móvil Android` si no puede leerlos), que la TUI usa para decir qué móvil está conectado o quiere entrar.
- **Bloqueado** (`429 demasiados_intentos`): aviso con la cuenta atrás en segundos (`espera_s`) devuelta por el agente; el botón «Entrar» se deshabilita hasta que llega a cero.
- **Esperando confirmación** (`202` del login, ya había una sesión activa): mensaje con el dispositivo que la tiene abierta, cuenta atrás de 5 minutos y botón «Cancelar»; sondea `GET /login/solicitud/{id}` cada 2 s hasta que se aprueba, se rechaza o caduca. «Cancelar» y volver atrás retiran también la pregunta de la TUI.
- Con sesión, la vista no se muestra: `app.dart` pasa a `ShellView`, y vuelve a la bienvenida si se pierde la sesión.
- **«Conectar con el agente»** (solo sin emparejar): abre en una hoja inferior los mismos campos de dirección, huella e identificador iroh de Ajustes, porque Ajustes queda dentro de la app y sin esta salida no se podría emparejar. Al cerrarla se vuelve a comprobar el agente.

### Si el PC cambia de dirección

En modo local y con un PC emparejado, si la conexión falla (sin respuesta, sin conexión o con otra huella), la app busca el PC en la red local. Guarda la dirección nueva solo si allí responde el certificado de la huella guardada; la sesión sigue abierta.

- **Cuándo:** al abrir la app, en la bienvenida y con la comprobación de la sesión de cada 10 segundos. Como mucho una búsqueda cada 30 segundos.
- **Qué se ve:** en la bienvenida, el indicador de comprobación; con la sesión abierta, «Desconectado» hasta que lo encuentra.
- **Si no lo encuentra:** no cambia nada y se muestra el aviso de siempre.

### Escanear el QR

«Escanear QR» está siempre en la bienvenida, y en Ajustes debajo de «Conexión con el PC». Abre `ScanView` (`features/pairing/`), con la cámara y un texto de ayuda.

- **Cámara:** el permiso se pide al abrir el escáner. La cámara se suelta al cerrarlo y con la app en segundo plano. Sin permiso o sin cámara, lo explica y se pueden escribir los datos a mano.
- **Qué acepta:** solo el QR de la TUI, con todos sus datos bien formados ([contrato §6](../agente/contrato-api-fase3.md)). Con cualquier otro avisa y sigue leyendo.
- **Después:** guarda toda la conexión a la vez, prueba la red local y, si no responde, iroh. Según el agente, abre el registro, sin pedir el código, o el login. Si no responde por ningún lado, queda en modo local y dice por qué.
- **Si ya hay un PC emparejado o una sesión**, pide confirmación antes de tocar nada:
  - **Mismo PC** (coinciden la huella y el identificador iroh): «¿Actualizar la conexión?». Conserva la sesión.
  - **Otro PC:** «¿Cambiar de PC?». Cierra la sesión en el anterior y borra el token y el último aviso recibido antes de guardar la conexión nueva, para no mandar el token a otro equipo.
- **Código de registro:** solo está en memoria; no se guarda en el móvil.
- **Límite:** el modo solo se elige al escanear. Si se emparejó por red local, fuera de casa hay que cambiar a iroh en Ajustes (automático en la fase 9).

Construida con el mismo sistema visual que el resto de la app (`AppTextField`, con un `obscureText` nuevo para la contraseña; `AppButton`; tokens). El token se guarda con `TokenStorage` (Android Keystore vía `flutter_secure_storage`), se mantiene en memoria para las peticiones y se borra al cerrar sesión, desemparejar o si el agente devuelve `401`, y nunca por un fallo de red. Cerrar sesión y desemparejar también olvidan lo local aunque el PC esté apagado o ya no reconozca el token.

### 7 bis.1 Pantalla de bienvenida (diseño aprobado el 19/11/2026, implementada el 27/11/2026)

Sustituye a la pantalla de «agente inalcanzable» y al botón «Conexión con el PC» de los formularios.

Un solo diseño, con el nombre «Sysmote» centrado arriba (sin logo por ahora) y los botones abajo. Cuáles se ven depende de si la app ya está emparejada:

| Estado | Botones |
|---|---|
| **Sin emparejar** (primer inicio) | «Escanear QR», el principal, y «Conectar con el agente», que abre la hoja de conexión (dirección, huella e identificador iroh). Sin mensajes de error al arrancar: el aviso de abajo solo sale tras escanear o guardar la hoja de conexión |
| **Emparejada** | «Iniciar sesión», «Registrar cuenta» y «Escanear QR», siempre los tres |

**Cuándo está emparejada:** la app guarda una marca la primera vez que el agente responde bien. La marca se borra si se cambia la dirección, la huella o el identificador iroh, o al desemparejar. Tras guardar la hoja de conexión, la app comprueba el agente; si responde, marca y muestra «Iniciar sesión» y «Registrar cuenta»; si no, sigue en «Conectar con el agente» con el aviso de abajo.

**Qué hace cada botón.** La app consulta antes el estado del agente (`/estado`):

| Estado del agente | «Registrar cuenta» | «Iniciar sesión» |
|---|---|---|
| Con cuenta | Popup: «Este agente ya tiene una cuenta. Inicia sesión.» | Abre el formulario |
| Sin cuenta y registro abierto | Abre el formulario | Popup: «El agente aún no tiene cuenta. Regístrala.» |
| Sin cuenta y registro cerrado | Popup: «El registro está cerrado. Ábrelo desde la TUI del PC.» | El mismo popup |

Si el agente responde `registro_cerrado` al enviar el formulario de registro (otro móvil se adelantó), aparece también el popup de «ya tiene una cuenta».

**Si el PC no responde,** aparece bajo los botones un aviso pequeño en gris, **sin botón de reintentar**, con la causa:

| Causa | Mensaje |
|---|---|
| Sin respuesta a tiempo | «El PC no responde. ¿Está encendido y en la misma red?» |
| No se pudo abrir la conexión | «No se puede llegar al PC. Revisa la dirección.» |
| La huella del certificado no coincide | «La huella no coincide con la de este PC.» |
| Identificador iroh no válido | «El identificador del PC no es válido.» |
| Respuesta inesperada o código HTTP | «El agente respondió algo inesperado.» |

La app vuelve a comprobar el agente al pulsar «Iniciar sesión» o «Registrar cuenta» y cada vez que vuelve a primer plano (solo desde la bienvenida y con la app emparejada). Un token guardado no se borra por un fallo de red.

La comprobación empieza por el token guardado: si el agente lo acepta, la app entra directamente, sin pasar por la bienvenida. Mientras se comprueba, los botones se deshabilitan y en el sitio del aviso aparece un indicador pequeño. Los popups son el diálogo nativo de Android (`AlertDialog`) con el mensaje y el botón «Aceptar».

**Formularios** de login y registro: sin «Conexión con el PC»; tienen un botón «Volver» a la bienvenida, y el gesto atrás del sistema hace lo mismo. Para cambiar de PC se usa Ajustes o desemparejar.

**Sesión caducada:** el token dura 7 días desde el login. Al caducar, el agente devuelve `401 sesion_caducada` (un token desconocido o mal formado sigue dando `no_autenticado`), la app borra el token y muestra la bienvenida con un popup (diálogo nativo con «Aceptar»): «Tu sesión ha caducado. Inicia sesión de nuevo.»

**Sesión no válida:** si el agente responde `401 no_autenticado` a una petición con token (se revocó desde la TUI, se cerró la sesión en el PC o el token ya no vale), la app borra el token y muestra la bienvenida con el popup «Tu sesión ya no es válida. Inicia sesión de nuevo.». Lo comprueba sola cada 10 segundos con la app abierta y al volver a ella; sin conexión no cierra la sesión, solo cambia el indicador del menú a «Desconectado». Cada popup sale una sola vez, tanto al arrancar con el token guardado como en mitad de la sesión. No sale sin token guardado, con `desemparejado` (que olvida el equipo y vuelve al estado inicial) ni con un login fallido (`credenciales_invalidas` es otro error, y se muestra en el formulario).

## 8. Repositorios reales

Ninguna pantalla usa ya datos simulados. Las implementaciones `Fake...` viven en `test/fakes/` y solo las usan los tests.

- `NotesRepository`: `AgentNotesRepository`, sobre el mismo `AgentApi`. Probado en el emulador contra un agente aislado, por HTTPS y por iroh, y en un Xiaomi Redmi 13C, por iroh y en modo Local por USB (30/12/2026).
- `RuleRepository`: `AgentRuleRepository`, sobre el mismo `AgentApi`. Probado contra el agente real en el emulador y en un Xiaomi Redmi 13C, por iroh con datos móviles (30/12/2026).
- `NoticeRepository`: `AgentNoticeRepository`, sobre el mismo `AgentApi`. Probado contra el agente real en el emulador y en un Xiaomi Redmi 13C, por iroh con datos móviles (30/12/2026).
- `MacroRepository`: `AgentMacroRepository`, sobre el mismo `AgentApi` que la terminal. Probado contra el agente real en un Xiaomi Redmi 13C, por red local y por iroh con datos móviles (24/12/2026).
- `TerminalRepository`: `AgentTerminalRepository`, sobre un `AgentApi` (`HttpAgentApi` o `IrohAgentApi`, según el modo de Ajustes). Los dos usan el cliente HTTP y el WebSocket de Dart; por iroh, sobre un *stream* de la conexión compartida. Probado el 23/12/2026 contra el agente real en un Xiaomi Redmi 13C, por red local y por iroh con datos móviles: `vim`, un comando largo que sigue tras cerrar la app, el corte de red y la ventana en el PC.
- `AuthRepository`: `HttpAuthRepository` (HTTPS con la huella del certificado fijada: el cliente no trae ninguna CA y solo acepta el certificado cuyo SHA-256 coincide con la huella guardada) e `IrohAuthRepository` (HTTP crudo por el túnel, sin TLS propio, con el identificador iroh como garantía), elegidos por `ConnectionModeAuthRepository` según el modo de Ajustes; Autenticación, Métricas, Terminal y Macros comparten una única conexión iroh. Probados contra un cliente HTTP simulado y una conexión iroh falsa, y por HTTPS contra el agente real de `feature/agent` (registro, login con sesión activa y su aprobación, `401`, desemparejar y bloqueo por intentos), y en el móvil por red local y por iroh con datos móviles (19/11/2026). `FakeAuthRepository` queda para los tests.
- `SettingsRepository`: `SharedPreferencesSettingsRepository` (persistencia local con `shared_preferences`), además de `InMemorySettingsRepository` para los tests.
- `MetricsRepository`: `HttpMetricsRepository` (nuevo) pide `GET https://<dirección>/metrics` (ahora con huella fijada y token) al agente real (`feature/agent`, commit `8cf02c2`) y traduce su JSON (`cpu_percent`, `cpu_temp_c`, `ram_used_gb`, `ram_total_gb`, `partitions`) a los modelos de la app. `main.dart` lo envuelve, junto con `IrohMetricsRepository`, en `ConnectionModeMetricsRepository`, que usa uno u otro según el modo de Ajustes. Probado contra un cliente HTTP simulado (`http/testing.dart`) y, ya cerrada la fase 1, por USB con `adb reverse` contra el agente real y con el APK release.

## 9. Pendientes conocidos

Lista completa y actualizada en [`../documentos-generales-del-proyecto/04-plan-de-fases.md`](../documentos-generales-del-proyecto/04-plan-de-fases.md), sección «Pendientes de cada fase» (dentro de «Sueltas y cierres»). El más relevante para esta interfaz:

- Terminal: comprobar en el móvil que el teclado en pantalla no pierde pulsaciones durante el retraso de creación de la sesión (intentado el 19/10/2026, sin acceso visual al emulador en esa sesión).
- Conexión por USB con `adb reverse`: probada en la fase 1 y obsoleta desde el 19/11/2026. Ese día se probaron en un Xiaomi Redmi 13C (Android 15) el registro, el login y las métricas por red local (HTTPS con la huella fijada) y el login completo por iroh con datos móviles.
