# Tests del agente

Documentación de los tests de [`agent/tests/`](../../agent/tests/): qué prueba cada archivo y para qué sirve. Hay 402 tests (389 del agente y 13 del túnel iroh), todos automáticos; ninguno requiere pasos manuales.

```bash
cd agent && .venv/bin/pytest -q
```

**Aislamiento.** [`conftest.py`](../../agent/tests/conftest.py) redirige a una carpeta temporal, en todos los tests, la configuración (`config.toml`), la base de datos, el certificado TLS, la clave de iroh, el socket de los avisos y la unidad de systemd. Ningún test toca tu `~/.config/sysmote`, tu `~/.local/share/sysmote` ni tu `~/.config/systemd`. La fixture `systemd` sustituye en todos los tests las llamadas a `systemctl` y `loginctl` por un doble que solo apunta las órdenes, y cambia el puerto en el que se busca otro agente, para que uno real en marcha no influya. Las sesiones de tmux de los tests van a un servidor propio en esa carpeta: no se ven ni se tocan las terminales reales. La fixture `anuncios` sustituye el anuncio por mDNS: ningún test manda nada a la red. También define la fixture `connection`: una base de datos vacía en esa carpeta, abierta igual que la abre el agente.

**Criterio.** Los repositorios no tienen tests propios: los tests de servicios, API y TUI los ejercitan sobre SQLite real. En la auditoría de simplificación se quitaron los tests repetidos; antes de quitar cada uno se rompió a propósito el código que protegía y se comprobó que otro test fallaba.

## Resumen

| Archivo | Tests | Qué prueba | Tipo |
|---|---|---|---|
| [`test_metrics.py`](../../agent/tests/test_metrics.py) | 1 | El endpoint `GET /metrics` completo (con el login saltado) | Integración |
| [`test_metrics_repository.py`](../../agent/tests/test_metrics_repository.py) | 6 | El repositorio de métricas, con `psutil` simulado | Unitario |
| [`test_tui.py`](../../agent/tests/test_tui.py) | 6 | El panel de la TUI `sysmote`, sin terminal real | Interfaz (arnés de Textual) |
| [`test_iroh_tunnel.py`](../../agent/tests/test_iroh_tunnel.py) | 10 | El túnel iroh del agente (`sysmote/iroh_tunnel.py`) | Integración |
| [`test_iroh_secret_key.py`](../../agent/tests/test_iroh_secret_key.py) | 3 | La clave secreta del túnel, que fija el identificador iroh | Unitario |
| [`test_database.py`](../../agent/tests/test_database.py) | 3 | La conexión a SQLite: permisos, claves foráneas y cuenta única | Unitario |
| [`test_migraciones.py`](../../agent/tests/test_migraciones.py) | 12 | La versión del esquema y las migraciones de las bases de datos que ya existen | Unitario (SQLite) |
| [`test_password_service.py`](../../agent/tests/test_password_service.py) | 3 | Hashing de contraseñas con Argon2 | Unitario |
| [`test_token_service.py`](../../agent/tests/test_token_service.py) | 6 | Tokens de sesión y su caducidad absoluta a los 7 días | Unitario |
| [`test_tls_service.py`](../../agent/tests/test_tls_service.py) | 3 | Certificado TLS autofirmado y su huella | Unitario |
| [`test_limite_service.py`](../../agent/tests/test_limite_service.py) | 13 | Límite de intentos de login y su configuración | Unitario |
| [`test_pairing_service.py`](../../agent/tests/test_pairing_service.py) | 6 | URI de emparejamiento y QR en texto | Unitario + lector real |
| [`test_auth_service.py`](../../agent/tests/test_auth_service.py) | 63 | Registro, login, solicitud de login, sesiones y acciones de la TUI | Unitario (SQLite) |
| [`test_api_auth.py`](../../agent/tests/test_api_auth.py) | 23 | Las rutas de autenticación y la protección de `/metrics` | Integración |
| [`test_server.py`](../../agent/tests/test_server.py) | 13 | Los servidores reales (HTTPS, HTTP interno, iroh) y su ciclo de vida | Integración |
| [`test_anuncio_lan.py`](../../agent/tests/test_anuncio_lan.py) | 6 | El anuncio en la red local: qué publica, cambio de IP, sin red, fallo de mDNS y desactivarlo | Unitario (mDNS simulado) |
| [`test_tui_security.py`](../../agent/tests/test_tui_security.py) | 26 | El emparejamiento y las acciones de seguridad de la TUI | Interfaz (arnés de Textual) |
| [`test_cli.py`](../../agent/tests/test_cli.py) | 4 | El comando `sysmote` y `sysmote serve` | Integración |
| [`test_servicio_service.py`](../../agent/tests/test_servicio_service.py) | 14 | El servicio systemd de usuario, con `systemctl` y `loginctl` simulados | Unitario |
| [`test_tui_servicio.py`](../../agent/tests/test_tui_servicio.py) | 12 | La ventana Servicio y el arranque de la TUI con otro agente en marcha | Interfaz (arnés de Textual) |
| [`test_terminal.py`](../../agent/tests/test_terminal.py) | 23 | La terminal remota: rutas, WebSocket y ventana del PC | Integración (tmux real) |
| [`test_acciones.py`](../../agent/tests/test_acciones.py) | 16 | Grupos, acciones y orden de la cuadrícula | Integración |
| [`test_ejecuciones.py`](../../agent/tests/test_ejecuciones.py) | 18 | Ejecutar acciones y su historial | Integración (tmux real) |
| [`test_notificaciones.py`](../../agent/tests/test_notificaciones.py) | 13 | El historial de notificaciones y sus filtros | Integración |
| [`test_notify.py`](../../agent/tests/test_notify.py) | 8 | `sysmote notify` y el socket del agente | Integración (socket real) |
| [`test_reglas.py`](../../agent/tests/test_reglas.py) | 14 | Las rutas de las reglas de alerta | Integración |
| [`test_notas.py`](../../agent/tests/test_notas.py) | 27 | Las notas del espacio compartido y sus rutas | Integración |
| [`test_vigilancia_service.py`](../../agent/tests/test_vigilancia_service.py) | 16 | Cuándo avisa una regla de alerta, con métricas y reloj simulados | Unitario (SQLite) |
| [`test_eventos.py`](../../agent/tests/test_eventos.py) | 11 | El envío de avisos al móvil por `WS /ws/events` | Integración |
| [`test_exportacion.py`](../../agent/tests/test_exportacion.py) | 5 | Exportar los datos y la estructura de la base de datos | Unitario (SQLite) |
| [`test_tui_historial.py`](../../agent/tests/test_tui_historial.py) | 10 | Las últimas acciones y la base de datos en la TUI | Interfaz (arnés de Textual) |
| [`test_tui_notas.py`](../../agent/tests/test_tui_notas.py) | 8 | La ventana «Notas» de la TUI | Interfaz (arnés de Textual) |

