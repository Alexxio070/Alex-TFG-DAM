-- Esquema de la base de datos del agente (~/.local/share/sysmote/sysmote.db).
-- database.py lo aplica en cada conexión: CREATE TABLE IF NOT EXISTS no toca las tablas que ya existen.
-- El agente ejecuta PRAGMA foreign_keys = ON en cada conexión (ver database.py);
-- sin eso SQLite ignora las claves foráneas (REFERENCES).

CREATE TABLE IF NOT EXISTS usuario (
    id INTEGER PRIMARY KEY,
    nombre_usuario TEXT NOT NULL UNIQUE,
    hash_contrasena TEXT NOT NULL,
    creado_en TEXT NOT NULL
);

-- El agente tiene una sola cuenta: con este índice la base de datos rechaza una segunda aunque
-- dos registros lleguen a la vez.
CREATE UNIQUE INDEX IF NOT EXISTS usuario_unico ON usuario ((nombre_usuario IS NOT NULL));

CREATE TABLE IF NOT EXISTS sesion (
    id INTEGER PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    hash_token TEXT NOT NULL UNIQUE,
    dispositivo TEXT NOT NULL,
    creado_en TEXT NOT NULL,
    caduca_en TEXT NOT NULL,
    ultimo_acceso TEXT NOT NULL,
    revocada INTEGER NOT NULL DEFAULT 0,
    motivo_revocacion TEXT
);

CREATE TABLE IF NOT EXISTS intento_login (
    id INTEGER PRIMARY KEY,
    usuario_id INTEGER REFERENCES usuario(id),
    nombre_usuario TEXT NOT NULL,
    origen TEXT NOT NULL,
    fecha TEXT NOT NULL,
    exito INTEGER NOT NULL
);

-- Efímera: la solicitud de login pendiente cuando ya hay otra sesión activa.
-- El id es el valor aleatorio de 32 bytes de GET /login/solicitud/{id}, no un
-- autoincremental (contrato de la fase 3, §2).
CREATE TABLE IF NOT EXISTS solicitud_login (
    id TEXT PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    dispositivo TEXT NOT NULL,
    creada TEXT NOT NULL,
    estado TEXT NOT NULL DEFAULT 'pendiente',
    caduca_en TEXT NOT NULL
);

-- Efímera: el código de registro de un solo uso que la TUI genera en la
-- configuración inicial. Solo se guarda su SHA-256; el código en claro se
-- muestra únicamente en la TUI.
CREATE TABLE IF NOT EXISTS codigo_registro (
    id INTEGER PRIMARY KEY,
    hash_codigo TEXT NOT NULL UNIQUE,
    creado TEXT NOT NULL,
    caduca_en TEXT NOT NULL,
    usado INTEGER NOT NULL DEFAULT 0
);

-- `usuario_id` relaciona las acciones con la cuenta; como solo hay una, las consultas no lo filtran.
-- `orden` es la posición en la cuadrícula: los grupos y las acciones sin grupo comparten la misma
-- secuencia, y las acciones de un grupo llevan la suya.
CREATE TABLE IF NOT EXISTS grupo (
    id INTEGER PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    nombre TEXT NOT NULL COLLATE NOCASE,
    color INTEGER NOT NULL,
    orden INTEGER NOT NULL,
    creado_en TEXT NOT NULL,
    UNIQUE (usuario_id, nombre)
);

CREATE TABLE IF NOT EXISTS accion_rapida (
    id INTEGER PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    grupo_id INTEGER REFERENCES grupo(id) ON DELETE CASCADE,
    nombre TEXT NOT NULL COLLATE NOCASE,
    comando TEXT NOT NULL,
    icono TEXT NOT NULL,
    confirmar INTEGER NOT NULL,
    orden INTEGER NOT NULL,
    creado_en TEXT NOT NULL,
    actualizado_en TEXT NOT NULL
);

-- El nombre no se repite dentro de un grupo. SQLite considera distintos todos los NULL, así que
-- las acciones sin grupo se comparan como si estuvieran en el grupo 0.
CREATE UNIQUE INDEX IF NOT EXISTS accion_nombre_unico
    ON accion_rapida (usuario_id, COALESCE(grupo_id, 0), nombre);

-- `comando` guarda el que se ejecutó, aunque la acción se edite después. `notificar`, si hay
-- que guardar un aviso cuando termine.
CREATE TABLE IF NOT EXISTS ejecucion (
    id INTEGER PRIMARY KEY,
    accion_id INTEGER NOT NULL REFERENCES accion_rapida(id) ON DELETE CASCADE,
    terminal_id TEXT NOT NULL UNIQUE,
    comando TEXT NOT NULL,
    inicio TEXT NOT NULL,
    fin TEXT,
    estado TEXT NOT NULL DEFAULT 'en_curso',
    codigo_salida INTEGER,
    salida TEXT,
    notificar INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS ejecucion_accion ON ejecucion (accion_id);

-- `particion` es el punto de montaje que vigila una regla de disco; en las demás es nulo.
CREATE TABLE IF NOT EXISTS regla_alerta (
    id INTEGER PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    nombre TEXT NOT NULL,
    metrica TEXT NOT NULL,
    particion TEXT,
    operador TEXT NOT NULL,
    umbral REAL NOT NULL,
    duracion_seg INTEGER NOT NULL,
    cooldown_seg INTEGER NOT NULL,
    activa INTEGER NOT NULL DEFAULT 1,
    creado_en TEXT NOT NULL
);

-- AUTOINCREMENT: un id no se repite aunque se vacíe el historial, porque el móvil pide los avisos
-- posteriores al último que recibió. Un aviso se conserva aunque se borre lo que lo causó.
CREATE TABLE IF NOT EXISTS notificacion (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    origen TEXT NOT NULL,
    regla_id INTEGER REFERENCES regla_alerta(id) ON DELETE SET NULL,
    ejecucion_id INTEGER REFERENCES ejecucion(id) ON DELETE SET NULL,
    titulo TEXT NOT NULL,
    mensaje TEXT NOT NULL,
    fecha TEXT NOT NULL,
    leida INTEGER NOT NULL DEFAULT 0
);

-- `tipo` (texto o enlace) lo calcula el agente al guardar. `origen` es dónde se creó la nota y no
-- cambia al editarla.
CREATE TABLE IF NOT EXISTS nota (
    id INTEGER PRIMARY KEY,
    usuario_id INTEGER NOT NULL REFERENCES usuario(id),
    tipo TEXT NOT NULL,
    contenido TEXT NOT NULL,
    origen TEXT NOT NULL,
    creado_en TEXT NOT NULL,
    actualizado_en TEXT NOT NULL
);
