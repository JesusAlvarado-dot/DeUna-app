-- V5: lo que hace distinto agendar con DEUNA.
--  * Tipo de servicio común entre negocios ("De una": primer espacio libre cerca).
--  * Recordatorios y confirmación de asistencia; registro de ausencias (NO_SHOW).
--  * Lista de espera cuando un horario está lleno.
--  * Notificaciones dentro de la app.

ALTER TABLE services
    ADD COLUMN kind varchar(20) NOT NULL DEFAULT 'OTRO'
        CHECK (kind IN ('CORTE', 'FADE', 'CORTE_BARBA', 'BARBA', 'NINO', 'OTRO'));

ALTER TABLE bookings
    ADD COLUMN attendance_confirmed_at timestamptz,
    ADD COLUMN reminder_day_sent_at    timestamptz,
    ADD COLUMN reminder_soon_sent_at   timestamptz;

-- Nuevo estado NO_SHOW: el cliente no llegó. No genera comisión ni subsidio.
ALTER TABLE bookings DROP CONSTRAINT bookings_status_check;
ALTER TABLE bookings ADD CONSTRAINT bookings_status_check CHECK (status IN
    ('HELD', 'PENDING', 'CONFIRMED', 'COMPLETED', 'CANCELLED', 'REJECTED', 'EXPIRED', 'NO_SHOW'));

-- La cita a la que no llegó el cliente sigue ocupando su tiempo (ya pasó).
ALTER TABLE bookings DROP CONSTRAINT bookings_no_overlap;
ALTER TABLE bookings ADD CONSTRAINT bookings_no_overlap EXCLUDE USING gist (
    staff_id WITH =,
    tstzrange(starts_at, ends_at, '[)') WITH &&
) WHERE (status IN ('HELD', 'PENDING', 'CONFIRMED', 'COMPLETED', 'NO_SHOW'));

CREATE INDEX bookings_reminders_idx ON bookings (starts_at) WHERE status = 'CONFIRMED';

CREATE TABLE notifications (
    id         uuid PRIMARY KEY,
    user_id    uuid         NOT NULL REFERENCES users (id),
    type       varchar(40)  NOT NULL,
    title      varchar(160) NOT NULL,
    body       varchar(500) NOT NULL,
    link       varchar(300),
    read_at    timestamptz,
    created_at timestamptz  NOT NULL DEFAULT now()
);

CREATE INDEX notifications_user_idx ON notifications (user_id, created_at DESC);

CREATE TABLE waitlist_entries (
    id          uuid PRIMARY KEY,
    customer_id uuid        NOT NULL REFERENCES users (id),
    business_id uuid        NOT NULL REFERENCES businesses (id),
    service_id  uuid        NOT NULL REFERENCES services (id),
    staff_id    uuid REFERENCES staff (id),
    day         date        NOT NULL,
    from_minute integer     NOT NULL CHECK (from_minute BETWEEN 0 AND 1439),
    to_minute   integer     NOT NULL CHECK (to_minute BETWEEN 1 AND 1440),
    status      varchar(20) NOT NULL CHECK (status IN ('ACTIVE', 'NOTIFIED', 'CANCELLED', 'EXPIRED')),
    created_at  timestamptz NOT NULL DEFAULT now(),
    notified_at timestamptz,
    CONSTRAINT waitlist_window CHECK (to_minute > from_minute)
);

CREATE INDEX waitlist_active_idx ON waitlist_entries (business_id, day) WHERE status = 'ACTIVE';
CREATE INDEX waitlist_customer_idx ON waitlist_entries (customer_id, status);