## `test_metrics.py`: endpoint `GET /metrics`

Usa el cliente de pruebas de FastAPI y lee datos reales de `psutil` de la máquina donde corre, sin simulaciones. Por eso depende del entorno: en un contenedor sin `/dev` reales no recorre ninguna partición, pero no falla. Desde la fase 3 `/metrics` exige sesión; este archivo sustituye la dependencia de sesión para seguir probando los datos, y la protección se prueba en `test_api_auth.py`.

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| `test_get_metrics_returns_real_data` | `cpu_percent` entre 0 y 100; `cpu_temp_c` es `None` o positivo; `ram_used_gb` mayor que 0 y `ram_total_gb` no menor que la usada; cada partición tiene `device` que empieza por `/dev/` y `total_gb` ≥ `used_gb` ≥ 0 | Que el endpoint deje de responder, devuelva campos mal formados o valores sin sentido (RAM negativa, usado mayor que total) |

## `test_metrics_repository.py`: repositorio de métricas

Pruebas unitarias con `psutil` sustituido mediante `monkeypatch`.

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| `test_read_cpu_temp_c_sin_sensores_devuelve_none` | Sin sensores de temperatura devuelve `None` | Un error o un valor inventado cuando el hardware no da temperatura |
| `test_read_cpu_temp_c_usa_el_primer_sensor_conocido` | Con un sensor `k10temp` simulado, devuelve su valor | Que deje de leer los sensores de CPU reales |
| `test_read_partitions_salta_montajes_sin_permiso` | Si `disk_usage` lanza `PermissionError`, descarta esa partición | Que el endpoint falle por un punto de montaje sin permisos |
| `test_read_partitions_descarta_snaps_y_montajes_loop` | Una partición squashfs de snap y un `/dev/loop` quedan fuera; solo pasa `/` | Que los paquetes snap reaparezcan como discos (bug ya corregido) |
| `test_read_partitions_descarta_duplicados_por_dispositivo` | El mismo dispositivo montado en dos puntos se queda solo con la ruta más corta | Que reaparezcan particiones duplicadas (típico de btrfs con subvolúmenes) |
| `test_read_partitions_usa_gb_decimales` | 1000³ bytes dan `total_gb=1.0` | Una regresión a 1024³ (bug de unidades ya corregido: la app espera GB decimales) |

## `test_tui.py`: TUI `sysmote`

Usa el arnés de pruebas sin terminal de Textual.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Arranque | Sin móvil se abre sola la ventana de emparejamiento; con móvil se ven sus datos y los de la cuenta sin pulsar nada | Tener que buscar lo que hace falta al empezar |
| Teclas | El pie solo muestra las que se pueden usar: cambian con la cuenta, la sesión y los intentos fallidos | Teclas que no hacen nada |
| Intentos fallidos | Se ven los fallos, el bloqueo y el origen; `r` los pone a cero | Un ataque de contraseñas que pasa inadvertido |
| Terminales | Se ve cuántas hay y desde cuándo; sin `tmux` el panel funciona y lo dice | Que la TUI no se abra en un PC sin `tmux` |
| Tamaño | En 80×24 las tarjetas no se cortan y todas las teclas caben | Información o teclas fuera de la pantalla |

## `test_iroh_tunnel.py`: túnel iroh

