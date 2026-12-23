# Ideas de Futuro: Sysmote (después del TFG)

Este documento recoge las funciones descartadas del alcance del TFG y las ideas para seguir desarrollando la app una vez presentado. No forma parte de la planificación del TFG.

**Por qué se descartaron:** el TFG se centra en la administración remota ("funciones que tienen sentido cuando no estás delante del PC"). Muchas de las ideas de aquí solo tienen sentido estando cerca del equipo, y encajarían en un futuro **modo cercanía**.

**Dificultad estimada:** 🟢 fácil · 🟡 media · 🔴 difícil

---

## 1. Modo cercanía (LAN, estando cerca del PC)

Un modo adicional de la app, pensado para cuando estás en la misma habitación o la misma red. Convierte la app en un mando para el PC, y solo se muestra cuando el PC está en la red local.

### Control multimedia 🟢
- Play/pausa, pista anterior y siguiente, volumen general, título, artista y carátula de lo que suena.
- Funciona con cualquier reproductor compatible con **MPRIS2** (Spotify, VLC, navegadores…) a través de D-Bus.
- Nota técnica: la especificación da la carátula como una URL (`mpris:artUrl`), que puede ser un archivo local (`file://`) o una dirección http(s). Si es local, el agente tendría que servirla por HTTP.

### Mezclador de volumen por aplicación 🟡
- Ajustar el volumen de cada aplicación por separado (por ejemplo, bajar la música sin tocar la llamada).
- Cambiar la salida de audio (altavoces o auriculares).
- Vía PipeWire (librería `pulsectl` o comando `pactl`).

### Batería de periféricos 🟢
- Nivel de batería de ratones, teclados y auriculares inalámbricos vía **UPower** por D-Bus.
- Limitación: no todos los dispositivos Bluetooth informan de su batería.

### Abrir enlaces en el PC 🟢
- Enviar una URL o una búsqueda desde el móvil y abrirla en el navegador del PC (`xdg-open`).
- Requiere que el agente conozca las variables de la sesión gráfica (`WAYLAND_DISPLAY`/`DISPLAY`).

### Notificaciones del móvil al escritorio 🟢
- Enviar avisos desde el móvil que aparezcan en el escritorio del PC (especificación Desktop Notifications por D-Bus).

---

## 2. Archivos y ampliaciones del espacio compartido

*(El espacio compartido de notas de texto y enlaces entre el móvil y el PC sí forma parte del TFG, fase 8, desde el 12/10/2026. Aquí queda lo que se dejó fuera.)*

### Explorador y transferencia de archivos 🟡
- Navegar por el sistema de archivos del PC desde el móvil, descargar archivos al móvil y subirlos al PC (por ejemplo, a la carpeta de descargas del usuario).
- Los permisos los aplica el sistema operativo; si algo requiere root, la app avisa de que hay que usar la terminal (el agente nunca usa `sudo`).
- Hay que normalizar y validar cada ruta para evitar accesos fuera de lo permitido.
- Referencia: LocalSend (transferencia de archivos en Flutter).

### Imágenes en el espacio compartido 🟡 *(aún pensándolo)*
- Subir imágenes desde el móvil y verlas en el PC (y al revés), con un tamaño máximo.
- **Retos:** almacenamiento en el agente, previsualización y límites de tamaño.
- Si se decide incluirlas en el TFG, irían en la fase 8 junto al resto del espacio compartido.

### Otras ampliaciones del espacio compartido 🟢🟡
- Opción "Compartir con…" de Android para enviar texto o enlaces al espacio compartido desde otras apps.
- Fijar notas y caducidad automática. *(Copiar una nota al portapapeles de un toque ya está en el TFG.)*
- Fusión de cambios cuando los dos lados editan la misma nota (en el TFG se guarda el último cambio).
- Actualización al momento de las notas por el canal de eventos (en el TFG se actualizan al abrir la pantalla o al recargar).

---

## 3. Personalización del escritorio (ricing) 🟡

- Cambiar fondo de pantalla, esquema de color, tema global y cursor de KDE Plasma desde el móvil (`plasma-apply-wallpaperimage`, `plasma-apply-colorscheme`, `plasma-apply-lookandfeel`, scripting de plasmashell por D-Bus).
- Galería de temas con previsualización.
- Generación de paletas a partir del fondo (Pywal, Matugen) y aplicación en caliente.

