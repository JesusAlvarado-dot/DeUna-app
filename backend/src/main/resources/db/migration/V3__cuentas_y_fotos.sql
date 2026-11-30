-- V3: verificación de correo, recuperación de contraseña, aceptación de términos,
-- eliminación de cuenta y fotos almacenadas en un servicio externo.

ALTER TABLE users
    ADD COLUMN email_verified_at timestamptz,
    ADD COLUMN accepted_terms_at timestamptz,
    ADD COLUMN deleted_at        timestamptz;

-- Tokens de un solo uso. Se guarda solo el hash SHA-256: el token en claro viaja únicamente
-- en el enlace del correo.
CREATE TABLE auth_tokens (
    id         uuid PRIMARY KEY,
    user_id    uuid        NOT NULL REFERENCES users (id),
    purpose    varchar(20) NOT NULL CHECK (purpose IN ('VERIFY_EMAIL', 'RESET_PASSWORD')),
    token_hash varchar(64) NOT NULL UNIQUE,
    expires_at timestamptz NOT NULL,
    used_at    timestamptz,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX auth_tokens_user_idx ON auth_tokens (user_id, purpose);

-- Identificador de la imagen en el proveedor (para poder borrarla).
ALTER TABLE business_photos ADD COLUMN storage_key varchar(300);
