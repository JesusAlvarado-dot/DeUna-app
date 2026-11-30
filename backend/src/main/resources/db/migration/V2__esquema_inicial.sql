-- V2: usuarios, categorías, establecimientos, servicios, personal, horarios,
-- reservas (con retención temporal), reseñas verificadas y favoritos.
-- Convenciones: dinero en colones enteros (BIGINT), tiempo en timestamptz (UTC),
-- horarios en minutos desde la medianoche en hora de Costa Rica, días ISO (1 = lunes).

CREATE TABLE users (
    id            uuid PRIMARY KEY,
    email         varchar(254) NOT NULL UNIQUE,
    password_hash varchar(100) NOT NULL,
    full_name     varchar(120) NOT NULL,
    phone         varchar(30),
    role          varchar(20)  NOT NULL
        CHECK (role IN ('CUSTOMER', 'BUSINESS_OWNER', 'STAFF', 'ADMIN')),
    created_at    timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT users_email_lowercase CHECK (email = lower(email))
);

CREATE TABLE categories (
    slug     varchar(40) PRIMARY KEY,
    name     varchar(60) NOT NULL,
    icon     varchar(40) NOT NULL,
    active   boolean     NOT NULL DEFAULT false,
    position integer     NOT NULL DEFAULT 0
);

INSERT INTO categories (slug, name, icon, active, position) VALUES
    ('barberia',      'Barberías',          'content_cut',   true,  1),
    ('salon-belleza', 'Salones de belleza', 'face',          false, 2),
    ('unas',          'Uñas',               'back_hand',     false, 3),
    ('spa',           'Spas',               'spa',           false, 4),
    ('lavacar',       'Lavacar',            'local_car_wash', false, 5),
    ('taller',        'Talleres',           'build',         false, 6);

CREATE TABLE businesses (
    id            uuid PRIMARY KEY,
    owner_id      uuid         NOT NULL REFERENCES users (id),
    category_slug varchar(40)  NOT NULL REFERENCES categories (slug),
    name          varchar(120) NOT NULL,
    description   varchar(2000),
    phone         varchar(30),
    address       varchar(250) NOT NULL,
    district      varchar(80),
    canton        varchar(80),
    province      varchar(80),
    latitude      double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude     double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    status        varchar(20)  NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('PENDING', 'ACTIVE', 'SUSPENDED')),
    rating_sum    integer      NOT NULL DEFAULT 0 CHECK (rating_sum >= 0),
    rating_count  integer      NOT NULL DEFAULT 0 CHECK (rating_count >= 0),
    accent_hue    integer      NOT NULL DEFAULT 12 CHECK (accent_hue BETWEEN 0 AND 359),
    created_at    timestamptz  NOT NULL DEFAULT now(),
    deleted_at    timestamptz
);

CREATE INDEX businesses_owner_idx ON businesses (owner_id) WHERE deleted_at IS NULL;
CREATE INDEX businesses_geo_idx ON businesses (latitude, longitude) WHERE deleted_at IS NULL;

CREATE TABLE business_photos (
    id          uuid PRIMARY KEY,
    business_id uuid         NOT NULL REFERENCES businesses (id),
    -- Nulo mientras no exista el servicio de almacenamiento de imágenes (pendiente).
    url         varchar(500),
    caption     varchar(120) NOT NULL,
    position    integer      NOT NULL DEFAULT 0
);

CREATE INDEX business_photos_business_idx ON business_photos (business_id, position);

CREATE TABLE business_hours (
    id           uuid PRIMARY KEY,
    business_id  uuid    NOT NULL REFERENCES businesses (id),
    day_of_week  integer NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    open_minute  integer NOT NULL CHECK (open_minute BETWEEN 0 AND 1439),
    close_minute integer NOT NULL CHECK (close_minute <= 1440),
    CONSTRAINT business_hours_range CHECK (close_minute > open_minute),
    CONSTRAINT business_hours_one_per_day UNIQUE (business_id, day_of_week)
);

CREATE TABLE services (
    id               uuid PRIMARY KEY,
    business_id      uuid         NOT NULL REFERENCES businesses (id),
    name             varchar(120) NOT NULL,
    description      varchar(500),
    duration_minutes integer      NOT NULL CHECK (duration_minutes BETWEEN 5 AND 480),
    price_crc        bigint       NOT NULL CHECK (price_crc >= 0),
    active           boolean      NOT NULL DEFAULT true,
    position         integer      NOT NULL DEFAULT 0,
    created_at       timestamptz  NOT NULL DEFAULT now(),
    deleted_at       timestamptz
);