---

## 4. Más entornos y plataformas

### Otros escritorios y gestores de ventanas 🟡
- GNOME (`gsettings`), Hyprland, Sway, i3 (swww, Waybar, Polybar, feh).
- Diseño recomendado: detectar el entorno con `$XDG_CURRENT_DESKTOP` y usar un "adaptador" por entorno (patrón estrategia).

### iOS 🔴
- Flutter permite compilar para iOS con la misma base de código.
- Requiere Mac con Xcode. Para probar en un iPhone propio basta un Apple ID gratuito, con límites: los perfiles caducan a los 7 días (hay que recompilar y reinstalar), como máximo 3 apps por dispositivo y 3 dispositivos. La cuenta de desarrollador de pago es necesaria para distribuir la app y para las capacidades avanzadas.
- iOS es muy restrictivo con las conexiones en segundo plano, lo que afecta a las notificaciones.

### Multi-dispositivo 🟡 *(muy a futuro, pendiente de investigar)*
- Varios móviles emparejados con el mismo PC, y un móvil con varios PCs.
- Lista de dispositivos con nombre, fecha de emparejamiento, último acceso y botón de revocar.
- Exigiría rediseñar varias piezas. Técnicamente es posible, pero está por investigar cómo se comportarían con varios móviles a la vez la terminal (sesiones y ventanas en el PC) y las notas (ediciones simultáneas).

### Publicación en tiendas 🟢🟡
- Google Play (cuenta de desarrollador y revisión) y F-Droid.
- En Google Play, las cuentas personales nuevas deben hacer antes una prueba cerrada con al menos 12 testers durante 14 días seguidos.
- Verificación de desarrolladores de Android: en 2027 se extiende a todo el mundo y a todas las apps instaladas en dispositivos Android certificados, también las que se distribuyen fuera de Google Play. Para publicar en F-Droid o repartir el APK de las releases habrá que registrar al desarrollador y la app (Android Developer Console). Para estudiantes existe una cuenta de distribución limitada: hasta 20 dispositivos, sin documento de identidad ni tasa de registro.
- *Pendiente de revisión: cómo afecta a la distribución del APK del TFG.*
- Paquetes nativos del agente: AUR, `.deb`, `.rpm`.

---

## 5. Terminal

### Temas de la terminal 🟢
*(Si no se completa en el TFG.)*
- Paletas configurables, importación de los colores del esquema del PC y varias fuentes.

### Integración con la shell (*shell integration*) 🟡
- Saber en qué carpeta está la terminal, dónde empieza y termina cada comando y si terminó bien o mal (secuencias OSC 7 y OSC 133).
- Permitiría, por ejemplo, abrir el explorador de archivos (si se llega a hacer, ver sección 2) en la carpeta actual o notificar automáticamente cuando termine un comando largo sin escribir `sysmote notify`.
- Requiere configuración específica por shell.

### Alternativas al multiplexor de terminal 🟡
*(tmux y las pestañas con sesiones reales ya están implementados, fase 5.)*
- Zellij como alternativa a tmux.

### Cliente de sesiones propio, sin tmux 🟢 *(muy largo plazo)*
- Sustituir tmux por un gestor de sesiones propio en el agente: PTY propio por sesión, buffer circular de salida y un cliente (`sysmote attach`) que ejecuta la ventana del PC.
- Objetivo: **eliminar la dependencia de tmux** en el PC.
- Contrapartida: más código y mantenimiento; hay que reimplementar lo que tmux ya ofrece, y las sesiones no sobrevivirían a un reinicio del agente salvo que se diseñe expresamente.
- Detalle en `../terminal/01-que-es-y-como-funciona.md` §7.

---

## 6. Acceso y seguridad

### Desbloqueo biométrico de la app 🟢
- Pedir huella o PIN del móvil al abrir la app o antes de acciones peligrosas (terminal, apagar).
- Reduce el riesgo residual de robo del móvil desbloqueado identificado en el modelo de amenazas.

### 2FA opcional (TOTP) 🟢
- Segunda capa opcional para quien la quiera, sin hacerla obligatoria.

### Modo sin sesión mejorado 🟡
- Con *linger*, ofrecer desde la TUI la instalación guiada de la regla de polkit para permitir apagar y reiniciar sin sesión activa, explicando el riesgo.
- Relacionado con la decisión pendiente de investigar en `07-resumen-decisiones-y-contexto.md` §3.8: si el Módulo C de energía necesita esta regla para funcionar sin sesión activa.

