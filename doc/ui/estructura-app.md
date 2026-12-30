# Estructura de la app Flutter

Documento de la organización de carpetas de `App-movil/lib/` y de cómo encajan las piezas. Arquitectura: **MVVM + provider** (ver `01-memoria-tecnica.md` §4.2). Árbol verificado leyendo `App-movil/lib/` el 30/12/2026.

La interfaz sigue [`interfaz-app.md`](interfaz-app.md), que refleja el código real de cada pantalla. `historico/ui-v1` y `historico/ui-v2` se conservan como historial (el prototipo inicial y la primera especificación de Notas).

## Árbol de carpetas

```
lib/
  main.dart                      arranque: crea los repositorios reales y llama a runApp
  app_providers.dart             lista única de providers y ViewModels (buildProviders)
  app.dart                       MaterialApp y tema; pantalla de carga mientras cargan los ajustes, ShellView con sesión y LoginView (la bienvenida y los formularios) sin ella
  core/                          lo que usan todas las pantallas
    format.dart                  números con coma decimal, fechas y duraciones
    open_link.dart                abrir un enlace en el navegador
    theme/
      app_tokens.dart            colores claro/oscuro, paleta de acentos, constantes con nombre
      app_theme.dart             ThemeData + tokens
    widgets/
      app_button.dart            botón relleno o con borde
      app_fab.dart               botón flotante circular
      app_icon.dart              iconos SVG del diseño
      app_search_field.dart      buscador de las listas
      app_segmented.dart         control segmentado
      app_stepper.dart           botones - / valor / +
      app_switch.dart            interruptor 50x30 (área táctil 56x44)
      app_text_field.dart        campo de texto de una o varias líneas
      app_toast.dart             aviso inferior, de hasta dos líneas (con subtítulo opcional)
      app_top_bar.dart           barra superior de las pantallas: título, un botón a la izquierda y otro opcional a la derecha
      confirm_card.dart          diálogo de confirmación único (showConfirmCard)
      field_label.dart           etiqueta + control, para formularios
      partition_option.dart      partición con su uso, para elegirla en una lista
      modal_card.dart            diálogo centrado y hoja inferior, con scrim
  data/                          de dónde salen los datos
    models/                      home_item, macro_run, metrics, note, note_links, notice, alert_rule, brand_help (pasos de cada fabricante), pairing_data (lectura y validación del QR), settings, auth (enums, constantes y los tipos del contrato de login)
    repositories/                interfaces abstractas, incluidas AuthRepository y TokenStorage; agent_exceptions.dart: errores comunes del agente (inalcanzable, con su causa, y sesión perdida o caducada)
    device_name.dart             nombre del dispositivo que se envía al iniciar sesión o registrar la cuenta (fabricante y modelo del móvil)
    agent_metrics_repository.dart  parte común de los repositorios de métricas del agente (parseo del JSON, loadInfo, loadHistory, watch)
    agent_auth_repository.dart   parte común de los repositorios de autenticación (traduce las respuestas y errores del contrato de la fase 3)
    agent_api.dart               peticiones al agente y sus errores, común a la terminal, las macros, los avisos, las reglas y las notas
    agent_terminal_repository.dart  sesiones de terminal, sobre AgentApi
    agent_macro_repository.dart  macros, carpetas, ejecución e historial, sobre AgentApi
    agent_notice_repository.dart  avisos del PC (WebSocket de eventos e historial), sobre AgentApi
    agent_rule_repository.dart   reglas de alerta, sobre AgentApi
    agent_notes_repository.dart  notas, sobre AgentApi
    connection_mode_metrics_repository.dart  elige entre HTTP e iroh según el modo de conexión de Ajustes
    connection_mode_auth_repository.dart     lo mismo para la autenticación
    http/                        implementación real contra el agente por HTTPS con la huella fijada (HttpAuthRepository, HttpMetricsRepository, HttpAgentApi; pinned_http_client.dart: cliente de huella fijada y envío común con timeout y errores)
    iroh/                        implementación real contra el agente por un túnel iroh (IrohConnection compartida, IrohAuthRepository, IrohMetricsRepository, IrohAgentApi; iroh_socket.dart: un stream de iroh con forma de Socket)
    local/                       implementación real con shared_preferences (ajustes) y flutter_secure_storage (token de sesión), el servicio de Android que recibe avisos (AndroidNoticeService), la búsqueda del PC por mDNS (MdnsAgentFinder) y el texto compartido desde otras apps (AndroidSharedTextSource)
  features/                      una carpeta por sección
    shell/                       AppBar, drawer, estado de sesión, navegación
    home/                        cuadrícula de macros, carpetas y arrastre; ejecutar una macro (run_macro), ficha (macro_detail_view) e historial (run_history_view y su ViewModel)
    metrics/                     tarjetas, gráficos de área, disco y particiones
    terminal/                    pestañas, xterm.dart y fila de teclas extra
    notes/                       lista de notas, búsqueda y formulario; texto compartido pendiente (shared_text_viewmodel)
    notices/                     historial de avisos (notices_view y su ViewModel); NoticeReceiver: recibe los avisos del PC, también en segundo plano; NoticeStatusViewModel: cortes y permisos que faltan; notice_help_view: ayuda por marca (ver segundo-plano.md)
    rules/                       reglas de alerta: lista (rules_view), formulario (rule_form_view) y su ViewModel
    pairing/                     escáner del QR (scan_view) y qué se hace con él, con confirmación si ya hay un PC (scan_and_pair); dirección nueva del PC emparejado (agent_locator)
    settings/                    ajustes
    auth/                        AuthViewModel y LoginView (login, fase 3); widgets/: bienvenida (welcome_view), popup de aviso (info_dialog), formularios de registro y login (con «Volver»), espera de confirmación y avisos
test/
  fakes/                         implementaciones en memoria que solo usan los tests
  helpers/                       app_harness.dart: monta la app con repositorios falsos (app, pumpFor, openSection)
  *_test.dart                    un archivo por repositorio, ViewModel o pantalla (ver tests.md)
```

