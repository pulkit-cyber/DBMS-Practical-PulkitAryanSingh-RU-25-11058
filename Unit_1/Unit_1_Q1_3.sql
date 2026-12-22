-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 1
-- Question No. : 1.3
-- Practical    : DBMS Selection & Data Management Case Study
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Case: an online store keeps customer, product, order and payment data
-- in separate files. All objects live in the schema "store". Tables whose
-- names start with file_ imitate those separate files (no keys, no rules).
-- This script is safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS store CASCADE;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'support_agent') THEN
        DROP OWNED BY support_agent;
        DROP ROLE support_agent;
    END IF;
END $$;
CREATE SCHEMA store;
SET search_path TO store;
SET client_min_messages = notice;

-- =====================================================================
-- PART A: THE CURRENT FILE-BASED SYSTEM AND ITS PROBLEMS
-- =====================================================================
CREATE TABLE file_customers (cust_id TEXT, cust_name TEXT, email TEXT, cust_city TEXT);
CREATE TABLE file_products  (prod_id TEXT, prod_name TEXT, price NUMERIC, stock INT);
CREATE TABLE file_orders    (order_id TEXT, order_date DATE, cust_id TEXT, cust_name TEXT,
                             cust_city TEXT, prod_id TEXT, prod_name TEXT, price NUMERIC, qty INT);
CREATE TABLE file_payments  (pay_id TEXT, order_id TEXT, cust_name TEXT, card_number TEXT,
                             amount NUMERIC, method TEXT);

INSERT INTO file_customers VALUES
 ('C1', 'Riya Sharma',  'riya@example.com',   'Delhi'),
 ('C2', 'Arjun Verma',  'arjun@example.com',  'Mumbai'),
 ('C3', 'Neha Gupta',   'neha@example.com',   'Pune'),
 ('C4', 'Sameer Khan',  'sameer@example.com', 'Jaipur');

INSERT INTO file_products VALUES
 ('P1', 'Wireless Mouse', 800,  5),
 ('P2', 'USB Keyboard',   1500, 10),
 ('P3', 'Laptop Stand',   1200, 8),
 ('P4', 'Webcam',         2500, 6),
 ('P5', 'Headset',        3000, 4);

INSERT INTO file_orders VALUES
 ('O1', '2026-05-02', 'C1', 'Riya Sharma', 'Delhi',  'P1', 'Wireless Mouse', 800,  1),
 ('O1', '2026-05-02', 'C1', 'Riya Sharma', 'Delhi',  'P2', 'USB Keyboard',   1500, 1),
 ('O2', '2026-05-04', 'C2', 'Arjun Verma', 'Mumbai', 'P3', 'Laptop Stand',   1200, 2),
 ('O3', '2026-05-06', 'C1', 'Riya Sharma', 'Delhi',  'P4', 'Webcam',         2500, 1),
 ('O4', '2026-05-09', 'C3', 'Neha Gupta',  'Pune',   'P1', 'Wireless Mouse', 800,  1),
 ('O5', '2026-05-11', 'C1', 'Riya Sharma', 'Delhi',  'P5', 'Headset',        3000, 1),
 ('O5', '2026-05-11', 'C1', 'Riya Sharma', 'Delhi',  'P2', 'USB Keyboard',   1500, 2);

INSERT INTO file_payments VALUES
 ('Y1', 'O1', 'Riya Sharma', '4000-0000-0000-0001', 2300, 'Card'),
 ('Y2', 'O2', 'Arjun Verma', '4000-0000-0000-0002', 2400, 'Card'),
 ('Y3', 'O3', 'Riya Sharma', '4000-0000-0000-0001', 2500, 'Card'),
 ('Y4', 'O4', 'Neha Gupta',  NULL,                    800, 'UPI'),
 ('Y5', 'O5', 'Riya Sharma', '4000-0000-0000-0001', 6000, 'Card');

-- ---------------------------------------------------------------------
-- Problem 1: REDUNDANCY
-- The customer's name and city are copied into every order line.
-- ---------------------------------------------------------------------
SELECT cust_name, cust_city, COUNT(*) AS times_stored_in_orders_file
FROM file_orders
GROUP BY cust_name, cust_city
ORDER BY times_stored_in_orders_file DESC, cust_name;

-- Product names and prices are copied too
SELECT prod_name, price, COUNT(*) AS times_stored_in_orders_file
FROM file_orders
GROUP BY prod_name, price
HAVING COUNT(*) > 1;

-- ---------------------------------------------------------------------
-- Problem 2: INCONSISTENT UPDATES
-- Riya moves to Gurugram. The clerk fixes the customers file and the
-- first order only, and forgets the other copies.
-- ---------------------------------------------------------------------
UPDATE file_customers SET cust_city = 'Gurugram' WHERE cust_id = 'C1';
UPDATE file_orders    SET cust_city = 'Gurugram' WHERE order_id = 'O1';

