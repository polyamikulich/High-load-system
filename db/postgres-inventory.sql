-- Остатки, цены и резервы. RPO = 0, синхронная реплика.
-- Резерв на диапазон дат делается одной транзакцией, иначе возможна вторая бронь.

CREATE TABLE calendar_days (
  listing_id text NOT NULL,
  day date NOT NULL,
  price_minor bigint NOT NULL CHECK (price_minor >= 0),
  currency char(3) NOT NULL,
  units int NOT NULL CHECK (units >= 0),
  closed boolean NOT NULL DEFAULT false,
  PRIMARY KEY (listing_id, day)
);

CREATE TABLE holds (
  hold_id uuid PRIMARY KEY,
  idempotency_key uuid NOT NULL UNIQUE,
  listing_id text NOT NULL,
  check_in date NOT NULL,
  check_out date NOT NULL,
  released boolean NOT NULL DEFAULT false
);

-- query quote_availability
-- SELECT day, price_minor, currency, units, closed
-- FROM calendar_days
-- WHERE listing_id = $1 AND day >= $2 AND day < $3
-- FOR SHARE;

-- query reserve_stay
-- С тем же idempotency_key возвращается уже существующий hold, остаток второй раз не уменьшается.
-- UPDATE calendar_days SET units = units - 1
-- WHERE listing_id = $1 AND day >= $2 AND day < $3 AND units > 0 AND closed = false;
-- Если обновленных строк меньше, чем дней в диапазоне, транзакция откатывается.
-- INSERT INTO holds (hold_id, idempotency_key, listing_id, check_in, check_out)
-- VALUES ($4, $5, $1, $2, $3);

-- query release_stay
-- UPDATE holds SET released = true WHERE hold_id = $1 AND released = false;
-- UPDATE calendar_days SET units = units + 1
-- WHERE listing_id = $2 AND day >= $3 AND day < $4;
-- Повтор, когда released уже true, остаток не увеличивает.

-- query update_calendar
-- INSERT INTO calendar_days (listing_id, day, price_minor, currency, units, closed)
-- VALUES ($1, $2, $3, $4, $5, $6)
-- ON CONFLICT (listing_id, day) DO UPDATE
-- SET price_minor = EXCLUDED.price_minor, units = EXCLUDED.units, closed = EXCLUDED.closed;
-- Отказ, если новый units меньше числа живых резервов на этот день.