## Las cuatro capas

### core/
Piezas compartidas. Los controles que aparecen en más de una pantalla (interruptor, segmentado, stepper, campos de texto, diálogos, toast) se escriben una sola vez aquí para no duplicar lógica. `app_tokens.dart` también reúne las constantes con nombre que antes vivían sueltas en cada widget (colores de la terminal, fuente monoespaciada, ancho del drawer).

### data/
Todo lo relacionado con los datos.

- `models/`: clases simples que solo guardan datos. `note_links.dart` contiene la detección de enlaces; `settings.dart` tiene los enums de ajustes (`TempUnit`, `StorageUnit`, `ConnectionMode`) y sus conversiones; el valor `SettingsData`, con todos los ajustes tal como se guardan (incluida la marca de emparejada), está con su interfaz en `repositories/settings_repository.dart`; `auth.dart` tiene los tipos del login (`AgentStatus`, `LoginOutcome`, `LoginRequestStatus`, `SessionInfo`), según el contrato de la fase 3.
- `repositories/`: interfaces que dicen qué se puede hacer, sin decir cómo. `agent_exceptions.dart` reúne los errores que comparten métricas y autenticación: `AgentUnavailableException`, con su causa (`AgentUnavailableCause`: sin respuesta a tiempo, sin conexión, huella, identificador iroh no válido o respuesta inesperada) para que la bienvenida diga por qué no responde el PC, y los tres 401 de sesión (`no_autenticado`, `sesion_caducada` y `desemparejado`, con `throwIfSessionError`).
- `http/`, `iroh/` y `local/`: implementaciones reales (agente por HTTPS, agente por iroh, ajustes con `shared_preferences`, token de sesión con `flutter_secure_storage`). Métricas y autenticación tienen una parte común (`agent_metrics_repository.dart`, `agent_auth_repository.dart`) y cada transporte solo implementa cómo enviar la petición; los `connection_mode_*` eligen uno u otro según el ajuste. La terminal, las macros, los avisos, las reglas y las notas tienen un único repositorio cada una, que recibe el `AgentApi` del transporte elegido (`HttpAgentApi` o `IrohAgentApi`, lo decide `main.dart`). En HTTPS, el cliente no trae ninguna CA y solo acepta el certificado cuya huella (SHA-256 del DER) coincide con la guardada en Ajustes; por iroh no hay TLS propio y todos comparten una única `IrohConnection`.
- Los dobles de pruebas viven en `test/fakes/`, no en `lib/`.

