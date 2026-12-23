"""Lo ejecuta systemd cuando termina la ventana del PC de una sesión (ver `ventana_service`).

Cerrar la ventana cierra la sesión. Pero la ventana también termina si se cae el escritorio o si no
llega a abrirse, y en esos casos la sesión debe seguir.
"""

import os
import sys
import time

from sysmote.repositories import tmux_repository
from sysmote.services import ventana_service

ESPERA_ESCRITORIO_SEGUNDOS = 1


def main() -> None:
    """Cierra la sesión recibida como argumento si la ventana se cerró con el escritorio en pie."""
    if os.environ.get("EXIT_STATUS") != "0":
        return
    # Al salir del escritorio, las ventanas pueden terminar un instante antes que él.
    time.sleep(ESPERA_ESCRITORIO_SEGUNDOS)
    if ventana_service.hay_escritorio():
        tmux_repository.cerrar(sys.argv[1])


if __name__ == "__main__":
    main()
