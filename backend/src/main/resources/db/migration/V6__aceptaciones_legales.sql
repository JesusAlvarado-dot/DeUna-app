-- V6: constancia de qué versión de los textos legales aceptó cada persona.
--  * Clientes: versión de los Términos y la Política de privacidad aceptada al registrarse.
--  * Dueños de establecimientos: fecha y versión de los Términos para establecimientos.
-- Las versiones son fechas (AAAA-MM-DD) definidas en cr.deuna.api.legal.LegalVersions.

ALTER TABLE users
    ADD COLUMN accepted_terms_version varchar(20),
    ADD COLUMN business_terms_accepted_at timestamptz,
    ADD COLUMN business_terms_version varchar(20);

-- Quien se registró antes de esta versión aceptó la primera publicación de los textos.
UPDATE users SET accepted_terms_version = '2026-11-30' WHERE accepted_terms_at IS NOT NULL;