WITH all_versions AS (
    SELECT cust_id, cust_city FROM file_customers
    UNION ALL
    SELECT cust_id, cust_city FROM file_orders
)
SELECT cust_id,
       COUNT(DISTINCT cust_city)               AS different_cities_stored,
       string_agg(DISTINCT cust_city, ' / ')   AS cities
FROM all_versions
GROUP BY cust_id
HAVING COUNT(DISTINCT cust_city) > 1;

-- ---------------------------------------------------------------------
-- Problem 3: POOR ACCESS CONTROL
-- A file can only be opened or not opened. A support agent who needs the
-- customer's name and city must be allowed to open the payments file,
-- and then sees everything, including card numbers.
-- ---------------------------------------------------------------------
SELECT pay_id, cust_name, card_number, amount FROM file_payments;

-- ---------------------------------------------------------------------
-- Problem 4: SIMULTANEOUS UPDATES (lost update)
-- Two clerks each sell 1 Wireless Mouse (stock is 5) at the same time:
--   clerk A reads stock = 5      clerk B reads stock = 5
--   clerk A writes 5 - 1 = 4     clerk B writes 5 - 1 = 4   (overwrites A)
-- ---------------------------------------------------------------------
UPDATE file_products SET stock = 4 WHERE prod_id = 'P1';   -- clerk A
UPDATE file_products SET stock = 4 WHERE prod_id = 'P1';   -- clerk B (stale read)
SELECT prod_id, prod_name, stock AS stock_in_file, 5 - 2 AS stock_that_should_remain
FROM file_products WHERE prod_id = 'P1';
-- Two mice were sold but the file shows only one sale. The data is wrong.

-- =====================================================================
-- PART B: RECOMMENDED APPROACH
-- =====================================================================
-- Recommendation: a relational DBMS, namely PostgreSQL.
-- Why:
--   * Redundancy    : normalised tables store each fact once.
--   * Consistency   : primary keys, foreign keys and CHECK rules reject bad data.
--   * Access control: GRANT/REVOKE per table and even per column, plus roles.
--   * Concurrency   : row locks and MVCC make concurrent updates safe (ACID).
--   * Recovery      : transactions, write-ahead log and pg_dump backups.
--   * Querying      : SQL answers new questions without writing new programs.
--   * Cost          : open source, widely used, scales well for a store.
-- Other models considered: a document database (e.g. MongoDB) suits
-- flexible product catalogues, but orders and payments need strict
-- multi-table transactions, which fit the relational model best.
--
-- High-level structure (entities and relationships):
--   CUSTOMER 1 --- N ORDERS 1 --- N ORDER_ITEM N --- 1 PRODUCT
--   ORDERS   1 --- 1 PAYMENT

-- =====================================================================
-- PART C: THE NEW DATABASE
-- =====================================================================
CREATE TABLE customer (
    customer_id  VARCHAR(5)   PRIMARY KEY,
    full_name    VARCHAR(80)  NOT NULL,
    email        VARCHAR(100) NOT NULL UNIQUE,
    city         VARCHAR(40)  NOT NULL
);
CREATE TABLE product (
    product_id    VARCHAR(5)    PRIMARY KEY,
    product_name  VARCHAR(80)   NOT NULL,
    unit_price    NUMERIC(10,2) NOT NULL CHECK (unit_price > 0),
    stock         INT           NOT NULL CHECK (stock >= 0)
);
CREATE TABLE orders (
    order_id     VARCHAR(5) PRIMARY KEY,
    customer_id  VARCHAR(5) NOT NULL REFERENCES customer(customer_id),
    order_date   DATE       NOT NULL
);
CREATE TABLE order_item (
    order_id    VARCHAR(5)    NOT NULL REFERENCES orders(order_id),
    product_id  VARCHAR(5)    NOT NULL REFERENCES product(product_id),
    quantity    INT           NOT NULL CHECK (quantity > 0),
    unit_price  NUMERIC(10,2) NOT NULL CHECK (unit_price > 0),   -- price at the time of sale
    PRIMARY KEY (order_id, product_id)
);
CREATE TABLE payment (
    payment_id  VARCHAR(5)    PRIMARY KEY,
    order_id    VARCHAR(5)    NOT NULL UNIQUE REFERENCES orders(order_id),
    amount      NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    method      VARCHAR(10)   NOT NULL CHECK (method IN ('Card', 'UPI', 'Cash')),
    card_last4  CHAR(4)                                          -- never store the full card number
);

COMMENT ON TABLE customer IS 'Registered customers of the online store';
COMMENT ON COLUMN customer.email IS 'Unique customer email';

-- Repair the file data first: the lost update left a wrong stock value
UPDATE file_products SET stock = 3 WHERE prod_id = 'P1';

-- Migrate the file data. DISTINCT removes the repeated copies.
INSERT INTO customer    SELECT cust_id, cust_name, email, cust_city FROM file_customers;
INSERT INTO product     SELECT prod_id, prod_name, price, stock FROM file_products;
INSERT INTO orders      SELECT DISTINCT order_id, cust_id, order_date FROM file_orders;
INSERT INTO order_item  SELECT order_id, prod_id, qty, price FROM file_orders;
INSERT INTO payment     SELECT pay_id, order_id, amount, method, RIGHT(card_number, 4) FROM file_payments;