### features/
Cada sección sigue el mismo patrón:

| Archivo | Responsabilidad |
|---|---|
| `*_view.dart` | Dibuja la pantalla. |
| `*_viewmodel.dart` | Estado y acciones (`ChangeNotifier`). Habla con los repositorios. |
| `widgets/` | Piezas que solo usa esa sección. |

Hay una excepción a «solo usa esa sección»: Ajustes es transversal. `SettingsViewModel` es estado global (unidades, tema, datos de conexión) que leen Métricas, las reglas de alerta, Terminal y los campos de conexión, y `connection_sheet.dart` y `connection_fields.dart`, de `settings/widgets/`, los comparten Ajustes y el login. Por eso `features/auth/`, `features/metrics/` y `features/rules/` importan de `features/settings/`. Lo demás que usan varias secciones vive en `core/`.

Terminal es la única sección con dos niveles: `TerminalTabsViewModel` gestiona la lista de pestañas, y cada pestaña tiene su propio `TerminalViewModel` (ver `xterm-dart.md`).

### main.dart y app_providers.dart
`app_providers.dart` tiene la única lista de providers y ViewModels de la app (`buildProviders`), para no duplicarla entre `main.dart` y los tests (`test/helpers/app_harness.dart` la reutiliza con repositorios falsos). `main.dart` es el único sitio donde se decide qué implementación real de cada repositorio se usa.

## Qué es un repositorio

Una clase cuyo único trabajo es dar acceso a unos datos. Las pantallas piden lo que necesitan y no saben de dónde sale.

```dart
abstract class NotesRepository { ... }                         // qué se puede hacer

class FakeNotesRepository implements NotesRepository { ... }   // en memoria, para los tests
class AgentNotesRepository implements NotesRepository { ... }  // agente Python
```

`main.dart` decide qué implementación se usa. La app empezó con datos simulados y, desde el 30/12/2026, todos los repositorios son reales.

| Repositorio | Entrega | Implementación en `main.dart` |
|---|---|---|
| `MacroRepository` | cargar la cuadrícula, crear, editar, ordenar y borrar macros y carpetas, ejecutar una macro y consultar o borrar el historial | `AgentMacroRepository`, sobre `HttpAgentApi` o `IrohAgentApi` según el modo |
| `MetricsRepository` | datos de la máquina (RAM total, particiones), 60 muestras iniciales (la actual repetida: el agente no guarda historial) y flujo de muestras, con el token de sesión; lanza `AgentUnavailableException` si el agente no responde y la excepción de sesión si da 401 | `ConnectionModeMetricsRepository`, que usa `HttpMetricsRepository` (modo local) o `IrohMetricsRepository` (modo iroh) |
| `TerminalRepository` | crear, listar y cerrar sesiones del agente, y engancharse a una (`attach`), que devuelve un `TerminalLink` con la salida, las teclas y el tamaño; una sola instancia para todas las pestañas | `AgentTerminalRepository`, sobre `HttpAgentApi` o `IrohAgentApi` según el modo |
| `NotesRepository` | listar (con búsqueda), crear, editar y borrar notas | `AgentNotesRepository`, sobre `HttpAgentApi` o `IrohAgentApi` según el modo |
| `AuthRepository` | estado del agente (`/estado`), registro, login, consultar y cancelar una solicitud de login pendiente, comprobar la sesión, cerrar sesión y desemparejar | `ConnectionModeAuthRepository`, que usa `HttpAuthRepository` (modo local) o `IrohAuthRepository` (modo iroh) |
| `NoticeRepository` | escuchar los avisos del PC a partir de un id; listar el historial con filtros, marcar, borrar y vaciar | `AgentNoticeRepository`, sobre `HttpAgentApi` o `IrohAgentApi` según el modo |
| `RuleRepository` | listar, crear, editar y borrar las reglas de alerta | `AgentRuleRepository`, sobre `HttpAgentApi` o `IrohAgentApi` según el modo |
| `NoticeService` | permisos, servicio en primer plano, cortes, ajustes y notificaciones de Android | `AndroidNoticeService`, por un *platform channel* con la parte Kotlin |
| `TokenStorage` | guardar, leer y borrar el token de sesión | `SecureTokenStorage`, con `flutter_secure_storage` (Android Keystore) |
| `AgentFinder` | buscar en la red local y comprobar si en una dirección está el PC de una huella | `MdnsAgentFinder`, con `bonsoir` y `presentsFingerprint` |
| `SharedTextSource` | recibir el texto compartido desde otras apps | `AndroidSharedTextSource`, con `ShareActivity.kt` y `ShareChannel.kt` |
| `SettingsRepository` | cargar y guardar tema, acento, unidades, tamaño de fuente, conexión y huella del certificado; `load()` devuelve `null` en el primer arranque | `SharedPreferencesSettingsRepository`, con persistencia local |

