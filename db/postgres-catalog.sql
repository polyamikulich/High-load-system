-- Каталог объявлений. RPO <= 5 минут, это не резерв номеров.

CREATE TABLE listings (
  id text PRIMARY KEY,
  partner_id text NOT NULL,
  description text NOT NULL,
  rules text NOT NULL DEFAULT '',
  rating numeric,
  updated_at timestamptz NOT NULL
);

CREATE INDEX listings_by_partner ON listings (partner_id);

CREATE TABLE listing_photos (
  listing_id text NOT NULL REFERENCES listings (id),
  url text NOT NULL,
  position int NOT NULL,
  PRIMARY KEY (listing_id, position)
);

-- query get_listing
-- SELECT id, description, rules, rating FROM listings WHERE id = $1;
-- SELECT url FROM listing_photos WHERE listing_id = $1 ORDER BY position;

-- query update_listing
-- UPDATE listings SET description = $2, rules = $3, updated_at = now() WHERE id = $1 AND partner_id = $4;
-- INSERT INTO listing_photos (listing_id, url, position) VALUES ($1, $2, $3)
--   ON CONFLICT (listing_id, position) DO UPDATE SET url = EXCLUDED.url;
