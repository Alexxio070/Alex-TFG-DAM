# Problemas encontrados y cómo se resolvieron

Los problemas de la terminal remota, todos del 23/12/2026. Los tres primeros se vieron en los prototipos, antes de escribir el código definitivo; los tres últimos, al usarla desde el móvil.

## 1. El historial se repetía al reengancharse

**Síntoma:** en el prototipo con `tmux attach` dentro de un PTY, que era el diseño inicial, al volver se repetían 23 líneas de 6000. Además, la app se quedaba sin historial con scroll.

**Causa:** la captura del historial y la salida en vivo llegaban por canales distintos, sin forma de saber qué iba antes. Y `tmux attach` usa la pantalla alternativa, que no guarda historial.

**Solución:** el modo control de tmux (`tmux -C`), donde las respuestas y la salida llegan por el mismo canal y en orden (`02-implementacion.md` §1).

## 2. Reiniciar el agente mataba las terminales

**Causa:** systemd termina todos los procesos del grupo del servicio al pararlo, y el servidor de tmux nacía dentro de él.

**Solución:** tmux arranca con `systemd-run --user --scope`, en su propio grupo. Probado con reinicios y con `kill -9` al agente.

## 3. Cerrar el escritorio cerraba también las terminales

**Causa:** cerrar la ventana del PC debe terminar la sesión, pero al caerse el escritorio la ventana también se cierra. Un gancho de tmux no distingue los dos casos.

**Solución:** al terminar la ventana, systemd ejecuta `cierre_ventana.py`, que espera 1 s y cierra la sesión solo si el escritorio sigue respondiendo.

## 4. El prompt salía con texto de más

**Síntoma:** el título de la ventana aparecía escrito junto al prompt en la app.

**Causa:** dentro de tmux, zsh con algunas configuraciones envía el título con una secuencia (`ESC k título ESC \`) que `xterm.dart` 4.0.0 no conoce, y lo escribe como texto.

**Solución:** `TitleFilter` quita esas secuencias de la salida, aunque lleguen partidas entre dos mensajes.

## 5. Dos respuestas a la misma pregunta

**Causa:** programas como `vim` preguntan a la terminal su tipo o la posición del cursor. tmux ya contesta, pero `xterm.dart` también lo hace, y su respuesta aparecería escrita en el shell.

**Solución:** la app reconoce esas respuestas automáticas (`isTerminalReply`) y no las envía.

## 6. Un *stream* de iroh se abre aunque la conexión esté muerta

**Causa:** abrir un *stream* no falla cuando la conexión ya no existe al otro lado. La app creería estar conectada y no volvería a conectar.

**Solución:** si el agente no contesta nada en 3 s, `IrohSocket` da la conexión por perdida y la cierra; el siguiente intento abre otra.

## 7. La terminal no se abría con el agente instalado

**Síntoma:** con la app nueva ya en el móvil, no se podía abrir ninguna terminal.

**Causa:** en el PC estaba en marcha el `sysmote` instalado, anterior a la terminal, que responde 404 a esas rutas.

**Solución:** no era un fallo del código. La app y el agente se actualizan juntos; con un agente antiguo, la app avisa: «Actualiza el agente del PC para usar esta función».

## 8. La ventana del PC se llenaba de puntos

**Síntoma:** en la ventana del PC, la terminal ocupaba una esquina y el resto estaba lleno de puntos.

**Causa:** la terminal tiene el tamaño del móvil (33×11 en ese momento), y tmux rellena así lo que sobra de una ventana más grande.

**Solución:** la opción `fill-character` de tmux con un espacio. Se fija con `-q`, para que una versión de tmux que no la tenga la ignore en vez de fallar. El borde y el tamaño no cambian: con el tamaño del PC, el móvil recibiría líneas más anchas que su pantalla.

## 9. `btop` no cabe en el móvil

**Síntoma:** «Terminal size too small», con 33×11 disponibles y 80×24 necesarios.

**Causa:** es un requisito de `btop` (1.4.8) con sus cuatro paneles, no de Sysmote. Tamaños comprobados en un tmux aparte:

| Paneles | Arranca en |
|---|---|
| Procesos | 46×30 |
| Memoria y red | 46×30 |
| CPU y procesos | 60×30 |
| Los cuatro | 80×24; no en 60×40 |

**Solución:** se da por resuelto (23/12/2026), porque es un ajuste de `btop` y no de Sysmote: una configuración aparte que muestre menos paneles, con el teclado oculto y una letra más pequeña. Los tamaños se comprobaron en el PC, no en el móvil.

```bash
echo 'shown_boxes = "proc"' > ~/.config/btop/movil.conf
btop -c ~/.config/btop/movil.conf
```
