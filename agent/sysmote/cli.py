"""Comando `sysmote`: sin argumentos abre la TUI; `sysmote serve` ejecuta el agente sin ella."""

import signal
import time

import typer

app = typer.Typer(add_completion=False)


@app.callback(invoke_without_command=True)
def abrir_tui(contexto: typer.Context) -> None:
    """Agente de Sysmote. Sin ningún comando, abre la interfaz de terminal."""
    if contexto.invoked_subcommand is None:
        from sysmote.tui.app import main

        main()


@app.command()
def serve() -> None:
    """Ejecuta el agente sin interfaz; es lo que arranca el servicio de systemd."""
    from sysmote.server import Servidores

    # systemd para el servicio con SIGTERM: así se atiende igual que Ctrl+C.
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    servidores = Servidores()
    servidores.iniciar()
    try:
        while True:
            for nombre in ("https", "interno"):
                estado = servidores.estado()[nombre]
                if estado.startswith("error"):
                    # Al salir con error, systemd vuelve a intentarlo.
                    typer.echo(f"{nombre}: {estado}", err=True)
                    raise typer.Exit(1)
            time.sleep(1)
    except KeyboardInterrupt:
        pass
    finally:
        servidores.detener()