Túnel real sobre QUIC: cliente y servidor iroh viven en el mismo proceso y se conectan por sus direcciones directas en loopback, sin red ni relés. Los tests dependen del paquete `iroh` instalado en el entorno. La clase `_Lab` monta los `Endpoint` del túnel y de los clientes y los cierra al terminar cada test. El reenvío en los dos sentidos no tiene un test propio: lo comprueban todos los que hacen una petición real.

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| `test_tunnel_resets_the_stream_when_the_local_agent_is_down` | Si nada escucha en el puerto local, el flujo se cierra enseguida con un reset, sin quedarse colgado hasta un timeout | Que el cliente espere sin fin cuando el agente real está caído |
| `test_tunnel_leaves_no_background_tasks_behind` | Tras 15 peticiones (10 con el agente en marcha y 5 con él caído) no queda ninguna tarea de reenvío viva | Que las tareas del túnel se acumulen con el uso |
| `test_tunnel_closes_the_oldest_connection_beyond_the_limit` | Con un máximo de 2 conexiones, la tercera hace que se cierre la más antigua y las otras dos siguen respondiendo | Que el túnel acepte conexiones sin límite |
| `test_tunnel_refuses_streams_beyond_the_limit` | Con un máximo de 2 flujos por conexión, el tercero se resetea y los dos primeros siguen abiertos | Que una conexión pueda abrir flujos sin límite |
| `test_tunnel_frees_a_stream_slot_when_the_stream_ends` | Con un máximo de 2 flujos, 10 peticiones seguidas terminan bien: cada flujo libera su hueco | Que los flujos terminados sigan contando y acaben bloqueando la conexión |
| `test_tunnel_resets_a_stream_that_stays_idle` | Un flujo sin datos más allá del límite de inactividad se resetea | Que un cliente pueda mantener flujos parados para siempre |
| `test_tunnel_keeps_a_stream_that_keeps_moving_data` | Un flujo que sigue moviendo datos, aunque tarde más que el límite de inactividad en total, no se corta | Que el límite de inactividad corte respuestas lentas pero vivas |
| `test_tunnel_keeps_serving_after_an_unexpected_error` (2 casos: al esperar y al aceptar) | Si falla de forma inesperada `accept_next` o el saludo de una conexión, el túnel lo registra y sigue sirviendo | Que un error puntual deje el túnel muerto |
| `test_tunnel_logs_who_failed_to_connect_and_why` | Si un cliente falla al conectar (aquí, por pedir otro protocolo), el registro dice su dirección y el error de iroh, y el túnel sigue sirviendo | Un registro que no permite saber quién falla ni por qué |

Desde la fase 3, las peticiones de estos tests piden `/estado` (ruta pública) y no `/metrics`, que exige sesión.

## `test_iroh_secret_key.py`: clave secreta del túnel

La clave secreta determina el identificador iroh del agente. Los tests usan una carpeta temporal.

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| `test_creates_the_key_with_private_permissions` | La clave se crea con permisos `0600` | Que la clave quede legible por otros usuarios del PC |
| `test_reuses_the_stored_key_so_the_identifier_survives_restarts` | Cargarla dos veces da el mismo identificador | Que el identificador cambie al reiniciar el agente |
| `test_rejects_a_corrupt_key_file_with_a_clear_message` | Un archivo corrupto da un `ValueError` con «no es válida» | Que el agente caiga con un fallo interno de iroh sin decir qué archivo es el problema |

## Fase 3: seguridad

Los tests de esta fase se agrupan por comportamiento: una fila por cada grupo de casos relacionados.

### `test_database.py`: conexión a SQLite

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Permisos | El archivo de la base de datos queda en `0600` y su carpeta en `0700` | Que los datos (hashes, sesiones) queden legibles por otros usuarios del PC |
| Claves foráneas | `PRAGMA foreign_keys` vale 1 en cada conexión | Que SQLite ignore las claves foráneas sin avisar |
| Cuenta única | La base de datos rechaza una segunda cuenta (índice único) | Que dos registros simultáneos acaben creando dos cuentas |

### `test_migraciones.py`: versión del esquema y migraciones

Todos usan una base de datos real en la carpeta temporal. Los que prueban el mecanismo inyectan migraciones de prueba en `sysmote.migraciones` y parten de `MIGRACIONES = ()` para simular una base de la versión 1; los de la migración 1 usan la migración real sobre una base del esquema 1 escrita a mano en el propio test.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Base nueva | Se crea con la versión actual y **sin** ejecutar migraciones, porque `schema.sql` ya es el esquema actual | Migrar una base que acaba de crearse |
| Base anterior a las migraciones | Una base con `user_version` 0 pasa a ser la versión 1 | Bases ya publicadas que no se reconocen |
| Migración pendiente | Se aplica, conserva los datos y sube la versión | Perder los datos de un usuario al actualizar |
| Migración ya aplicada | Abrir la base otra vez no la repite | Un error de «columna duplicada» en cada petición |
| Migración que falla | Se deshace entera: no queda ninguna sentencia a medias ni cambia la versión | Una base a medio migrar |
| Base más nueva que el agente | Error claro en lugar de seguir con un esquema que no conoce | Que un agente antiguo estropee una base nueva |
| Esquema actual | La versión es la 3 y una base nueva ya tiene `sesion.caduca_en` como `NOT NULL` | Un `schema.sql` que no coincida con la migración |
| Migración 1 (con `user_version` 0 o 1) | Cada sesión recibe `caduca_en = creado_en + 7 días` en ISO 8601 con zona horaria, y el resto de sus columnas y el número de filas quedan intactos (el historial no se pierde) | Perder sesiones al actualizar, o una fecha que luego no se pueda comparar |
| Migración 2 (con y sin la tabla `ejecucion`) | Añade `notificar`, deja la tabla igual que en una base nueva y conserva el historial | Un agente que no arranca al actualizar |
| Sesiones tras migrar | La vigente sigue valiendo, la de más de 7 días da `sesion_caducada` y la desemparejada sigue dando `desemparejado` | Que la migración deje sesiones antiguas con una caducidad equivocada |

