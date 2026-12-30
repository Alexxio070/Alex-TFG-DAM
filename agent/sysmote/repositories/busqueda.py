"""Búsqueda de texto con `LIKE`, común a los repositorios."""


def patron(texto: str | None) -> str | None:
    """Convierte la búsqueda en un patrón de LIKE que toma `%` y `_` como texto normal.

    La consulta debe llevar `ESCAPE '\\'`.
    """
    if texto is None:
        return None
    for caracter in ("\\", "%", "_"):
        texto = texto.replace(caracter, f"\\{caracter}")
    return f"%{texto}%"