Los ajustes ya no son solo del móvil: se guardan con `SettingsRepository`, pero los lee un único `SettingsViewModel` compartido (registrado en `app_providers.dart`), no cada pantalla por su cuenta. `ShellViewModel` y los ViewModels que piden datos al agente dependen de `AuthViewModel`, que es quien de verdad sabe si hay sesión.

## Flujo de datos

```
View  ->  ViewModel  ->  Repository (interfaz)  ->  Http / Iroh / SharedPreferences
View  <-  ViewModel  <-  Repository
        (notifyListeners)
```

Ejemplo, tocar la macro «Bloquear»:

1. La cuadrícula (`MacroGrid`) detecta el toque y lo pasa a la vista de Inicio.
2. La vista decide si hay que pedir confirmación (`runMacro`); si no, llama a `HomeViewModel.execute(macro)`.
3. El ViewModel activa el aviso «Ejecutando…» y llama a `MacroRepository.run()`: el agente abre una terminal con el comando.
4. Medio segundo después, el ViewModel pregunta cómo va. Si ha terminado bien, `runMacro` enseña la salida; si no, abre su terminal.

Ejemplo con un repositorio ya real, Métricas:

1. `MetricsViewModel.start()` pide `loadInfo()`/`loadHistory()` y se suscribe a `watch()`.
2. El repositorio activo (`HttpMetricsRepository` o `IrohMetricsRepository`) pide `/metrics` al agente; si tarda más de 3 s o responde mal, lanza `AgentUnavailableException`.
3. El ViewModel guarda ese error (`error`). Si aún no había datos, la vista (`MetricsView`) muestra el aviso «No se puede conectar con el agente» con un botón «Reintentar», y vuelve a intentarlo solo cada segundo; si ya los había, deja las tarjetas con los últimos valores y muestra encima «Conexión perdida. Reintentando…», que desaparece sola cuando llega una muestra.
4. Al salir de la pantalla se llama a `stop()` (y al volver, `start()` de nuevo), con `AppLifecycleListener` para pausar también en segundo plano: así no se sigue sondeando al agente sin necesidad.

## Decisiones tomadas

