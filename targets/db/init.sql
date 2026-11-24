-- Sandbox database seed.
-- Everything here is intentionally weak/insecure (plaintext passwords, PII).

CREATE TABLE users (
  id SERIAL PRIMARY KEY,
  username TEXT UNIQUE NOT NULL,
  password TEXT NOT NULL,          -- stored in clear on purpose
  email TEXT,
  role TEXT DEFAULT 'user',
  secret TEXT
);

CREATE TABLE products (
  id SERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,                -- descriptions contain stored XSS payloads
  price NUMERIC(10, 2)
);

CREATE TABLE orders (
  id SERIAL PRIMARY KEY,
  user_id INT REFERENCES users(id),
  items TEXT,
  card_number TEXT,                -- PII leaked by IDOR
  cvv TEXT
);

CREATE TABLE api_keys (
  id SERIAL PRIMARY KEY,
  key TEXT,
  owner TEXT
);

INSERT INTO users (username, password, email, role, secret) VALUES
  ('admin', 'password', 'admin@lab.local', 'admin', 'flag{admin-account-secret}'),
  ('alice', 'password', 'alice@lab.local', 'user', NULL),
  ('bob', 'hunter2', 'bob@lab.local', 'user', 'flag{bob-totp-secret-optional}'),
  ('guest', 'guest', 'guest@lab.local', 'user', NULL);

INSERT INTO products (name, description, price) VALUES
  ('Widget', 'A <b>bold</b> widget — description is rendered as HTML by the SPA', 9.99),
  ('Gadget', 'A gadget <img src=x onerror=alert(document.domain)>', 19.99),
  ('Thing', 'A plain and boring thing', 4.99),
  ('Doohickey', 'Another <script>alert(1)</script> payload', 14.50);

INSERT INTO orders (user_id, items, card_number, cvv) VALUES
  (1, 'widget x2', '4111111111111111', '123'),
  (2, 'gadget x1', '5555555555554444', '999'),
  (3, 'thing x10', '378282246310005', '0421'),
  (4, 'doohickey x1', '6011111111111117', '777');

INSERT INTO api_keys (key, owner) VALUES
  ('AKIAIOSFODNN7EXAMPLE', 'admin'),
  ('sk_live_1234567890abcdef', 'billing'),
  ('ghp_FAKE0000000000000000000000000000TOKEN', 'ci');
