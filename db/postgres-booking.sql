-- Брони, ключи идемпотентности, попытки оплаты, outbox. RPO = 0.
-- Номера карты здесь нет, только токен провайдера и его id платежа.

CREATE TABLE idempotency_keys (
  idempotency_key uuid PRIMARY KEY,
  request_hash text NOT NULL,
  booking_id uuid,
  response_status int NOT NULL,
  created_at timestamptz NOT NULL
);

CREATE TABLE bookings (
  id uuid PRIMARY KEY,
  listing_id text NOT NULL,
  guest_id text NOT NULL,
  status text NOT NULL CHECK (status IN ('PENDING', 'CONFIRMED', 'FAILED', 'CANCELLED')),
  check_in date NOT NULL,
  check_out date NOT NULL,
  price_minor bigint NOT NULL,
  currency char(3) NOT NULL,
  hold_id uuid
);

CREATE TABLE payment_attempts (
  id uuid PRIMARY KEY,
  booking_id uuid NOT NULL REFERENCES bookings (id),
  idempotency_key uuid NOT NULL UNIQUE,
  provider_payment_id text,
  status text NOT NULL CHECK (status IN ('PENDING', 'CONFIRMED', 'FAILED')),
  amount_minor bigint NOT NULL
);

CREATE TABLE outbox (
  event_id uuid PRIMARY KEY,
  topic text NOT NULL,
  payload jsonb NOT NULL,
  published boolean NOT NULL DEFAULT false
);

CREATE INDEX bookings_by_guest ON bookings (guest_id);
CREATE INDEX outbox_unpublished ON outbox (published) WHERE published = false;

-- query get_idempotency
-- SELECT booking_id, response_status, request_hash FROM idempotency_keys WHERE idempotency_key = $1;

-- query insert_booking
-- INSERT INTO bookings (id, listing_id, guest_id, status, check_in, check_out, price_minor, currency, hold_id)
-- VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9);
-- INSERT INTO idempotency_keys (idempotency_key, request_hash, booking_id, response_status, created_at)
-- VALUES ($10, $11, $1, $12, now());

-- query get_booking
-- SELECT id, listing_id, status, check_in, check_out, price_minor, currency FROM bookings WHERE id = $1;

-- query cancel_booking
-- UPDATE bookings SET status = 'CANCELLED' WHERE id = $1 AND status = 'CONFIRMED';

-- query insert_payment
-- INSERT INTO payment_attempts (id, booking_id, idempotency_key, provider_payment_id, status, amount_minor)
-- VALUES ($1, $2, $3, $4, $5, $6)
-- ON CONFLICT (idempotency_key) DO UPDATE SET status = EXCLUDED.status, provider_payment_id = EXCLUDED.provider_payment_id;
