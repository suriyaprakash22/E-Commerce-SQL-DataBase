DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS users;

-- USERS
CREATE TABLE users (
  user_id     SERIAL PRIMARY KEY,     -- use AUTOINCREMENT in SQLite, AUTO_INCREMENT in MySQL
  name        VARCHAR(100) NOT NULL,
  email       VARCHAR(150) NOT NULL UNIQUE,
  city        VARCHAR(80),
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- CATEGORIES
CREATE TABLE categories (
  category_id SERIAL PRIMARY KEY,
  name        VARCHAR(80) NOT NULL UNIQUE
);

-- PRODUCTS
CREATE TABLE products (
  product_id    SERIAL PRIMARY KEY,
  name          VARCHAR(150) NOT NULL,
  description   TEXT,
  price         DECIMAL(10,2) NOT NULL CHECK (price >= 0),
  stock_qty     INT NOT NULL DEFAULT 0,
  category_id   INT REFERENCES categories(category_id),
  created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ORDERS
CREATE TABLE orders (
  order_id    SERIAL PRIMARY KEY,
  user_id     INT NOT NULL REFERENCES users(user_id),
  order_date  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  status      VARCHAR(30) NOT NULL DEFAULT 'pending', -- pending, paid, shipped, cancelled
  total_amt   DECIMAL(12,2) NOT NULL DEFAULT 0
);

-- ORDER ITEMS
CREATE TABLE order_items (
  order_item_id SERIAL PRIMARY KEY,
  order_id      INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
  product_id    INT NOT NULL REFERENCES products(product_id),
  unit_price    DECIMAL(10,2) NOT NULL,
  quantity      INT NOT NULL CHECK (quantity > 0),
  subtotal      DECIMAL(12,2) NOT NULL
);

-- PAYMENTS
CREATE TABLE payments (
  payment_id   SERIAL PRIMARY KEY,
  order_id     INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
  paid_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  amount       DECIMAL(12,2) NOT NULL,
  method       VARCHAR(30) NOT NULL -- e.g., card, upi, cash
);

-- Indexes for faster queries
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_orders_user ON orders(user_id);
CREATE INDEX idx_payments_order ON payments(order_id);



-- Sample Data

-- Users
INSERT INTO users (name, email, city) VALUES
('Asha Kumar',   'asha@example.com',   'Chennai'),
('Vikram Singh', 'vikram@example.com', 'Bengaluru'),
('Meera Patel',  'meera@example.com',  'Mumbai'),
('John Doe',     'john@example.com',   'Kolkata');

-- Categories
INSERT INTO categories (name) VALUES
('Electronics'), ('Books'), ('Clothing'), ('Home');

-- Products
INSERT INTO products (name, description, price, stock_qty, category_id) VALUES
('Wireless Mouse', 'Ergonomic wireless mouse', 599.00, 50, 1),
('Mechanical Keyboard', '75% compact keyboard', 3499.00, 20, 1),
('Programming in Python', 'Intro to Python book', 499.00, 100, 2),
('Cotton T-Shirt', '100% cotton, unisex', 399.00, 200, 3),
('Ceramic Mug', '12oz mug', 249.00, 75, 4),
('Smartphone', 'Android smartphone 128GB', 14999.00, 15, 1);

-- Orders
INSERT INTO orders (user_id, order_date, status, total_amt) VALUES
(1, CURRENT_TIMESTAMP - INTERVAL '5 days', 'pending', 0),  -- Asha's order
(2, CURRENT_TIMESTAMP - INTERVAL '3 days', 'paid', 0),     -- Vikram's order
(1, CURRENT_TIMESTAMP - INTERVAL '2 days', 'shipped', 0);  -- Asha's second order

-- Order Items (calculate subtotal = unit_price * quantity)
INSERT INTO order_items (order_id, product_id, unit_price, quantity, subtotal) VALUES
(1, 1, 599.00, 1, 599.00),
(1, 3, 499.00, 2, 998.00),
(2, 6, 14999.00, 1, 14999.00),
(2, 5, 249.00, 2, 498.00),
(3, 4, 399.00, 3, 1197.00);

-- Update orders.total_amt from order_items
UPDATE orders o
SET total_amt = COALESCE( (SELECT SUM(oi.subtotal) FROM order_items oi WHERE oi.order_id = o.order_id), 0 );

-- Payments
INSERT INTO payments (order_id, paid_at, amount, method) VALUES
(2, CURRENT_TIMESTAMP - INTERVAL '3 days', 15497.00, 'card');  -- Vikram paid
-- (Asha's first order still pending so no payment)

-- Update product stock quantities based on order items (simple decrement)
UPDATE products p
SET stock_qty = p.stock_qty - COALESCE( (SELECT SUM(quantity) FROM order_items oi WHERE oi.product_id = p.product_id), 0 )
WHERE p.product_id IN (SELECT product_id FROM order_items);



-- PRACTICE QUERIES

-- 1) List all products with category name
SELECT p.product_id, p.name, p.price, p.stock_qty, c.name AS category
FROM products p
LEFT JOIN categories c ON p.category_id = c.category_id
ORDER BY c.name, p.name;

-- 2) Show all orders with user and total
SELECT o.order_id, u.name AS customer, o.order_date, o.status, o.total_amt
FROM orders o
JOIN users u ON o.user_id = u.user_id
ORDER BY o.order_date DESC;

-- 3) Show items for a specific order (order_id = 1)
SELECT oi.order_item_id, p.name AS product, oi.unit_price, oi.quantity, oi.subtotal
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
WHERE oi.order_id = 1;



