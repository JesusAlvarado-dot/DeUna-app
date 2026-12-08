-- V7: salones de uñas (manicuristas) como segunda categoría activa.
--  * Se activa la categoría "unas" (ya existía, inactiva, desde V2).
--  * Tipos de servicio propios de uñas, para comparar entre salones y para "De una".

UPDATE categories SET active = true, name = 'Uñas', icon = 'back_hand' WHERE slug = 'unas';

ALTER TABLE services DROP CONSTRAINT IF EXISTS services_kind_check;
ALTER TABLE services
    ADD CONSTRAINT services_kind_check CHECK (kind IN (
        -- Barberías
        'CORTE', 'FADE', 'CORTE_BARBA', 'BARBA', 'NINO',
        -- Uñas
        'MANICURA', 'SEMIPERMANENTE', 'ACRILICAS', 'PEDICURA', 'MANI_PEDI',
        -- Cualquier categoría
        'OTRO'));
