# Sysmote — especificación de la TUI

Aplicación de terminal (Textual, Python) para vigilar el agente de un vistazo y gestionar el
emparejamiento con la app Android, la seguridad y el servicio.

**Origen:** boceto inicial aportado por alex, con un banner, cuatro secciones y subpestañas.
**Rediseñada el 24/12/2026** como panel de una sola vista.

## Criterio

Una TUI se usa sin fricciones: la información útil se ve toda a la vez, y solo se pulsa una tecla o
se cambia de vista para lo que se usa poco. Por eso no hay menú, pestañas ni botones de navegación.

## Panel (pantalla principal)

| Tarjeta | Qué muestra |
|---|---|
| **Agente** | IP en la LAN; estado de los servidores (LAN e iroh); situación del servicio systemd; si el agente arranca a mano, con la sesión o con el PC |
| **Móvil** | Dispositivo con la sesión abierta, desde cuándo, última petición y caducidad. Solo hay uno: el agente admite una sesión a la vez |
| **Seguridad** | Nombre de la cuenta, intentos fallidos seguidos, lo que queda de bloqueo y la huella del certificado abreviada |
| **Últimas acciones** | Las 200 últimas ejecuciones de acciones rápidas (tabla `ejecucion`): cuándo, resultado, nombre, duración o error, y comando. Se recorre con las flechas |
| **Terminales** | Cuántas hay abiertas de las 6 posibles y cuánto llevan. El agente no sabe qué se ejecuta en ellas |
| **Últimos accesos** | Los 50 últimos intentos de login: cuándo, si entró y desde dónde |

- El punto de estado es verde (bien), ámbar (en curso o aviso), rojo (fallo) o gris (cancelada).
- Las horas de hoy salen como `hh:mm` y las de otros días como `dd/mm`.
- Un acceso desde `127.0.0.1` sale como «iroh / USB»: por los dos caminos llega desde el propio PC.
- Si el agente lo lleva el servicio u otra TUI, solo se sabe que está en marcha, no el estado de
  cada servidor.
- Cabe en 80×24. Con más sitio se ven más filas y el comando completo.

## Teclas

El pie solo muestra las que se pueden usar en cada momento.

| Tecla | Qué hace | Cuándo aparece |
|---|---|---|
| `e` | Abre la ventana de emparejamiento | Siempre |
| `d` | Desempareja el móvil, con confirmación: la app olvida el equipo en su siguiente petición (`401 desemparejado`) | Con una sesión abierta |
| `c` | Cambia la contraseña | Con la cuenta creada |
| `x` | Cierra la sesión, con confirmación: para volver a entrar hay que escribir la contraseña. Cierra también las terminales y lo que se ejecute en ellas | Con una sesión abierta |
| `n` | Abre las notas compartidas con el móvil | Con la cuenta creada |
| `s` | Abre la ventana del servicio | Siempre |
| `b` | Abre la base de datos | Siempre |
| `q` | Sale | Siempre |
| `r` | Pone a cero los intentos fallidos y levanta el bloqueo. Borra también esos intentos de «Últimos accesos» | Con intentos fallidos |

`Esc` cierra cualquier ventana. En los diálogos se elige con las flechas e `Intro`, y el foco empieza
siempre en la opción que no cambia nada.

## Ventanas

### Emparejar el móvil
- **Se abre sola al arrancar si no hay ningún móvil con sesión**, y se cierra sola cuando entra.
- QR de emparejamiento (bloques `▀ ▄ █`, negro sobre blanco para que se lea con cualquier tema) y, al
  lado, los mismos datos en texto para escribirlos a mano: dirección, huella del certificado,
  identificador iroh, código de registro y el URI del contrato
  (`sysmote://emparejar?v=1&dir=…&huella=…&iroh=…[&codigo=…]`).
- **Sin cuenta**, al abrirla genera el certificado TLS si falta y abre el registro: un código de un
  solo uso (16 caracteres en base32, caduca a los 10 minutos), del que solo se guarda el hash. **La
  cuenta no se crea en la TUI:** la crea la app con `POST /registro` y ese código. Al caducar no se
  renueva solo: `n` genera otro.
- **Con cuenta** es el QR de volver a emparejar, sin código.
- El QR mide unas 30 filas: en terminales más bajas la ventana hace scroll.

### Cambiar contraseña
Se escribe dos veces, con `Intro` para pasar de una a otra y para cambiarla. Si es débil (mínimo 5
caracteres, un número y una mayúscula) muestra los motivos. Guarda el hash Argon2, cierra la sesión
y las terminales, y levanta el bloqueo por intentos fallidos.