- Tema: la temperatura usa el color `ink` del tema, no `#16181D` fijo (el prototipo lo hace ilegible en oscuro).
- Fuentes de la interfaz: Plus Jakarta Sans y JetBrains Mono como assets locales en `assets/fonts/`. La terminal real usa la fuente del sistema, no una empaquetada (ver `xterm-dart.md`).
- Gráficos de área con `CustomPainter`, sin librería de gráficos.
- Arrastre de la cuadrícula con `Listener` + `Stack` + `AnimatedPositioned`, sin librería de reordenado (ninguna cubre fusionar, papelera y edición a 1500 ms). La geometría y los cálculos de impacto viven aparte, en `macro_grid_geometry.dart`.
- Terminal con `xterm.dart` (ver `xterm-dart.md`); conectado al agente por WebSocket. Varias pestañas, cada una con su propio `TerminalViewModel`.
- Notas con tarjetas de texto seleccionable y enlaces pulsables, y formulario aparte (ver `historico/ui-v2`).
- Los ViewModels de Inicio, Métricas y Terminal se registran en `app_providers.dart`, así que su estado se conserva al cambiar de sección. Los de Notas, Avisos, las reglas y el historial de macros se crean al abrir su pantalla, que vuelve a pedir los datos.
- Identificador de la app: `io.github.alexxio070.sysmote`; nombre visible: «Sysmote».
- Login (fase 3, 18/11/2026) y bienvenida (27/11/2026): `AuthViewModel` es la única fuente de verdad sobre si hay sesión y guarda el token en memoria; `app.dart` solo muestra `ShellView` con sesión y `LoginView` en cualquier otro caso. `ShellViewModel`, los ViewModels que piden datos al agente y `NoticeReceiver` lo escuchan o le pasan los errores de sesión (`handleSessionError`: un `401 no_autenticado` o `sesion_caducada`, que el agente da cuando el token pasa de 7 días, vuelve a la bienvenida con su popup; y un `401 desemparejado` olvida además dirección, huella, identificador iroh y la marca de emparejada, sin popup).
- Bienvenida: sin sesión, `LoginView` muestra `WelcomeView` y desde ella se abren los formularios de registro y login, que no tienen «Conexión con el PC» pero sí «Volver» (y el gesto atrás hace lo mismo). «Escanear QR» está siempre: `scanAndPair` abre la cámara y `AuthViewModel.pair` usa los datos leídos. Sin emparejar, «Conectar con el agente» abre `connection_sheet.dart` (los mismos campos de Ajustes en una hoja inferior), para no dejar al usuario atrapado fuera de Ajustes. Los avisos de la bienvenida son un popup (`info_dialog.dart`, `AlertDialog` con «Aceptar») y un mensaje gris con la causa de que el PC no responda. Los popups de las respuestas a un botón (`openLogin`, `openRegistration`, `register`) los devuelve `AuthViewModel` como texto; los de sesión caducada o no válida los guarda hasta que `WelcomeView` los pide con `takeSessionNotice()`, que los entrega una sola vez. `logout()` y `unpair()` olvidan lo local aunque el agente no responda o ya no reconozca el token.
- Marca de emparejada: vive en `SettingsData` (`paired`, clave `settings_paired` de `shared_preferences`) junto a los datos que la invalidan. `SettingsViewModel` la borra cuando cambian de verdad la dirección, la huella o el identificador iroh, y `app_providers.dart` también al desemparejar; cambiar entre Local e iroh no la borra. `AuthViewModel` la lee y la pone con dos funciones que recibe de `app_providers.dart` (`isPaired`, `markPaired`), igual que `onForgetDevice`, sin depender de `SettingsViewModel`. Por eso `app.dart` no crea `AuthViewModel` hasta que los ajustes están cargados.
- Conexión del cliente HTTPS: el `HttpClient` descarta las conexiones paradas a los 4 s (`pinned_http_client.dart`), porque el agente (uvicorn, `timeout_keep_alive=5`) cierra las suyas a los 5 s; con el valor por defecto de `dart:io` (15 s) la primera petición tras unos segundos parado fallaba. Si cambia el `timeout_keep_alive` del agente, hay que revisar ese valor.

## Orden de implementación

1. Drawer + tema + shell
2. Inicio
3. Métricas
4. Terminal
5. Notas
6. Ajustes
7. Avisos y reglas de alerta (fase 6)
8. Escáner de QR (fase 7)

Todas están implementadas y hablan con implementaciones reales (agente por HTTPS o iroh, `shared_preferences` y `flutter_secure_storage`).
