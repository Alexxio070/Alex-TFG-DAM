"""Tema y hoja de estilos de la TUI."""

from textual.theme import Theme

TEMA = Theme(
    name="sysmote",
    primary="#1FB5A5",
    accent="#7EE787",
    success="#4EC170",
    warning="#E3B341",
    error="#E5534B",
    foreground="#E6EDF3",
    background="#0D1117",
    surface="#0D1117",
    panel="#161B22",
    dark=True,
)
GRIS = "#8B949E"

CSS = """
.tarjeta {
    border: round $foreground 25%;
    border-title-color: $accent;
    border-title-style: bold;
    padding: 0 1;
    text-wrap: nowrap;
    text-overflow: ellipsis;
}

Footer { background: $panel; }

ModalScreen { align: center middle; }

.ventana {
    width: 72;
    max-width: 100%;
    height: auto;
    max-height: 100%;
    border: round $primary;
    border-title-color: $accent;
    border-title-style: bold;
    padding: 1 2;
}

.botones { height: auto; margin-top: 1; }

Button, Button.-error {
    height: 1;
    min-width: 0;
    border: none;
    padding: 0 1;
    margin-right: 2;
    background: $foreground 12%;
    color: $foreground;
    text-style: none;
}
Button:hover { background: $foreground 22%; }
Button:focus {
    background: $primary;
    background-tint: transparent;
    color: $background;
    text-style: bold;
}
Button.-error:focus { background: $error; }

Switch, Switch:focus { height: 1; border: none; padding: 0; background: $foreground 12%; }
Switch > .switch--slider { color: $foreground 60%; background: $foreground 12%; }
Switch.-on > .switch--slider { color: $success; }
Switch:focus > .switch--slider { background: $primary 40%; }

Input { border: round $foreground 25%; background: transparent; }
Input:focus { border: round $primary; background-tint: transparent; }

TextArea { border: round $foreground 25%; background: transparent; }
TextArea:focus { border: round $primary; }
"""
