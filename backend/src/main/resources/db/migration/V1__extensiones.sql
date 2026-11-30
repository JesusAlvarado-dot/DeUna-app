-- V1: extensiones base.
-- btree_gist permite la restricción de exclusión que impide reservas solapadas
-- (mismo barbero, rangos de tiempo que se cruzan). Es "trusted" desde PostgreSQL 13:
-- el dueño de la base puede crearla sin ser superusuario.
--
-- PostGIS queda pendiente (ver docs/adr/ADR-002): la cercanía se calcula hoy con
-- la fórmula de Haversine sobre latitud/longitud.
CREATE EXTENSION IF NOT EXISTS btree_gist;