-- (2) Filtering & Aggregation

-- 4) Top 5 best-selling products by quantity sold
SELECT p.product_id, p.name, SUM(oi.quantity) AS qty_sold
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.product_id, p.name
ORDER BY qty_sold DESC
LIMIT 5;

-- 5) Revenue per day (last 7 days) using orders' total_amt
SELECT DATE(order_date) AS day, SUM(total_amt) AS daily_revenue, COUNT(*) AS orders_count
FROM orders
WHERE order_date >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY DATE(order_date)
ORDER BY day DESC;

-- 6) Average order value (AOV)
SELECT ROUND(AVG(total_amt),2) AS avg_order_value FROM orders WHERE total_amt > 0;

-- 7) Total sales by category
SELECT c.name AS category, SUM(oi.subtotal) AS sales
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
JOIN categories c ON p.category_id = c.category_id
GROUP BY c.name
ORDER BY sales DESC;



-- (3) Advanced queries: window functions, subqueries

-- 8) For each user, show last order date and total orders
SELECT u.user_id, u.name,
       MAX(o.order_date) AS last_order,
       COUNT(o.order_id) AS orders_count,
       SUM(o.total_amt) AS lifetime_value
FROM users u
LEFT JOIN orders o ON u.user_id = o.user_id
GROUP BY u.user_id, u.name
ORDER BY lifetime_value DESC NULLS LAST;

-- 9) Ranking products by revenue (window function)
SELECT product_id, product_name, revenue, RANK() OVER (ORDER BY revenue DESC) AS revenue_rank
FROM (
  SELECT p.product_id, p.name AS product_name, SUM(oi.subtotal) AS revenue
  FROM order_items oi
  JOIN products p ON oi.product_id = p.product_id
  GROUP BY p.product_id, p.name
) x
ORDER BY revenue DESC;

-- 10) Find users who haven't placed an order
SELECT u.user_id, u.name, u.email
FROM users u
LEFT JOIN orders o ON u.user_id = o.user_id
WHERE o.order_id IS NULL;



-- (4) Inventory & stock management

-- 11) Products low in stock (threshold 10)
SELECT product_id, name, stock_qty FROM products WHERE stock_qty <= 10 ORDER BY stock_qty ASC;

-- 12) Restock a product (example: add 50 to product_id = 6)
UPDATE products SET stock_qty = stock_qty + 50 WHERE product_id = 6;

-- 13) Remove discontinued product (example)
DELETE FROM products WHERE product_id = 999; -- replace with real id