CREATE INDEX services_business_idx ON services (business_id) WHERE deleted_at IS NULL;

CREATE TABLE staff (
    id           uuid PRIMARY KEY,
    business_id  uuid         NOT NULL REFERENCES businesses (id),
    user_id      uuid REFERENCES users (id),
    display_name varchar(80)  NOT NULL,
    specialty    varchar(120),
    bio          varchar(500),
    active       boolean      NOT NULL DEFAULT true,
    position     integer      NOT NULL DEFAULT 0,
    created_at   timestamptz  NOT NULL DEFAULT now(),
    deleted_at   timestamptz
);

CREATE INDEX staff_business_idx ON staff (business_id) WHERE deleted_at IS NULL;

CREATE TABLE bookings (
    id               uuid PRIMARY KEY,
    business_id      uuid         NOT NULL REFERENCES businesses (id),
    staff_id         uuid         NOT NULL REFERENCES staff (id),
    service_id       uuid         NOT NULL REFERENCES services (id),
    customer_id      uuid         NOT NULL REFERENCES users (id),
    -- Copias al momento de reservar: si el negocio cambia el precio, la reserva no cambia.
    service_name     varchar(120) NOT NULL,
    staff_name       varchar(80)  NOT NULL,
    price_crc        bigint       NOT NULL CHECK (price_crc >= 0),
    duration_minutes integer      NOT NULL CHECK (duration_minutes > 0),
    starts_at        timestamptz  NOT NULL,
    ends_at          timestamptz  NOT NULL,
    status           varchar(20)  NOT NULL CHECK (status IN
        ('HELD', 'PENDING', 'CONFIRMED', 'COMPLETED', 'CANCELLED', 'REJECTED', 'EXPIRED')),
    hold_expires_at  timestamptz,
    notes            varchar(500),
    created_at       timestamptz  NOT NULL DEFAULT now(),
    updated_at       timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT bookings_range CHECK (ends_at > starts_at),
    CONSTRAINT bookings_hold_needs_expiry CHECK (status <> 'HELD' OR hold_expires_at IS NOT NULL),
    -- Garantía anti-overbooking: un barbero no puede tener dos reservas vivas que se crucen.
    -- Las retenciones vencidas se marcan EXPIRED antes de insertar (y por un proceso periódico).
    CONSTRAINT bookings_no_overlap EXCLUDE USING gist (
        staff_id WITH =,
        tstzrange(starts_at, ends_at, '[)') WITH &&
    ) WHERE (status IN ('HELD', 'PENDING', 'CONFIRMED', 'COMPLETED'))
);

CREATE INDEX bookings_business_time_idx ON bookings (business_id, starts_at);
CREATE INDEX bookings_customer_time_idx ON bookings (customer_id, starts_at DESC);
CREATE INDEX bookings_held_idx ON bookings (hold_expires_at) WHERE status = 'HELD';

CREATE TABLE reviews (
    id          uuid PRIMARY KEY,
    -- Una reseña por reserva completada: eso la hace "verificada".
    booking_id  uuid        NOT NULL UNIQUE REFERENCES bookings (id),
    business_id uuid        NOT NULL REFERENCES businesses (id),
    staff_id    uuid        NOT NULL REFERENCES staff (id),
    customer_id uuid        NOT NULL REFERENCES users (id),
    rating      integer     NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment     varchar(1000),
    created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX reviews_business_idx ON reviews (business_id, created_at DESC);

CREATE TABLE favorites (
    user_id     uuid        NOT NULL REFERENCES users (id),
    business_id uuid        NOT NULL REFERENCES businesses (id),
    created_at  timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, business_id)
);

-- Configuración de la plataforma (una sola fila). La comisión en puntos base: 800 = 8 %.
CREATE TABLE platform_settings (
    id            integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    commission_bp integer     NOT NULL CHECK (commission_bp BETWEEN 0 AND 10000),
    updated_at    timestamptz NOT NULL DEFAULT now()
);

INSERT INTO platform_settings (id, commission_bp) VALUES (1, 800);
