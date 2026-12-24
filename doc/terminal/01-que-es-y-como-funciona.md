# Qué es y cómo funciona

## 1. La idea

Desde la app se usa la shell real del PC, con sus alias, variables y prompt. **La sesión es del agente, no de la conexión:** la app pide una terminal, el agente la crea y la app se engancha a ella para ver la salida y teclear. Si la app se cierra, pasa a segundo plano o pierde la red, la sesión y lo que se ejecute en ella siguen en el PC.

Es una decisión del 14/10/2026. El diseño anterior ligaba la terminal a la conexión del móvil, y el comando se cortaba al desconectar.

## 2. Las piezas

```
App (xterm.dart)  ◄── WebSocket ──►  Agente  ◄── tmux -C (modo control) ──►  Sesión de tmux  ◄── tmux attach ──►  Ventana del PC
                                                                              (shell $SHELL -l)                   (opcional)
```

| Pieza | Qué hace |
|---|---|
| **Sesión de tmux** | Contiene el shell del usuario y lo que ejecute. No depende de ninguna ventana ni conexión: es lo que permite que el comando sobreviva |
| **Enganche** | Un cliente de tmux que lleva la salida al WebSocket y las teclas al shell. Soltarlo no cierra la sesión |
| **Pestaña** | Una terminal en la app. Cada una tiene su sesión, con su carpeta, sus variables y sus procesos |
| **Ventana del PC** (opcional) | La terminal gráfica del usuario, conectada a la misma sesión. Se activa en Ajustes y viene desactivada |

El agente usa un servidor de tmux propio (`tmux -L sysmote`) y no lee el `~/.tmux.conf` del usuario, así que nunca ve ni toca sus otras sesiones de tmux.

## 3. Ciclo de vida

| Evento | Qué ocurre |
|---|---|
| Se entra en Terminal | La app pregunta qué sesiones siguen abiertas en el PC y recupera **todas**, una por pestaña |
| No hay ninguna | Terminal vacía con el aviso «Toca para abrir una terminal en tu PC». No se crea nada hasta el primer toque o tecla |
| Se abre una pestaña | El agente crea la sesión y, si el ajuste está activado, su ventana en el PC |
| La app se cierra, va a segundo plano o pierde la red | **Nada**: la sesión sigue. Al volver, la app recibe la pantalla con su historial |
| Se cierra la sesión de usuario en la app | Se sueltan los enganches; las terminales siguen en el PC |
| Se cambia la contraseña o se pulsa «Cerrar todas las sesiones» en la TUI | Se cierran **todas** las terminales y lo que se ejecute en ellas |
| Se escribe `exit` (o Ctrl+D) | La sesión termina y desaparecen la pestaña y la ventana del PC |
| Se cierra la pestaña (×) | La app lo confirma y el agente cierra la sesión y su ventana |
| Se cierra la ventana del PC | La sesión termina. Si lo que termina es el escritorio, sigue |
| Se reinicia el agente | **Nada**: tmux corre fuera del servicio `sysmote` |
| Pasa el tiempo | **Nada**: no hay caducidad por inactividad |
| Se cierra la sesión del usuario en el PC | **Sin probar.** Sin *linger*, systemd debería terminar también las sesiones de tmux |

Ejemplos: una actualización del sistema no queda a medias porque el móvil pierda cobertura, y un servidor lanzado en primer plano sigue en marcha mientras no se cierre su terminal.

## 4. Qué hace falta en el PC

| Requisito | Para qué | Si falta |
|---|---|---|
| `tmux` 3.2 o posterior | Las sesiones. La 3.2, según su registro de cambios, añade `ignore-size`, que usa la ventana del PC; solo se ha ejecutado la 3.8a | No hay terminal: la app avisa |
| systemd de usuario | Arrancar tmux fuera del servicio y abrir la ventana | No hay terminal |
| Escritorio iniciado y una terminal gráfica | Solo la ventana del PC | La terminal funciona igual, solo en la app |

`pipx` no instala `tmux`: se instala con el gestor de paquetes de la distribución. La TUI avisa si falta al instalar el servicio y al consultar su estado.

## 5. Límites

- **Un solo tamaño.** Una terminal tiene una única cuadrícula de filas y columnas, y manda la del móvil. En una ventana del PC más grande, tmux marca el borde y el resto queda vacío; cuando el móvil se desengancha, la ventana recupera su tamaño.
- **Programas que piden un tamaño mínimo.** Pueden no caber en el móvil: `btop` con sus cuatro paneles pide 80×24 (ver `03-problemas-y-soluciones.md` §9).
- **Seis terminales a la vez**, tanto en el agente como en la app.
- **Historial de 10 000 líneas** por sesión.
- **Fuente del sistema Android:** los iconos de prompts como Starship pueden verse como cuadros.
- **Lo tecleado durante un corte se descarta**, para que no se ejecute más tarde a ciegas.

## 6. Seguridad

- Todas las rutas y el WebSocket exigen la sesión iniciada. Si se revoca o caduca con una terminal abierta, el agente la corta en un máximo de 5 s, sin cerrarla en el PC.
- La terminal tiene los permisos del usuario del PC, nunca más: el agente no usa root ni sudo. Si el usuario escribe una orden con `sudo`, es su shell quien pide la contraseña.
- **No se guarda ni se registra lo que se teclea**, porque ahí se escriben también contraseñas.

## 7. A muy largo plazo: sin tmux

Para eliminar la dependencia, el agente podría tener su propio gestor de sesiones: un PTY por sesión, un buffer circular de salida y un cliente (`sysmote attach <id>`) para la ventana del PC. Se ganaría no depender de tmux, a cambio de más código y de que las sesiones no sobrevivirían a un reinicio del agente salvo que se diseñe expresamente. Queda fuera del TFG por plazo (`../documentos-generales-del-proyecto/06-ideas-de-futuro.md` §5).
