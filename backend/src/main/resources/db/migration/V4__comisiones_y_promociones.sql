-- V4: comisión por reserva completada y promoción de lanzamiento con subsidios.
-- Toda cifra es configurable desde el panel de administración; aquí solo van los valores
-- iniciales acordados (ver docs/negocio.md).

ALTER TABLE bookings
    ADD COLUMN completed_at   timestamptz,
    -- Se fijan una sola vez al completar; después no se recalculan.
    ADD COLUMN commission_bp  integer CHECK (commission_bp BETWEEN 0 AND 10000),
    ADD COLUMN commission_crc bigint  CHECK (commission_crc >= 0),
    ADD COLUMN subsidized     boolean NOT NULL DEFAULT false,
    ADD COLUMN subsidy_crc    bigint  NOT NULL DEFAULT 0 CHECK (subsidy_crc >= 0),
    ADD COLUMN promotion_id   uuid;

CREATE TABLE promotions (
    id                     uuid PRIMARY KEY,
    name                   varchar(120) NOT NULL,
    active                 boolean      NOT NULL DEFAULT false,
    starts_on              date         NOT NULL,
    ends_on                date         NOT NULL,
    max_businesses         integer      NOT NULL CHECK (max_businesses >= 0),
    max_per_business_month integer      NOT NULL CHECK (max_per_business_month >= 0),
    max_per_month          integer      NOT NULL CHECK (max_per_month >= 0),
    max_total              integer      NOT NULL CHECK (max_total >= 0),
    subsidy_budget_crc     bigint       NOT NULL CHECK (subsidy_budget_crc >= 0),
    launch_budget_crc      bigint       NOT NULL CHECK (launch_budget_crc >= 0),
    created_at             timestamptz  NOT NULL DEFAULT now(),
    updated_at             timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT promotions_dates CHECK (ends_on >= starts_on)
);

ALTER TABLE bookings
    ADD CONSTRAINT bookings_promotion_fk FOREIGN KEY (promotion_id) REFERENCES promotions (id);

CREATE TABLE promotion_businesses (
    promotion_id uuid        NOT NULL REFERENCES promotions (id),
    business_id  uuid        NOT NULL REFERENCES businesses (id),
    joined_at    timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (promotion_id, business_id)
);

-- Promoción de lanzamiento: 5 barberías fundadoras, 3 meses, DEUNA cubre el 8 %.
-- Queda INACTIVA: el administrador fija fechas, inscribe a las fundadoras y la activa.
INSERT INTO promotions (id, name, active, starts_on, ends_on, max_businesses,
                        max_per_business_month, max_per_month, max_total,
                        subsidy_budget_crc, launch_budget_crc)
VALUES ('6f1c2a3e-0000-4000-8000-000000000001', 'Lanzamiento: barberías fundadoras', false,
        CURRENT_DATE, (CURRENT_DATE + INTERVAL '3 months' - INTERVAL '1 day')::date,
        5, 16, 80, 240, 80000, 100000);

CREATE INDEX bookings_completed_idx ON bookings (business_id, completed_at)
    WHERE status = 'COMPLETED';