### Otro móvil quiere entrar
Si se inicia sesión en otro móvil mientras hay una abierta, la TUI pregunta si cerrarla y dejarlo
pasar. **Aparece en cualquier pantalla.** Como sale sin haber pulsado nada, no tiene atajos de letra y
el foco empieza en «No»: una tecla suelta no puede dejar entrar a nadie. Si la solicitud caduca o
se cancela en el móvil, se quita sola. La sesión abierta no se cierra al aceptar, sino cuando el otro
móvil entra. Contrato: `contrato-api-fase3.md`.

### Notas
Las notas del espacio compartido ([`notas.md`](notas.md)), con la última modificada primero: cuándo se
cambió, si se creó en el móvil o en el PC, y el texto entero. Se leen al entrar y al añadir una.
- **Solo ver y añadir.** Editar, borrar y buscar se hace desde la app.
- `a` abre un cuadro de texto de varias líneas; `Ctrl+S` guarda y `Esc` cancela. Si la nota está vacía o
  pasa de 10 000 caracteres, lo dice y no se pierde lo escrito.
- Los caracteres de control no se muestran: una secuencia de escape en una nota daría órdenes a la
  terminal del PC. Lo mismo en «Últimas acciones» y en «Base de datos».

### Servicio
- Situación del servicio, si arranca solo, si el agente responde y qué dependencias faltan (`tmux` o
  una terminal gráfica; no impide instalar).
- **Instalar servicio** y **Quitar servicio**: gestionan el servicio systemd de usuario
  (`~/.config/systemd/user/sysmote.service`, sin root ni sudo) que ejecuta `sysmote serve`.
- Instalar para antes los servidores de la propia TUI, porque los puertos son fijos; mientras tanto la
  ventana no se puede cerrar. El servicio arranca al iniciar sesión y systemd lo reinicia a los 5
  segundos si falla. La unidad ejecuta el mismo comando con el que se abrió la TUI.
- Quitar pide confirmación. No borra la cuenta ni otros datos, y tampoco cambia el *linger*. La app
  **no recibe ningún aviso**: el diálogo recomienda pulsar antes «Desemparejar» en la app.
- Interruptor **Arrancar sin iniciar sesión** (*linger*, opcional): con él, el agente arranca al
  encender el PC y sigue activo al cerrar la sesión. Afecta a todos los servicios del usuario.

### Base de datos
Solo para consultar: no se puede editar ni borrar nada. Se lee al entrar, no cada segundo, para no
mover lo que se está leyendo.
- **Todas las tablas** del esquema real, una debajo de otra. Cada una con su número de filas, las
  propiedades de sus columnas (tipo, clave primaria, no nulo, por defecto) y sus 50 últimas filas, la
  más reciente primero, con los textos recortados a 40 caracteres.
- Los datos que dan acceso salen como `••••`: los hashes de la contraseña, de los tokens y del
  código de registro, y el identificador de una solicitud de login.
- `d` exporta los datos y `e` la estructura (ver `01-memoria-tecnica.md` §6.3). Una notificación dice
  dónde ha quedado el archivo, o por qué no se ha podido exportar.

## Comportamiento

- Los datos se leen cada segundo de la base de datos SQLite en `~/.local/share/sysmote/sysmote.db`, y
  la situación del servicio cada 10 segundos. Las rutas están en `agent/sysmote/rutas.py`.
- **El comando `sysmote` abre la TUI y arranca el agente**: HTTPS en `0.0.0.0:8443` para la LAN,
  HTTP en `127.0.0.1:8444` como puerto interno y el túnel iroh que reenvía a ese puerto. Al salir
  de la TUI se paran. Si un servidor no arranca (por ejemplo, un puerto ocupado) la TUI lo avisa
  con una notificación a los 2 segundos y los demás siguen funcionando. Si el túnel iroh falla, se
  reinicia solo a los 5 segundos.
- **Si ya hay un agente en marcha** (el servicio, un `sysmote serve` u otra TUI), la TUI no arranca
  otro: lo detecta al abrirse porque algo escucha en `127.0.0.1:8444`. Al salir no se para.
- La TUI y la API **solo se comunican por la base de datos SQLite**, cada una con su propia
  conexión: no hay socket entre ellas.

### Historial de comandos de terminal

**Descartado el 23/12/2026.** El agente no guarda ni registra lo que se teclea en la terminal, porque
ahí se escriben también contraseñas (`../documentos-generales-del-proyecto/07-resumen-decisiones-y-contexto.md`
§3.3).

## Colores

- Tema propio (`agent/sysmote/tui/estilo.py`): fondo oscuro, turquesa para lo activo y verde claro para
  títulos y teclas. No se usan los 16 colores ANSI de la terminal: con una paleta personalizada
  algunos resultaron casi ilegibles.
- La fuente es la de la propia terminal.

## Pendiente

- Quitar servicio: el agente podría avisar a la app conectada antes de pararse, para que olvide el
  equipo (`contrato-api-fase3.md`, «Desemparejar», «Quitar el servicio»).
- El escáner del QR en la app llega con la fase 7; hasta entonces los datos se escriben a mano.