### `test_password_service.py` y `test_token_service.py`

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Argon2 | El hash empieza por `$argon2` y no contiene la contraseña; dos hashes de la misma contraseña difieren; un hash corrupto devuelve `False` sin lanzar (aceptar la correcta y rechazar la incorrecta lo prueban los tests de login) | Guardar contraseñas en claro o con una sal fija, o un 500 ante un hash dañado |
| Tokens | 43 caracteres en base64url, siempre distintos; el hash es SHA-256 en hexadecimal y no contiene el token | Tokens predecibles o guardados en claro |
| Caducidad | `caduca_en` es 7 días después de crearse; un segundo antes no ha caducado y a partir de ese instante sí | Un error de un instante en el límite, o una duración distinta de 7 días |

### `test_tls_service.py`: certificado TLS

Usa una carpeta temporal. Que el certificado y la clave formen un par lo comprueba el HTTPS real de `test_server.py`.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Permisos | Clave y certificado en `0600`, carpeta en `0700` | Una clave privada legible por otros usuarios |
| Idempotencia | Si ya existen, no se regeneran | Que el certificado cambie en cada arranque y la app rechace la conexión por huella distinta |
| Huella | Coincide con el SHA-256 del DER calculado de forma independiente | Una huella con otro formato que la app no sabría comparar |

### `test_limite_service.py`: límite de intentos

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Bloqueo | 4 fallos no bloquean; 5 seguidos sí, con el tiempo restante | Un umbral mal contado |
| Reinicio del contador | Un acierto, o el fin del bloqueo, ponen el contador a 0; tras un bloqueo hacen falta 5 fallos nuevos | Bloqueos eternos o que no se levanten |
| Duración | Cambiar la duración cambia la espera; `config.toml` la fija (`[seguridad] bloqueo_minutos`) y por defecto son 10 minutos, también si el archivo está mal escrito (3 casos) | Ignorar la configuración del modo testeo |
| Cuentas | El bloqueo de una cuenta no afecta a otra | Bloquear a quien no ha fallado |

### `test_pairing_service.py`: URI y QR

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Dirección | La IP de la LAN con el puerto 8443 | Una dirección mal formada en el QR |
| URI | Sigue el formato del contrato; sin `codigo` es el de volver a emparejar; con `iroh` va antes del `codigo` | Que la app no pueda interpretar el QR |
| QR en texto | Reproduce exactamente la matriz de la librería `qrcode` | Un QR mal dibujado |
| Lector real | `zbarimg` (un lector de QR instalado en el sistema) decodifica el QR renderizado y obtiene el URI. Se omite si no está instalado | Un QR que parece correcto pero no se puede leer |

### `test_auth_service.py`: lógica de autenticación

Usa la fixture `connection`: SQLite real en una carpeta temporal.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Estado | `configurado`, `registro_abierto` y `sesion_activa` en cada situación | Que la app muestre la pantalla equivocada |
| Contraseña débil | Mínimo 5 caracteres, un número y una mayúscula, con un motivo por cada regla incumplida | Aceptar contraseñas que no cumplen |
| Registro | Crea la cuenta con Argon2 y devuelve una sesión; `registro_cerrado` con cuenta o si nunca se abrió el registro; `codigo_caducado` si el código enviado es el que caducó; `codigo_invalido` si no coincide con ninguno guardado (también cuando solo hay uno caducado), si ya se usó o si pertenece a un registro anterior; una contraseña débil no gasta el código; si dos registros coinciden, solo uno crea la cuenta y el otro da `registro_cerrado` | Registrar sin código, gastar el código sin crear cuenta o confundir al usuario con el error equivocado |
| Login | Abre sesión; credenciales incorrectas o usuario inexistente dan `credenciales_invalidas`, y con usuario inexistente también se ejecuta Argon2, para que el tiempo de respuesta no delate si existe | Mensajes o tiempos que revelen qué cuentas existen |
| Solicitud de login | Con sesión activa no se abre sesión y se crea una solicitud pendiente (5 minutos); una nueva solicitud sustituye a la anterior; aprobar no cierra la sesión anterior hasta que se entrega el token, una sola vez; si nadie lo recoge o se cancela, la sesión anterior se mantiene; rechazar la mantiene; sin respuesta caduca | Que un login correcto eche a otro dispositivo sin confirmar en la TUI |
| Sesión | Con un reloj controlado: la sesión deja de valer a los 7 días de iniciarla y deja de contar como activa; usarla no alarga su caducidad pero sí anota el último acceso; con la sesión caducada el login no pide confirmación; la sesión nueva guarda `caduca_en = creado_en + 7 días`; las filas de `sesion` no se borran nunca; logout revoca | Una sesión que no caduca, que se renueva con el uso o que desaparece del historial |
| Error de sesión | `sesion_caducada` si la sesión pasó su `caduca_en` (aunque esté revocada); `no_autenticado` para un token desconocido o mal formado y para una sesión cerrada antes de caducar; `desemparejado` hasta su `caduca_en` y `sesion_caducada` después | Que la app no distinga «tu sesión ha caducado» de «token inválido» |
| Límite de intentos | Cinco fallos bloquean incluso con la contraseña correcta; el quinto aún da `credenciales_invalidas`; un acierto reinicia; un usuario inexistente también se bloquea; cada intento queda registrado con su origen; reiniciar permite entrar | Un bloqueo mal aplicado o sin registro |
| Acciones de la TUI | Abrir el registro genera un código de 16 caracteres base32 con 10 minutos, solo se guarda su hash e invalida el anterior; el código se acepta sin guiones, en minúsculas y con `0`/`1` por `O`/`I`; cambiar la contraseña actualiza el hash, cierra las sesiones y levanta el bloqueo por intentos; cerrar todas las sesiones; consultar la solicitud pendiente ignora las caducadas; desemparejar desde la TUI, y sin sesión activa no hace nada | Que la TUI y la API no se entiendan a través de SQLite |

