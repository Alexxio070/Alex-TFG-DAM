# Sysmote (agente)

Agente de [Sysmote](https://github.com/Alexxio070/Alex-TFG-DAM) para tu PC Linux: mide el sistema, expone una API protegida con login y trae una interfaz de terminal (`sysmote`) para configurarlo. Se maneja desde la app Android de Sysmote, por la red local o, desde fuera de casa, por un túnel [iroh](https://www.iroh.computer/) sin abrir puertos en el router.

> **Proyecto en desarrollo (beta).** Todavía no se ha auditado y solo se ha probado en un móvil físico (Xiaomi Redmi 13C, Android 15). Úsalo solo para probar.

## Requisitos

- Linux de 64 bits (glibc 2.28 o superior) y Python 3.11 o superior. El binding de iroh solo publica paquetes para Linux.
- systemd, solo para dejar el agente en marcha como servicio.
- `tmux` 3.2 o superior para la terminal remota y, solo para verla también en una ventana del PC, una terminal gráfica (kitty, Konsole…). Se instalan con el gestor de paquetes de tu distribución.
- La app Android de Sysmote. Por ahora se compila desde el repositorio; las instrucciones están en el [README del proyecto](https://github.com/Alexxio070/Alex-TFG-DAM#readme).

## Instalación

Con `pipx` (recomendado):

```bash
pipx install sysmote
sysmote
```

Con `pip`, dentro de un entorno virtual (las distribuciones modernas no permiten `pip install` fuera de uno):

```bash
python3 -m venv ~/.local/share/sysmote/venv
~/.local/share/sysmote/venv/bin/pip install sysmote
~/.local/share/sysmote/venv/bin/sysmote
```

## Uso

| Comando | Qué hace |
|---|---|
| `sysmote` | Abre la interfaz de terminal y, si no hay ya un agente en marcha, lo arranca hasta que sales |
| `sysmote serve` | Ejecuta el agente sin interfaz; es lo que arranca el servicio |
| `sysmote notify "mensaje"` | Envía un aviso al móvil desde cualquier script. Para que llegue como notificación, activa «Recibir avisos» en los Ajustes de la app |
| `sysmote --help` | Muestra la ayuda |

El agente abre HTTPS en el puerto 8443 (toda la red local), un HTTP interno solo en `127.0.0.1:8444` y el túnel iroh.

### Conectar la app

1. Abre la TUI: si no hay ningún móvil conectado, la ventana **Emparejar el móvil** sale sola (también con la tecla `e`). Muestra un código de registro de un solo uso que caduca a los 10 minutos, junto a la dirección, la huella del certificado y el identificador de iroh.
2. En la app, pulsa **Escanear QR** y apunta a la pantalla del PC. Si prefieres escribir los datos, usa **Conectar con el agente**:
   - **Por red local:** modo **Local**, con la dirección que muestra la TUI (por ejemplo, `192.168.1.20:8443`) y la huella. El cortafuegos del PC debe permitir el puerto 8443.
   - **Desde cualquier red, por iroh:** modo **iroh**, con el identificador. Para probarlo, apaga el Wi-Fi del móvil y usa los datos.
3. Regístrate en la app con el código (si escaneaste el QR, no lo pide), un usuario y una contraseña (mínimo 5 caracteres, un número y una mayúscula).

### Dejarlo en marcha como servicio

> La versión 0.1.0 de PyPI es anterior a la terminal, las acciones rápidas, los avisos, las notas y el servicio: no tiene `sysmote serve` ni `sysmote notify`. Hasta la siguiente versión, instala el agente desde una copia del repositorio: `pipx install ./agent`.

En la TUI, la tecla `s` abre la ventana del servicio. **Instalar servicio** crea un servicio de systemd de tu usuario, sin root ni sudo: arranca al iniciar sesión y se reinicia si falla. Con **Arrancar sin iniciar sesión** (*linger*) arranca al encender el PC. El registro se ve con `journalctl --user -u sysmote`.

**Quitar servicio** lo para y lo borra, sin tocar la cuenta; hazlo antes de desinstalar el agente. La app no recibe ningún aviso: si quieres que olvide el equipo, pulsa antes «Desemparejar» en sus Ajustes.

## Seguridad

- Sin sesión solo responden `/estado`, `/registro`, `/login` y `/login/solicitud/{id}` (consultar y cancelar); `/docs` y `/openapi.json` están desactivados.
- Por red local la conexión va por HTTPS con la huella del certificado fijada en la app. Por iroh va cifrada con el propio cifrado de iroh.
- Contraseñas con Argon2, tokens de sesión opacos y revocables, y límite de intentos de login por cuenta.

## Más información

El diseño completo, el contrato de la API y la documentación de la TUI están en la [carpeta `doc/`](https://github.com/Alexxio070/Alex-TFG-DAM/tree/main/doc) del repositorio.

## Licencia

[GNU GPL v3.0](https://www.gnu.org/licenses/gpl-3.0.html) (solo esa versión).
