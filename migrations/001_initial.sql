-- Initial schema of orderline (application version 1.8).

CREATE TABLE customers (
    id      SERIAL PRIMARY KEY,
    name    TEXT NOT NULL,
    city    TEXT NOT NULL
);

CREATE TABLE products (
    sku     TEXT PRIMARY KEY,
    name    TEXT NOT NULL,
    stock   INTEGER NOT NULL CHECK (stock >= 0)
);

CREATE TABLE orders (
    id              SERIAL PRIMARY KEY,
    customer_id     INTEGER NOT NULL REFERENCES customers(id),
    delivery_date   DATE NOT NULL,
    status          TEXT NOT NULL DEFAULT 'received',
    status_reason   TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX orders_delivery_date_idx ON orders (delivery_date);

CREATE TABLE order_lines (
    order_id    INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    sku         TEXT NOT NULL REFERENCES products(sku),
    qty         INTEGER NOT NULL CHECK (qty > 0),
    PRIMARY KEY (order_id, sku)
);

CREATE TABLE exports (
    id              SERIAL PRIMARY KEY,
    delivery_date   DATE NOT NULL,
    status          TEXT NOT NULL DEFAULT 'pending',   -- pending, done, failed
    object_key      TEXT,
    row_count       INTEGER,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    finished_at     TIMESTAMPTZ
);