### `test_api_auth.py`: rutas de autenticación

Usa el cliente de pruebas de FastAPI; las peticiones abren la base de datos real de la carpeta temporal.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Protección | `/metrics`, `/sesion`, `/capacidades`, `/logout`, `/desemparejar` y las rutas de `/terminales` sin token dan `401 no_autenticado`; un esquema distinto de `Bearer` también | Una ruta que quede abierta |
| Rutas públicas | `/estado` responde sin token | Que la app no pueda ni consultar el estado |
| Registro y login | `201` con token; `422 contrasena_debil` con motivos; `403 codigo_invalido`, `codigo_caducado` y `registro_cerrado`; `401 credenciales_invalidas`; `200` o `202` en el login según haya sesión activa | Códigos HTTP que la app no espera |
| Solicitud de login | Flujo completo: `202`, consulta pendiente, aprobación desde la TUI, token entregado una vez y `404` después; cancelarla la retira y repetirlo no falla | Cualquier paso roto del flujo de una sola sesión |
| Sesión | `/sesion` devuelve usuario, dispositivo y fecha con zona horaria; logout da `204` y el token deja de valer; desemparejar da `204` y luego `401 desemparejado` | Que la app no se entere de que fue desemparejada |
| Errores | Los `422` de FastAPI y los `404` usan el formato `{"error","mensaje"}`; `/docs` y `/openapi.json` están desactivados | Errores sin el formato del contrato o documentación abierta sin login |
| Sesión caducada | Con la sesión pasada de su `caduca_en`, todas las rutas protegidas dan `401 sesion_caducada` con su mensaje; un token desconocido sigue dando `401 no_autenticado`; tras caducar se puede iniciar sesión de nuevo (`200`, sin confirmación en la TUI) y la sesión vieja se conserva en el historial | Que la app no pueda mostrar «Tu sesión ha caducado» o que una sesión vencida bloquee el login |
| Límite de intentos | Cinco fallos dan `429` con `Retry-After` y `espera_s`; el origen del intento es la dirección del cliente | Un `429` sin el tiempo de espera o un origen falso |

### `test_server.py`: servidores reales

Arranca los servidores de `sysmote/server.py` en puertos libres, sin mocks. El de iroh se prueba solo hasta donde se puede sin una segunda máquina.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| HTTPS | Responde, y el certificado que sirve tiene la huella de `tls_service`; no habla HTTP plano | Que la app compare una huella distinta de la mostrada en la TUI |
| Extremo a extremo | `/metrics` da `401` sin token en los dos puertos; registro con el código, `/metrics` con el token por los dos puertos, login con solicitud pendiente y `429` al sexto intento fallido | Que el conjunto no funcione aunque cada pieza pase sola |
| Ciclo de vida | `sysmote notify` llega al agente en marcha; detener libera los puertos, borra el socket y para la vigilancia de las reglas; salir de la TUI con `q` los para; se anuncia en la red local mientras está en marcha, y arranca aunque el anuncio falle; un puerto ocupado se notifica sin tumbar el otro; con iroh el estado lo incluye y detener no se cuelga | Un agente que quede vivo tras cerrar la TUI |
| Reinicio de iroh (2 casos: falla o termina), con el túnel simulado | El error se ve en el estado y el túnel vuelve a arrancar tras la espera | Quedarse sin acceso desde fuera hasta reiniciar el agente |

### `test_tui_security.py`: emparejamiento y seguridad

