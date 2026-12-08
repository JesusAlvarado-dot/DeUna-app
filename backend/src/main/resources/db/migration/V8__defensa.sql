-- Defensa: sesiones revocables, bloqueo de cuentas por intentos fallidos, registro de eventos de
-- seguridad y bloqueo de IPs. Ver docs/seguridad.md.

-- Cada JWT lleva la versión de sesión del usuario (claim "sv"). Subirla invalida todas sus
-- sesiones: cambiar o restablecer la contraseña, "cerrar sesión en todos lados", eliminar la cuenta.
ALTER TABLE users ADD COLUMN session_version integer NOT NULL DEFAULT 0;

-- Intentos fallidos de acceso por correo. Se guarda el SHA-256 del correo normalizado (no el
-- correo) y se cuenta igual exista o no la cuenta, para no revelar qué correos están registrados.
CREATE TABLE login_attempts (
    email_hash      char(64) PRIMARY KEY,
    failures        integer NOT NULL,
    last_failure_at timestamptz NOT NULL,
    locked_until    timestamptz
);

CREATE TABLE security_events (
    id          bigserial PRIMARY KEY,
    occurred_at timestamptz NOT NULL,
    kind        varchar(40) NOT NULL,
    severity    varchar(10) NOT NULL CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    ip          varchar(64),
    method      varchar(10),
    path        varchar(300),
    user_id     uuid,
    detail      varchar(500)
);
CREATE INDEX security_events_occurred_idx ON security_events (occurred_at DESC);
CREATE INDEX security_events_ip_idx ON security_events (ip, occurred_at DESC);

-- IPs bloqueadas. times_blocked sirve para escalar la duración si la IP reincide.
CREATE TABLE ip_blocks (
    ip            varchar(64) PRIMARY KEY,
    blocked_until timestamptz NOT NULL,
    reason        varchar(200) NOT NULL,
    times_blocked integer NOT NULL DEFAULT 1,
    created_at    timestamptz NOT NULL,
    updated_at    timestamptz NOT NULL
);