-- (5) Order lifecycle: create an order (transactional)

-- 14) Transaction: Insert order + items + update stock + commit
-- BEGIN;
INSERT INTO orders (user_id, status, total_amt) VALUES (3, 'pending', 0) RETURNING order_id; -- In MySQL use LAST_INSERT_ID()



-- (6) Reporting / analytics queries

-- 15) Monthly revenue for the past 6 months
SELECT DATE_TRUNC('month', order_date) AS month, ROUND(SUM(total_amt),2) AS revenue
FROM orders
WHERE order_date >= (CURRENT_DATE - INTERVAL '6 months')
GROUP BY DATE_TRUNC('month', order_date)
ORDER BY month;

-- If using MySQL, replace DATE_TRUNC with DATE_FORMAT(order_date, '%Y-%m-01')

-- 16) Customers by lifetime value (LTV)
SELECT u.user_id, u.name, SUM(o.total_amt) AS ltv
FROM users u
JOIN orders o ON u.user_id = o.user_id
GROUP BY u.user_id, u.name
ORDER BY ltv DESC
LIMIT 10;

-- 17) Average items per order
SELECT ROUND(AVG(item_count),2) AS avg_items_per_order FROM (
  SELECT order_id, SUM(quantity) AS item_count FROM order_items GROUP BY order_id
) t;



-- (7) JOIN + FILTER examples (useful practice)

-- 18) Orders that include a product from Electronics category
SELECT DISTINCT o.order_id, o.order_date, u.name AS customer
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p ON oi.product_id = p.product_id
JOIN categories c ON p.category_id = c.category_id
JOIN users u ON o.user_id = u.user_id
WHERE c.name = 'Electronics';

-- 19) Orders with mismatched totals (data integrity check)
SELECT o.order_id, o.total_amt, COALESCE(sum_oi,0) AS sum_items
FROM orders o
LEFT JOIN (
  SELECT order_id, SUM(subtotal) AS sum_oi FROM order_items GROUP BY order_id
) agg ON o.order_id = agg.order_id
WHERE ROUND(o.total_amt,2) != ROUND(COALESCE(agg.sum_oi,0),2);



-- (8) Updates / Deletes (maintenance)

-- 20) Cancel an order (set status) and restock items (example for order_id = 1)
UPDATE orders SET status = 'cancelled' WHERE order_id = 1;

-- Restock command (one-liner): add back quantities from order_items for order 1
UPDATE products p
SET stock_qty = stock_qty + COALESCE( (SELECT SUM(oi.quantity) FROM order_items oi WHERE oi.product_id = p.product_id AND oi.order_id = 1), 0 );

-- 21) Soft-delete pattern: add a column (example)
ALTER TABLE products ADD COLUMN is_active BOOLEAN DEFAULT TRUE;
UPDATE products SET is_active = FALSE WHERE product_id = 5;




-- (9) Misc / helpful queries

-- 22) Search products by keyword (simple)
SELECT product_id, name, price FROM products WHERE name ILIKE '%phone%' OR description ILIKE '%phone%'; -- use LIKE in MySQL (case-insensitive depends on collation)

-- 23) Count orders by status
SELECT status, COUNT(*) AS count FROM orders GROUP BY status;

-- 24) Latest 5 orders with items aggregated as JSON (Postgres)
-- Postgres example using json_agg:
SELECT o.order_id, o.order_date, u.name AS customer,
       json_agg(json_build_object('product', p.name, 'qty', oi.quantity, 'subtotal', oi.subtotal)) AS items
FROM orders o
JOIN users u ON o.user_id = u.user_id
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p ON p.product_id = oi.product_id
GROUP BY o.order_id, o.order_date, u.name
ORDER BY o.order_date DESC
LIMIT 5;

-- MySQL 5.7+ has JSON functions; adjust accordingly.

-- 25) Remove test data: delete all orders older than X days
DELETE FROM orders WHERE order_date < CURRENT_TIMESTAMP - INTERVAL '365 days';
-- This will cascade-delete order_items and payments because of ON DELETE CASCADE (if configured)