Usa el arnés de Textual con la base de datos real de la carpeta temporal.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Emparejamiento | Sin cuenta genera el certificado y abre el registro; el QR y el texto llevan los mismos datos; con cuenta no hay código | Un QR sin los datos del contrato |
| Código de registro | Volver a abrir la ventana lo conserva, `n` lo cambia y al caducar no se renueva solo | Un registro abierto para siempre, o un código que cambia mientras se escribe |
| Entra el móvil | La ventana se cierra sola y el panel lo muestra | Datos de dispositivo obsoletos |
| Desemparejar y cerrar sesión (2 casos) | Piden confirmación, `Intro` a secas no hace nada y cada una da su motivo a la app | Echar al móvil por una tecla suelta |
| Intentos | Ponerlos a cero levanta el bloqueo | Una tecla que no hace su efecto |
| Cambiar contraseña | Solo con el teclado; contraseña débil muestra los motivos; confirmación distinta da error; correcto cierra la sesión; cancelar no cambia nada | Cambios de contraseña sin validar |
| Solicitud de login | Avisa en el panel y con cualquier ventana abierta (5 casos), una sola vez; `Intro` la rechaza; aprobarla cierra la sesión anterior cuando entra la nueva; si caduca o la app la cancela, el aviso se quita | Echar a un dispositivo sin confirmación, o no enterarse de la solicitud |
| Servidores | El panel distingue cuál falla, cuál está arrancando y cuál funciona (3 casos); un error se avisa con una notificación | Un servidor caído sin que se vea |

## `test_anuncio_lan.py`: anuncio en la red local

Usa la fixture `anuncios`, que apunta lo que se anunciaría.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Contenido | Solo publica la IP, el puerto y la versión, por la interfaz de la red local, y se retira al parar | Dar a la red datos que identifiquen al PC, o seguir anunciado con el agente parado |
| Red | Si cambia la IP, retira el anuncio y publica el nuevo; sin red espera | Que la app encuentre una dirección que ya no vale |
| Fallos | Si mDNS falla, avisa una vez y lo reintenta | Llenar el registro del sistema o no volver a anunciarse |
| Configuración | `anuncio = false`, u otro valor que no sea `true`, lo desactiva | Anunciarse cuando el usuario no quiere |

## Fase 4: instalación y servicio

Ningún test instala el servicio: que systemd acepte la unidad y que el agente sobreviva a un reinicio se comprueba a mano.

### `test_cli.py`: comando `sysmote`

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| TUI | `sysmote` sin argumentos la abre; `--help` muestra `serve` y no la abre | Que el comando de siempre deje de abrir la TUI |
| `serve` | Arranca los servidores y con `SIGTERM` los para y termina con código 0; con un puerto ocupado (real) termina con código 1 | Un servicio que no se para bien, o que queda vivo sin atender a nadie |

### `test_servicio_service.py`: servicio systemd

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Unidad | Ejecuta `serve` con la ruta entre comillas, se reinicia si falla, arranca con el usuario y no fija otro usuario | Un servicio que no arranca o que no se recupera |
| Instalar | Escribe la unidad y la activa, con las órdenes exactas y siempre con `--user`; sin el comando `sysmote` no toca nada; un fallo de `systemctl` llega con su mensaje | Una instalación a medias o un error sin explicación |
| Quitar | Para el servicio y borra la unidad; si no se puede parar, la unidad se conserva | Un servicio en marcha que ya no se puede quitar |
| Estado y *linger* | Se lee lo que dice systemd; el *linger* se cambia solo para el propio usuario y sin pedir contraseña | Mostrar un estado inventado o pedir permisos de administrador |
| Otro agente | Se detecta con un puerto real que escucha y otro que no | Dos agentes sobre los mismos puertos |
| Dependencias | Avisa si falta `tmux` o una terminal gráfica que el agente sepa abrir (4 casos); sin systemd el error lo explica | Descubrir que falta algo al usar la terminal |

### `test_tui_servicio.py`: ventana Servicio

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Instalar | Para los servidores de la TUI antes de llamar a systemd y cambia los botones activos; la ventana no se cierra a medias; muestra los fallos y las dependencias que faltan | Un choque de puertos entre la TUI y el servicio |
| Quitar | Pide confirmación y avisa de que la app no se entera; Cancelar no cambia nada | Quitar el servicio por error |
| Estado | Al abrirla resume lo que dice systemd y si el agente responde; los botones caben en 80×24 | Un resumen que no se corresponde con la realidad |
| *Linger* | El interruptor muestra el valor real, abrir la ventana no lo cambia y, si falla, vuelve a su sitio | Cambiar el *linger* solo por mirar la ventana |
| Otro agente en marcha | La TUI no crea servidores (2 casos en el arranque) y el panel muestra que está en marcha | Arrancar un segundo agente |

## `test_terminal.py`: terminal remota