### Recuperar la contraseña sin estar en el PC 🟡
- Hoy no hay «¿olvidaste tu contraseña?»: sin acceso al PC no se puede recuperar una cuenta. Tres variantes, con sus costes:
  - *Código de recuperación:* se muestra una sola vez al registrar (se guarda solo su hash) y permite restablecer la contraseña desde la app. Debilita el modelo, porque entra sin pasar por el PC, y se pierde si se pierde el código.
  - *Comando local* (`sysmote reset-password`): se ejecuta por SSH o en el PC. Simple, pero exige acceso al PC.
  - *Aprobación desde la TUI:* como el login actual; exige estar en el PC.

### Control de energía 🟡
- Apagar, reiniciar, suspender, hibernar y bloquear la sesión desde el móvil, vía systemd-logind (D-Bus).
- Quedó fuera del TFG el 27/11/2026: una vez apagado el PC no se puede volver a encender desde el móvil, sin sesión activa polkit puede denegarlo (hace falta una regla manual con sudo) y hibernar suele no estar configurado. Mientras tanto, el usuario puede crear una acción rápida con `systemctl poweroff`, y la app avisa de que no podrá volver a encenderlo.

### Wake-on-LAN 🔴
- Encender el PC apagado desde el móvil.
- Solo funciona desde la misma red, salvo que otro dispositivo encendido (router, Raspberry Pi) reenvíe el paquete. Requiere activarlo en la BIOS y también en la tarjeta de red desde el sistema (por ejemplo, `WakeOnLan=magic` en systemd.link).

### Conexión iroh menos dependiente del relé 🟡
- La app conecta con el identificador del agente, sin su relé ni direcciones; si el relé no está disponible, una conexión nueva no se establece.
- Incluir la URL del relé en el QR quitaría la dependencia del servicio que busca la dirección del agente (sigue habiendo relé).
- Guardar en la app la última dirección que funcionó y probarla primero ayudaría en reconexiones cortas, si la dirección no ha cambiado.
- Sin un punto de encuentro (relé, puerto abierto o IPv6 sin NAT) no hay una primera conexión directa desde fuera.

### Relé iroh propio 🟡
- Guía y configuración para usar un relé propio en lugar de los públicos, para quien quiera independencia total o más ancho de banda. La documentación de iroh indica que los relés públicos son para desarrollo y pruebas, no para producción.

---

## 7. Monitorización avanzada

### Historial de métricas 🟡
- Guardar métricas en el tiempo (SQLite) y mostrar gráficas de horas o días.
- Exportar ese histórico a un archivo de texto desde un botón de la TUI (como las exportaciones de la fase 5, pero para métricas en vez de para la BD de acciones/notas).

### Más fuentes de datos 🟡
- GPU (uso y VRAM, NVIDIA y AMD), red (tráfico por interfaz), estado de servicios systemd, contenedores Docker/Podman.

### Alertas más completas 🟢🟡
*(Las reglas de alerta básicas con CRUD desde la app ya forman parte del TFG, fase 6.)*
- Silenciar alertas por horario ("no molestar").
- Alertas cuando un servicio systemd falla.
- Reglas combinadas (por ejemplo, CPU alta **y** temperatura alta).

---

## 8. Otras ideas

### Capturas de pantalla remotas 🟡
- Ver qué hay en la pantalla del PC sin control remoto completo. En Wayland requiere pasar por el portal de capturas.

### Widgets de Android 🟡
- Widget en la pantalla de inicio con el estado del PC y botones rápidos.

### Acciones rápidas avanzadas 🟡
*(Las acciones rápidas con grupos, ejecuciones e historial ya forman parte del TFG, fase 5.)*
- Parámetros al ejecutar (por ejemplo, pedir un nombre de rama antes de lanzar `git checkout`).
- Tiempo máximo y carpeta de trabajo por acción, y estadísticas y filtros del historial (estaban en el diseño inicial; fuera del TFG desde el 23/12/2026).
- Programar ejecuciones (a una hora o de forma periódica, con temporizadores de systemd).
- Encadenar acciones (ejecutar B solo si A termina bien).
- Exportar e importar acciones para compartirlas entre equipos.
