# La app en segundo plano

Qué limita Android y qué añaden los fabricantes, y cómo se adapta el servicio que recibe los avisos del PC. Parte del agente: [`../agente/notificaciones.md`](../agente/notificaciones.md).

**Ninguna app puede garantizar que seguirá funcionando en segundo plano en todos los móviles.** Los avisos no se pierden por eso: quedan guardados en el PC y llegan cuando la app vuelve a conectar.

## 1. Límites de Android

Documentación oficial de Android, consultada el 30/12/2026.

| Límite | Consecuencia | Fuente |
|---|---|---|
| Un servicio en primer plano debe declarar su tipo, y algunos tipos tienen un máximo de horas | Se usa `connectedDevice`, que no lo tiene. `dataSync` se detiene tras 6 horas cada 24 | [Tipos de servicio](https://developer.android.com/develop/background-work/services/fgs/service-types) |
| Con el móvil en reposo se corta la red y se aplazan las tareas | Se pide quitar la optimización de batería, que permite usar la red y mantener el procesador despierto | [Reposo y suspensión de apps](https://developer.android.com/training/monitoring-device-state/doze-standby) |
| Una app en segundo plano no puede arrancar un servicio en primer plano | Con la optimización de batería quitada, sí puede | [Restricciones de arranque](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start) |
| Desde Android 13, el usuario puede parar la app desde el panel de notificaciones, y Android no la avisa | Solo se puede saber la próxima vez que se abra | [Parada por el usuario](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping) |

## 2. Límites de los fabricantes

Algunos fabricantes cierran apps por su cuenta, aunque cumplan las reglas de Android. **No se ha encontrado documentación oficial**: la tabla recoge lo que publica la comunidad (consultado el 30/12/2026) y no se ha comprobado en ningún móvil. Los nombres de los ajustes cambian entre versiones.

| Marca | Ajustes que hay que cambiar | Fuente |
|---|---|---|
| **Xiaomi** (MIUI, HyperOS) | Inicio automático activado; ahorro de batería de la app en «Sin restricciones»; app bloqueada con el candado en recientes. Hay informes de que quitarla de recientes mata también el servicio | [dontkillmyapp](https://dontkillmyapp.com/xiaomi) · [informe](https://github.com/Dev-hwang/flutter_foreground_task/issues/343) |
| **Samsung** | Sacarla de las listas de apps en suspensión. Samsung prometió respetar estos servicios desde One UI 6 en apps para Android 14 | [dontkillmyapp](https://dontkillmyapp.com/samsung) |
| **Huawei** | Inicio de aplicaciones en manual y sin optimización de batería | [dontkillmyapp](https://dontkillmyapp.com/huawei) |
| **Oppo** | Inicio automático permitido, sin optimización de batería y app fijada en recientes | [dontkillmyapp](https://dontkillmyapp.com/oppo) |
| **Vivo** | Inicio automático permitido y app bloqueada en recientes | [dontkillmyapp](https://dontkillmyapp.com/vivo) |
| **OnePlus** | Sin optimización de batería y app bloqueada en recientes. A veces el ajuste de batería se revierte solo | [dontkillmyapp](https://dontkillmyapp.com/oneplus) |

Si el sistema fuerza la detención de la app, Android la deja en [estado detenido](https://developer.android.com/about/versions/15/behavior-changes-all) hasta que el usuario la abre, y mientras tanto no recibe nada.

## 3. Cómo funciona el servicio

Se activa en Ajustes con «Recibir avisos», apagado por defecto. Al activarlo, la app pide permiso para mostrar notificaciones (sin él no se activa) y después que Android no limite su batería.

| Pieza | Qué hace |
|---|---|
| `NoticeService.kt` | Servicio en primer plano, con su notificación fija. Mantiene el procesador despierto, porque iroh da la conexión por muerta a los 15 segundos sin respuesta |
| `AppEngine.kt` | Un solo motor de Flutter para la pantalla y el servicio: hay una sola conexión iroh y una sola sesión. Se cierra cuando no lo usa ninguno |
| `Notifications.kt` y `NoticeChannel.kt` | Muestran las notificaciones y atienden lo que pide la parte Dart |
| `NoticeReceiver` (Dart) | Decide cuándo funciona el servicio, escucha `/ws/events`, reintenta y muestra cada aviso |

- **Avisos pendientes:** el móvil guarda el id del último y pide los posteriores al reconectar. Hasta 5 se muestran uno a uno; con más, un resumen. El id se borra al desemparejar.
- **Sin conexión:** reintenta a los 5 segundos y va doblando la espera hasta 5 minutos. Al abrir la app reintenta en el momento. La notificación fija dice si hay conexión.
- **Usa el modo de conexión de Ajustes:** fuera de casa hace falta iroh.
- **Se para** al apagar el interruptor, cerrar la sesión o desemparejar. Si la sesión caduca o se cierra desde el PC, antes lo avisa con una notificación.
- **Si Android cierra la app** por falta de memoria, la vuelve a crear con el servicio. Tras reiniciar el móvil hay que abrirla una vez.
- **Batería:** no se ha medido el consumo.

El servicio está en Kotlin porque `flutter_local_notifications` 23.2.0 exige una versión de Android y de Gradle más nuevas que las del proyecto, y porque compartir el motor evita abrir una segunda conexión.

### Si cierran la app

- **Revisión cada 15 minutos** (`NoticeCheckJob.kt`): si el servicio no está en marcha, lo arranca. Es el mínimo que admite Android para una tarea periódica, y puede retrasarla. Necesita que la batería esté sin restricciones.
- **Aviso de corte** (`NoticeCuts.kt`): al abrir la app se cuenta desde cuándo y hasta cuándo no se recibieron avisos, si pasó más de un minuto. El inicio sale del registro de cierres de Android (`ApplicationExitInfo`), así que con Android 10 o anterior no hay aviso.
- **Permisos:** se comprueban cada vez que se abre la app, porque algunos móviles los retiran. Si falta uno, se avisa y se puede conceder ahí mismo o desde Ajustes.
- **Ayuda por marca** (`brand_help.dart`): los pasos del apartado 2 para el fabricante del móvil, con un botón a los ajustes de la app. En Xiaomi hay otro que intenta abrir el inicio automático; esa pantalla no está documentada y cambia entre versiones, así que si no existe se abren los ajustes de la app.

**Para dejar de recibir avisos hay que apagar «Recibir avisos».** Con el botón «Detener» de Android la revisión vuelve a arrancar el servicio, porque no se puede distinguir de un cierre del fabricante.

**Sin solución:** si el móvil fuerza la detención de la app, también se cancela la revisión. Los avisos se quedan en el PC hasta que se abra.

## 4. Pruebas

En el emulador (Android 15) con un agente aislado, el 30/12/2026:

| Prueba | Red local | iroh |
|---|---|---|
| Quitar la app de recientes y mandar un aviso | Llega | Llega |
| Matar el proceso de la app | Android lo recrea y el aviso llega en unos 4 s | Igual |
| Móvil en reposo forzado | Llega | No probado por separado |
| Agente parado y arrancado otra vez | Llega el aviso pendiente | No probado |
| Modo avión con el móvil en reposo | No probado | Detecta el corte en unos 34 s y entrega el pendiente unos 15 s después de volver la red |
| Desemparejar desde el PC | No probado | Avisa en unos 30 s y para el servicio |

Además, por iroh:

| Prueba | Resultado |
|---|---|
| Parar la app con el botón «Detener» y ejecutar la revisión (forzada, sin esperar los 15 minutos) | El servicio vuelve y el aviso pendiente llega en unos 4 s |
| Abrir la app después | Cuenta el corte, con su inicio y su fin |
| Batería con restricciones | Lo avisa al abrir y permite quitarlas |
| Ahorro de batería activado y pantalla apagada | Llega |
| Apagar «Recibir avisos» | Se cancelan el servicio y la revisión |

En un Xiaomi Redmi 13C (Android 15), por iroh con datos móviles, el 30/12/2026:

| Prueba | Resultado |
|---|---|
| Macro de un minuto con el móvil bloqueado | Llega en unos 2 s |
| Regla de RAM con el móvil bloqueado | Llega en unos 2 s |

El móvil estaba cargando y llevaba bloqueado alrededor de un minuto, así que no dice si Xiaomi corta la app con el tiempo. El emulador no reproduce esos límites, y el botón de inicio automático de Xiaomi solo está probado con tests. **Falta probar en el Redmi 13C:** una hora o más bloqueado sin cargar, una noche bloqueado con datos móviles, quitar la app de recientes y activar el ahorro de batería, con y sin los ajustes de Xiaomi.
