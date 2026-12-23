"""Enganche en vivo a una sesión de tmux, con su modo control (`tmux -C`).

En modo control tmux entrega la salida del programa tal cual y contesta las órdenes por el mismo
canal y en orden. Por eso se sabe qué salida es anterior al historial capturado y cuál posterior:
no se repite ni se pierde ninguna línea. Con `tmux attach` en un PTY sí se duplicaban.
"""

import asyncio
import contextlib
import re
from collections.abc import AsyncIterator

from sysmote.repositories.tmux_repository import orden_tmux

# Estado del programa que la captura de texto no incluye: variable de tmux y secuencia que lo repone.
_MODOS = {
    "keypad_cursor_flag": b"\x1b[?1h",
    "keypad_flag": b"\x1b=",
    "mouse_standard_flag": b"\x1b[?1000h",
    "mouse_button_flag": b"\x1b[?1002h",
    "mouse_all_flag": b"\x1b[?1003h",
    "mouse_sgr_flag": b"\x1b[?1006h",
    "bracket_paste_flag": b"\x1b[?2004h",
}
_POSICION = ("alternate_on", "history_size", "cursor_x", "cursor_y", "cursor_flag")
_ESTADO = ",".join(f"#{{{variable}}}" for variable in (*_POSICION, *_MODOS))
_BYTES_POR_ORDEN = 1024
_LINEA_MAXIMA = 4 * 1024 * 1024
_ESCAPE = re.compile(rb"\\([0-7]{3})")


class SesionTerminada(Exception):
    """tmux ha soltado este enganche: la sesión se ha cerrado o el cliente iba muy retrasado."""


def _sin_escapes(salida: bytes) -> bytes:
    """Deshace el formato de `%output`, que escribe los bytes de control en octal (`\\033`)."""
    return _ESCAPE.sub(lambda escape: bytes([int(escape[1], 8)]), salida)


def _pantalla(estado: bytes, captura: list[bytes], principal: list[bytes]) -> bytes:
    """Monta lo que hay que escribir en una terminal vacía para que quede como la sesión.

    Args:
        estado: valores de `_ESTADO`, separados por comas.
        captura: historial y pantalla visible.
        principal: pantalla normal que hay debajo de un programa a pantalla completa.
    """
    alternativa, historial, columna, fila, cursor, *modos = estado.split(b",")
    lineas_historial = int(historial)
    if alternativa == b"1":
        partes = [
            b"\r\n".join(captura[:lineas_historial] + principal),
            b"\x1b[0m\x1b[?1049h\x1b[H",
            b"\r\n".join(captura[lineas_historial:]),
        ]
    else:
        partes = [b"\r\n".join(captura)]
    partes.append(b"\x1b[0m\x1b[%d;%dH" % (int(fila) + 1, int(columna) + 1))
    partes += [
        secuencia
        for activo, secuencia in zip(modos, _MODOS.values(), strict=True)
        if activo == b"1"
    ]
    if cursor == b"0":
        partes.append(b"\x1b[?25l")
    return b"".join(partes)


class Enganche:
    """Un cliente de tmux conectado a una sesión; soltarlo no cierra la sesión."""

    def __init__(self, terminal_id: str, proceso: asyncio.subprocess.Process) -> None:
        self._destino = f"={terminal_id}:"
        self._proceso = proceso
        self._pantalla_inicial = b""

    @classmethod
    async def abrir(cls, terminal_id: str, columnas: int, filas: int) -> "Enganche":
        """Se engancha a la sesión con ese tamaño y captura su pantalla y su historial.

        Todo antes de devolver el enganche: una tecla que llegara entre estas órdenes mezclaría su
        respuesta con las de la captura.

        Raises:
            SesionTerminada: si la sesión se cierra mientras tanto.
        """
        proceso = await asyncio.create_subprocess_exec(
            *orden_tmux("-C", "attach-session", "-t", f"={terminal_id}"),
            stdin=asyncio.subprocess.PIPE,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.DEVNULL,
            limit=_LINEA_MAXIMA,
        )
        enganche = cls(terminal_id, proceso)
        try:
            await enganche._respuesta()
            await enganche.redimensionar(columnas, filas)
            await enganche._respuesta()
            enganche._pantalla_inicial = await enganche._capturar()
        except BaseException:
            await enganche.soltar()
            raise
        return enganche

    async def _capturar(self) -> bytes:
        # En una sola orden, para que entre las tres respuestas no se cuele ninguna salida.
        await self._ordenar(
            f"display-message -p -t {self._destino} '{_ESTADO}' ; "
            f"capture-pane -p -e -N -S - -t {self._destino} ; "
            f"capture-pane -p -e -N -q -a -t {self._destino}"
        )
        [estado], captura, principal = [await self._respuesta() for _ in range(3)]
        return _pantalla(estado, captura, principal)

    async def _ordenar(self, orden: str) -> None:
        self._proceso.stdin.write(orden.encode() + b"\n")
        with contextlib.suppress(ConnectionError):
            await self._proceso.stdin.drain()

    async def _linea(self) -> bytes:
        linea = await self._proceso.stdout.readline()
        if not linea or linea.startswith(b"%exit"):
            raise SesionTerminada
        return linea.removesuffix(b"\n")

    async def _respuesta(self) -> list[bytes]:
        """Espera la siguiente respuesta de tmux a una orden y devuelve sus líneas."""
        while not (inicio := await self._linea()).startswith(b"%begin "):
            pass
        # La marca de cierre repite los números de la de inicio: una línea del historial que
        # empiece por «%end» no se confunde con ella.
        numeros = inicio.removeprefix(b"%begin ")
        lineas = []
        while (linea := await self._linea()) not in (b"%end " + numeros, b"%error " + numeros):
            lineas.append(linea)
        return lineas

    async def redimensionar(self, columnas: int, filas: int) -> None:
        """Cambia el tamaño de la terminal, como al redimensionar una ventana."""
        await self._ordenar(f"refresh-client -C {columnas}x{filas}")

    async def teclear(self, datos: bytes) -> None:
        """Envía al programa lo que se ha tecleado, byte a byte y sin interpretarlo."""
        for inicio in range(0, len(datos), _BYTES_POR_ORDEN):
            trozo = datos[inicio : inicio + _BYTES_POR_ORDEN].hex(" ")
            await self._ordenar(f"send-keys -t {self._destino} -H {trozo}")

    async def salida(self) -> AsyncIterator[bytes]:
        """Devuelve la pantalla con su historial y sigue con la salida en vivo.

        Raises:
            SesionTerminada: cuando tmux suelta el enganche.
        """
        yield self._pantalla_inicial
        while True:
            linea = await self._linea()
            if linea.startswith(b"%output "):
                yield _sin_escapes(linea.split(b" ", 2)[2])

    async def soltar(self) -> None:
        """Desengancha el cliente; la sesión sigue en marcha."""
        with contextlib.suppress(ProcessLookupError):
            self._proceso.terminate()
        await self._proceso.wait()
