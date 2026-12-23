"""Lo ejecuta tmux cuando termina el comando de una acción rápida (ver `ejecucion_service`)."""

import sys
from contextlib import closing

from sysmote import database
from sysmote.services import ejecucion_service


def main() -> None:
    """Apunta el final de la ejecución de la terminal recibida como argumento."""
    with closing(database.connect()) as connection:
        ejecucion_service.terminar(connection, sys.argv[1])


if __name__ == "__main__":
    main()