Usa un tmux real y `systemd-run --user`, con `/bin/sh` como shell. Sin `tmux` instalado se saltan. La ventana del PC no se abre en los tests: se probó a mano con kitty.

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Ciclo de vida | Crear, listar y cerrar; `exit` y `DELETE` cierran el WebSocket con el código 4000 | Pestañas que no se cierran |
| Reenganche | Desconectar en plena salida y volver: 3000 líneas sin repetir ni perder ninguna; un programa a pantalla completa se recupera con la pantalla normal debajo | Historial duplicado o incompleto |
| Tamaño | Llega al programa y se puede cambiar; un mensaje inválido cierra con 1008 (2 casos) | `htop` o `vim` dibujados con otro tamaño |
| Seguridad | El WebSocket sin token da 401; revocar la sesión corta una terminal ya abierta, sin cerrarla; «Cerrar sesión» y cambiar la contraseña sí cierran las terminales (2 casos) | Una terminal que sigue abierta tras «Cerrar sesión» |
| Errores | Terminal desconocida (404), límite de sesiones (409), también con 12 peticiones a la vez, falta tmux (503) | Un 500 sin explicación |
| Ventana del PC | Solo se abre si se pide; lo que sobra queda vacío; qué terminal gráfica se elige (4 casos); cerrarla cierra la sesión solo si el escritorio sigue en pie (3 casos) | Matar un comando largo al caerse el escritorio |

## `test_acciones.py`: grupos, acciones y orden

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Crear, editar y borrar | Acciones y carpetas, con sus datos | Cambios que no se guardan |
| Orden | El orden y el contenido de las carpetas se conservan; lo nuevo va al final; un orden que no coincide con lo guardado se rechaza | Que un móvil con datos antiguos pierda acciones |
| Borrar una carpeta | Sus acciones quedan sueltas en su sitio o se borran, según se pida (2 casos) | Borrar comandos sin querer |
| Reglas | Nombre único en su sitio, 40 elementos como máximo (con la cuadrícula llena se pueden agrupar dos acciones), datos no válidos (5 casos) | Datos que la app no sabría mostrar |
| Errores y sesión | 404 si no existe; sin sesión no se ve ni se ejecuta nada | Ejecutar comandos sin haber entrado |

## `test_ejecuciones.py`: ejecutar acciones

Usa un tmux real, como `test_terminal.py`, y espera a que cada comando termine de verdad.

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Correcta | Guarda su salida y cierra la terminal (3 formas de comando) | Terminales olvidadas en el PC |
| Con error | Código de salida, o la señal que la mató; la terminal se queda abierta | No poder leer el error |
| Cancelada e interrumpida | Ctrl+C la cancela; cerrar su terminal la deja interrumpida, y consultar el historial mientras se abre, no | Ejecuciones en curso para siempre |
| Aviso al terminar | Se guarda si se pidió, tanto si termina bien como si falla (2 casos); no se guarda si no se pidió ni con Ctrl+C | Avisos que faltan o que sobran |
| Comando | Llega al shell sin cambios, con sus `$` y comillas | Que `systemd-run` o tmux alteren el comando |
| Salida larga | Solo se guardan los últimos 2000 caracteres | Una base de datos que crece sin límite |
| Historial | Por acción, borrado de una o de todas; editar la acción no cambia lo ya ejecutado y borrarla borra su historial | Un historial que no dice lo que se ejecutó |
| No se puede abrir | Sin sitio o con un fallo de tmux no queda nada en el historial | Ejecuciones que nunca ocurrieron |
| Ventana del PC | Solo se abre si se pide | Ventanas inesperadas en el escritorio |