-- Redundancy removed: places where a customer's NAME is stored
SELECT (SELECT COUNT(*) FROM file_customers) + (SELECT COUNT(*) FROM file_orders)
       + (SELECT COUNT(*) FROM file_payments) AS name_copies_in_file_system,
       (SELECT COUNT(*) FROM customer)        AS name_copies_in_dbms;

-- Consistency: one UPDATE, and every query sees the new value
UPDATE customer SET city = 'Gurugram' WHERE customer_id = 'C1';
SELECT o.order_id, c.full_name, c.city
FROM orders o JOIN customer c USING (customer_id)
WHERE c.customer_id = 'C1' ORDER BY o.order_id;

-- Simultaneous updates: UPDATE ... SET stock = stock - 1 is read and
-- written as one step under a row lock, so two sales cannot overwrite
-- each other. Starting from 3 mice, two sales leave exactly 1.
UPDATE product SET stock = stock - 1 WHERE product_id = 'P1';
UPDATE product SET stock = stock - 1 WHERE product_id = 'P1';
SELECT product_id, product_name, stock FROM product WHERE product_id = 'P1';
-- Overselling is rejected by the CHECK (stock >= 0) rule:
UPDATE product SET stock = stock - 5 WHERE product_id = 'P1';

-- Access control: the support agent sees only name and city
CREATE ROLE support_agent LOGIN;      -- no password: demonstration role
GRANT USAGE ON SCHEMA store TO support_agent;
GRANT SELECT (customer_id, full_name, city) ON customer TO support_agent;

SET SESSION AUTHORIZATION support_agent;
SELECT current_user AS acting_as;
SELECT customer_id, full_name, city FROM customer ORDER BY customer_id;   -- permitted
SELECT email FROM customer;                                               -- denied
SELECT * FROM payment;                                                    -- denied
RESET SESSION AUTHORIZATION;

-- =====================================================================
-- PART D: OPERATIONAL DATA, METADATA AND SCHEMA INFORMATION
-- =====================================================================
SELECT * FROM (VALUES
 ('Riya Sharma placed order O1 on 2 May 2026',        'Operational data',   'Rows of customer / orders'),
 ('Stock of the Wireless Mouse',                      'Operational data',   'Row of product'),
 ('Payment of 2300 received by card',                 'Operational data',   'Row of payment'),
 ('customer.email is VARCHAR(100) and NOT NULL',      'Schema information', 'Table definition (DDL)'),
 ('orders.customer_id refers to customer.customer_id','Schema information', 'FOREIGN KEY definition'),
 ('product.stock must be 0 or more',                  'Schema information', 'CHECK constraint'),
 ('Number of rows and disk size of table customer',   'Metadata',           'Catalog statistics (pg_class)'),
 ('Owner of table customer and the schema it is in',  'Metadata',           'Catalog (pg_class, pg_namespace)'),
 ('The description "Unique customer email"',          'Metadata',           'Stored by COMMENT ON (pg_description)')
) AS t(example, classification, where_it_is_kept);

-- Operational data: the actual business records
SELECT o.order_id, o.order_date, c.full_name, p.product_name, i.quantity, i.unit_price
FROM orders o
JOIN customer   c ON c.customer_id = o.customer_id
JOIN order_item i ON i.order_id = o.order_id
JOIN product    p ON p.product_id = i.product_id
ORDER BY o.order_id, p.product_name;

-- Schema information: structure of the tables
SELECT table_name, ordinal_position AS pos, column_name, data_type,
       character_maximum_length AS max_len, is_nullable
FROM information_schema.columns
WHERE table_schema = 'store'
  AND table_name IN ('customer', 'product', 'orders', 'order_item', 'payment')
ORDER BY table_name, ordinal_position;

SELECT conrelid::regclass AS table_name, conname AS constraint_name,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE connamespace = 'store'::regnamespace
  AND conrelid::regclass::text IN ('customer', 'product', 'orders', 'order_item', 'payment')
ORDER BY conrelid::regclass::text, conname;

-- Metadata: data ABOUT the data (size, row count, owner, description)
ANALYZE customer;
ANALYZE product;
ANALYZE orders;
ANALYZE order_item;
ANALYZE payment;
SELECT c.relname AS table_name,
       c.reltuples::INT                                 AS estimated_rows,
       pg_size_pretty(pg_total_relation_size(c.oid))    AS total_size,
       pg_get_userbyid(c.relowner)                      AS owner,
       n.nspname                                        AS in_schema,
       obj_description(c.oid, 'pg_class')               AS description
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'store' AND c.relkind = 'r'
  AND c.relname IN ('customer', 'product', 'orders', 'order_item', 'payment')
ORDER BY c.relname;