## `test_notificaciones.py`: historial de notificaciones

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Aviso manual | Se guarda sin leer y sin los espacios de los extremos; uno vacío, demasiado largo (3 casos) o sin cuenta se rechaza | Avisos vacíos o huérfanos en el historial |
| Filtros | Origen, leída y texto se combinan, con lo más reciente primero; las fechas se comparan en UTC e incluyen los límites; `%`, `_` y `\` se buscan como texto; un filtro no válido da `422` (2 casos) | Una búsqueda que devuelve lo que no es |
| Marcar y borrar | Marca y desmarca, borra uno y todos, `404` si ya no existe, y un id no se repite tras vaciar | Que el móvil se salte avisos nuevos |
| Relación con acciones | El aviso se conserva al borrar la acción que lo causó | Perder historial o no poder borrar la acción |
| Sesión | Las cuatro rutas dan `401` sin token | Un historial legible sin iniciar sesión |

## `test_notify.py`: `sysmote notify`

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Entrega | El mensaje llega al historial y el comando no escribe nada; si se rechaza o no hay agente, sale con código 1 y el motivo | Un script que cree haber avisado sin hacerlo |
| Permisos | El socket es `0600` y su carpeta `0700` | Que otro usuario del PC envíe avisos |
| Ciclo de vida | Se borra al parar, sustituye el de un agente que no se cerró bien y no quita el de otro en marcha | Que `notify` deje de funcionar tras un corte |
| Cliente callado | No bloquea a los demás y se corta solo | Un programa colgado que deja sin avisos |

## `test_reglas.py`: rutas de las reglas de alerta

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| CRUD | Crear, editar, listar y borrar; `404` si la regla ya no existe | Una regla que no se guarda como se pidió |
| Validación | Datos fuera de rango, disco sin partición o partición en otra métrica dan `422` (10 casos); la temperatura puede pasar de 100 | Reglas que nunca avisarían o que avisarían sin parar |
| Sesión | Las cuatro rutas dan `401` sin token | Reglas editables sin iniciar sesión |

## `test_notas.py`: notas del espacio compartido

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| CRUD | Crear, editar, listar y borrar; editar cambia la fecha y el tipo, pero no el origen | Datos que no se guardan |
| Dos lados | Una nota creada en el PC se ve desde la API; si los dos editan la misma, queda el último cambio | Que la TUI y la app no vean lo mismo |
| Listado | La última modificada, primero; la búsqueda no distingue mayúsculas y toma `%` y `_` como texto | Una búsqueda que devuelve de más |
| Tipo | 13 textos con y sin enlaces, también con `ñ` y puntuación | Que el agente y la app no coincidan en qué es un enlace |
| Validación | Vacía, solo espacios, demasiado larga, nula o con un texto no válido da `422`; cabe la longitud máxima | Notas vacías o un error `500` |
| Errores | `404 nota_desconocida` si ya no existe; sin sesión, `401` | Una ruta abierta, o un error que la app confunda con un agente antiguo |
| Base de datos anterior | Recibe la tabla sin perder datos | Un agente que no arranca al actualizar |

## `test_vigilancia_service.py`: comprobación de las reglas

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Métricas | Cada una mide lo suyo y el aviso lleva la regla, lo medido y el límite | Comparar una regla de disco con otra partición |
| Sin aviso | Valor igual al umbral, regla desactivada, partición desmontada o sin sensor (6 casos) | Avisos falsos |
| Tiempos | La duración cuenta solo si se cumple seguida; el aviso no se repite antes de tiempo aunque la regla deje de cumplirse un momento; editar la regla empieza de cero | Avisar por un pico o llenar el historial |
| Borrado | Los avisos de una regla borrada se conservan | Perder historial |
| Hilo real | Un fallo se deshace y no detiene la vigilancia; la primera lectura de CPU se descarta | Quedarse sin alertas o avisar por un 0 % falso |

## `test_eventos.py`: envío de avisos al móvil

| Grupo | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Primera vez | No llega el historial anterior; después llegan los nuevos, también los guardados desde otra conexión | Una avalancha de avisos antiguos al emparejar |
| Pendientes | Al volver llegan los que faltan, por orden y sin repetir; ni los leídos ni los borrados; si son muchos, los últimos | Avisos perdidos o repetidos |
| Otra base de datos | Un id que el agente no ha usado recibe todo | No volver a avisar tras reinstalar el agente |
| Sesión | Sin ella, `401`; si se cierra, se desempareja o caduca con el WebSocket abierto, se corta con su motivo (3 casos) | Un móvil que sigue recibiendo avisos, o que no sabe por qué dejó de hacerlo |
| Mensajes de la app | Se descartan sin cortar la conexión | Un corte por un mensaje inesperado |
| Desconexión | Espera a que termine la consulta en marcha antes de cerrar la conexión a SQLite | Que el agente se caiga al desconectarse el móvil |

## `test_exportacion.py`: exportaciones

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Datos | El JSON no lleva tablas de seguridad ni el hash de la contraseña, y solo lo puede leer el usuario | Un archivo en el escritorio con datos de acceso |
| Tabla nueva | Cada tabla del esquema está en la lista de exportadas o en la de excluidas | Que una tabla futura se exporte sin haberlo decidido |
| Estructura | Los archivos `.sql` crean una base de datos idéntica; los vacíos lo explican | Una exportación que no se puede volver a usar |
| Destino | El escritorio de `user-dirs.dirs`, o la carpeta personal si no está definido o no existe | Archivos que no aparecen donde se buscan |
| Mismo minuto | No sobrescribe la exportación anterior | Perder una exportación |

## `test_tui_historial.py`: últimas acciones y base de datos

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Orden y formato | Lo más reciente primero; un comando con corchetes o varias líneas se ve entero; cada estado muestra su resultado (3 casos) | Comandos interpretados como formato de Textual |
| Actualización | Una ejecución nueva aparece sola en el panel | Una tabla congelada |
| Tablas | Salen todas las del esquema, con sus datos al día al volver a entrar y los textos largos recortados | Una sección que dice que no hay tablas |
| Límite | Solo se leen las últimas filas; el total es el real | Una pantalla lenta con mucho historial |
| Datos que dan acceso | Los tres hashes y el identificador de una solicitud de login no se ven | Enseñar un secreto al mostrar la pantalla |
| Exportar | Las dos teclas crean sus archivos y dicen dónde | Teclas que no hacen nada |
| Fallo al escribir | Avisa del error | Que la TUI se cierre |

## `test_tui_notas.py`: ventana «Notas»

| Test | Qué comprueba | Qué fallo detecta |
|---|---|---|
| Ver | Salen las notas del móvil, con sus corchetes tal cual | Una nota interpretada como formato de Textual |
| Añadir | La nota se guarda con origen `pc` y sale la primera | Una nota que no llega al móvil |
| No válida | Vacía, solo espacios o demasiado larga: avisa y conserva lo escrito (3 casos) | Perder el texto o cerrar la TUI |
| Cancelar | `Esc` no guarda nada | Notas a medias |
| Caracteres de control | No llegan a la terminal | Una nota que da órdenes a la terminal del PC |
| Sin cuenta | La tecla no hace nada | Una nota sin dueño |
