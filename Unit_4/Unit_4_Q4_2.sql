-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 4
-- Question No. : 4.2
-- Practical    : Normalization Case Study: 1NF to BCNF
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Single table: ORDER_RECORD(Order_ID, Order_Date, Customer_ID,
--   Customer_Name, Customer_City, Product_ID, Product_Name, Unit_Price, Quantity)
-- Everything lives in the schema "normalization". Safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS normalization CASCADE;
CREATE SCHEMA normalization;
SET search_path TO normalization;
SET client_min_messages = notice;

-- =====================================================================
-- STEP 1: Functional dependencies and the candidate key
-- =====================================================================
--   FD1: Order_ID                -> Order_Date, Customer_ID
--        (an order is placed by one customer on one date)
--   FD2: Customer_ID             -> Customer_Name, Customer_City
--   FD3: Product_ID              -> Product_Name, Unit_Price
--   FD4: Order_ID, Product_ID    -> Quantity
--
-- Closure of {Order_ID, Product_ID}:
--   start             : Order_ID, Product_ID
--   FD1 adds          : Order_Date, Customer_ID
--   FD2 adds          : Customer_Name, Customer_City
--   FD3 adds          : Product_Name, Unit_Price
--   FD4 adds          : Quantity               -> all 9 attributes
-- Neither Order_ID+ nor Product_ID+ reaches all attributes, so
-- CANDIDATE KEY = {Order_ID, Product_ID}  (the only one).

-- =====================================================================
-- STEP 2: Unnormalised data (UNF): several products packed in one cell
-- =====================================================================
CREATE TABLE order_unf (
    order_id        TEXT,
    order_date      DATE,
    customer_id     TEXT,
    customer_name   TEXT,
    customer_city   TEXT,
    product_ids     TEXT,     -- e.g. 'P01,P03'
    product_names   TEXT,
    unit_prices     TEXT,
    quantities      TEXT
);
INSERT INTO order_unf VALUES
 ('O101', '2026-03-01', 'C01', 'Aarav Sharma', 'Delhi',  'P01,P03',     'Laptop,Mouse',              '55000,600',       '1,2'),
 ('O102', '2026-03-03', 'C02', 'Diya Patel',   'Mumbai', 'P02',         'Keyboard',                  '1500',            '1'),
 ('O103', '2026-03-07', 'C01', 'Aarav Sharma', 'Delhi',  'P04,P03',     'Monitor,Mouse',             '12000,600',       '2,1'),
 ('O104', '2026-03-10', 'C03', 'Kabir Singh',  'Pune',   'P01,P02,P03', 'Laptop,Keyboard,Mouse',     '55000,1500,600',  '1,1,3'),
 ('O105', '2026-03-15', 'C02', 'Diya Patel',   'Mumbai', 'P04,P05',     'Monitor,Webcam',            '12000,2200',      '1,1');

SELECT * FROM order_unf ORDER BY order_id;

-- =====================================================================
-- STEP 3: First Normal Form (1NF)
-- Rule: every cell holds ONE atomic value, no repeating groups.
-- Fix : one row per (order, product); the key becomes (Order_ID, Product_ID).
-- =====================================================================
CREATE TABLE order_record (
    order_id       TEXT          NOT NULL,
    order_date     DATE          NOT NULL,
    customer_id    TEXT          NOT NULL,
    customer_name  TEXT          NOT NULL,
    customer_city  TEXT          NOT NULL,
    product_id     TEXT          NOT NULL,
    product_name   TEXT          NOT NULL,
    unit_price     NUMERIC(10,2) NOT NULL,
    quantity       INT           NOT NULL,
    PRIMARY KEY (order_id, product_id)
);

INSERT INTO order_record
SELECT u.order_id, u.order_date, u.customer_id, u.customer_name, u.customer_city,
       t.pid, t.pname, t.price::NUMERIC, t.qty::INT
FROM order_unf u,
     LATERAL unnest(string_to_array(u.product_ids, ','),
                    string_to_array(u.product_names, ','),
                    string_to_array(u.unit_prices, ','),
                    string_to_array(u.quantities, ',')) AS t(pid, pname, price, qty);

SELECT * FROM order_record ORDER BY order_id, product_id;       -- the 1NF table

-- =====================================================================
-- STEP 4: Anomalies of the 1NF table
-- =====================================================================
-- INSERTION anomaly: a new customer or product cannot be stored until an
-- order exists, because Order_ID and Product_ID are part of the key.
INSERT INTO order_record (customer_id, customer_name, customer_city, order_date)
VALUES ('C04', 'Meera Joshi', 'Jaipur', '2026-03-20');

-- DELETION anomaly: Kabir Singh has only one order. Deleting it also
-- destroys everything we know about Kabir (shown, then undone).
BEGIN;
DELETE FROM order_record WHERE order_id = 'O104';
SELECT COUNT(*) AS rows_about_customer_C03_after_delete
FROM order_record WHERE customer_id = 'C03';
ROLLBACK;

-- UPDATE anomaly: Aarav moves to Gurugram but only one row is changed.
-- The same customer now has two cities (shown, then undone).
BEGIN;
UPDATE order_record SET customer_city = 'Gurugram'
WHERE customer_id = 'C01' AND order_id = 'O101' AND product_id = 'P01';
SELECT customer_id, COUNT(DISTINCT customer_city) AS cities_stored,
       string_agg(DISTINCT customer_city, ' / ') AS cities
FROM order_record WHERE customer_id = 'C01' GROUP BY customer_id;
ROLLBACK;

-- Redundancy behind all three anomalies: facts repeated in many rows
SELECT customer_name, customer_city, COUNT(*) AS rows_repeating_this_customer
FROM order_record GROUP BY customer_name, customer_city
ORDER BY rows_repeating_this_customer DESC, customer_name;

-- =====================================================================
-- STEP 5: Second Normal Form (2NF)
-- Rule: 1NF + no PARTIAL dependency (no non-key attribute depends on
--       only a part of the key {Order_ID, Product_ID}).
-- Partial dependencies found:
--   Order_ID   -> Order_Date, Customer_ID, Customer_Name, Customer_City
--   Product_ID -> Product_Name, Unit_Price
-- Fix: move each into its own relation.
--   ORDERS_2NF (Order_ID PK, Order_Date, Customer_ID, Customer_Name, Customer_City)
--   PRODUCT    (Product_ID PK, Product_Name, Unit_Price)
--   ORDER_ITEM (Order_ID, Product_ID  -> PK, Quantity)
-- =====================================================================
CREATE TABLE orders_2nf AS
SELECT DISTINCT order_id, order_date, customer_id, customer_name, customer_city FROM order_record;
ALTER TABLE orders_2nf ADD PRIMARY KEY (order_id);

CREATE TABLE product AS
SELECT DISTINCT product_id, product_name, unit_price FROM order_record;
ALTER TABLE product ADD PRIMARY KEY (product_id);

CREATE TABLE order_item AS
SELECT order_id, product_id, quantity FROM order_record;
ALTER TABLE order_item ADD PRIMARY KEY (order_id, product_id);

SELECT * FROM orders_2nf ORDER BY order_id;
SELECT * FROM product    ORDER BY product_id;
SELECT * FROM order_item ORDER BY order_id, product_id;

-- =====================================================================
-- STEP 6: Third Normal Form (3NF)
-- Rule: 2NF + no TRANSITIVE dependency (no non-key attribute depends on
--       another non-key attribute).
-- Found in ORDERS_2NF: Order_ID -> Customer_ID -> Customer_Name, Customer_City
-- Fix: move the customer facts into CUSTOMER.
--   CUSTOMER (Customer_ID PK, Customer_Name, Customer_City)
--   ORDERS   (Order_ID PK, Order_Date, Customer_ID FK)
-- =====================================================================
CREATE TABLE customer AS
SELECT DISTINCT customer_id, customer_name, customer_city FROM orders_2nf;
ALTER TABLE customer ADD PRIMARY KEY (customer_id);

CREATE TABLE orders AS
SELECT order_id, order_date, customer_id FROM orders_2nf;
ALTER TABLE orders ADD PRIMARY KEY (order_id);
ALTER TABLE orders ADD FOREIGN KEY (customer_id) REFERENCES customer(customer_id);
ALTER TABLE order_item ADD FOREIGN KEY (order_id)   REFERENCES orders(order_id);
ALTER TABLE order_item ADD FOREIGN KEY (product_id) REFERENCES product(product_id);

SELECT * FROM customer ORDER BY customer_id;
SELECT * FROM orders   ORDER BY order_id;

-- The 3NF design is: CUSTOMER, ORDERS, PRODUCT, ORDER_ITEM
DROP TABLE orders_2nf;     -- intermediate step, no longer needed

-- =====================================================================
-- STEP 7: Boyce-Codd Normal Form (BCNF)
-- Rule: for every non-trivial FD X -> Y, X must be a super key.
-- Each FD is checked against the key of the relation that holds it.
-- =====================================================================
CREATE TABLE bcnf_check (
    relation        TEXT,
    determinant     TEXT[],
    dependent       TEXT[],
    candidate_key   TEXT[]
);
INSERT INTO bcnf_check VALUES
 ('CUSTOMER',   '{Customer_ID}',          '{Customer_Name,Customer_City}', '{Customer_ID}'),
 ('ORDERS',     '{Order_ID}',             '{Order_Date,Customer_ID}',      '{Order_ID}'),
 ('PRODUCT',    '{Product_ID}',           '{Product_Name,Unit_Price}',     '{Product_ID}'),
 ('ORDER_ITEM', '{Order_ID,Product_ID}',  '{Quantity}',                    '{Order_ID,Product_ID}');

SELECT relation,
       array_to_string(determinant, ', ') AS determinant,
       array_to_string(dependent, ', ')   AS determines,
       array_to_string(candidate_key, ', ') AS candidate_key,
       CASE WHEN candidate_key <@ determinant THEN 'super key: BCNF satisfied'
            ELSE 'NOT a super key: decompose further' END AS bcnf_result
FROM bcnf_check ORDER BY relation;
-- Every determinant is a candidate key, so the 3NF design is already in
-- BCNF. No further decomposition is required.

-- =====================================================================
-- STEP 8: Lossless join
-- Decomposition is lossless when joining the parts gives back EXACTLY the
-- original rows, with no missing and no spurious rows. It is guaranteed
-- here because each split used a common attribute that is a key of one
-- part: Customer_ID (key of CUSTOMER), Order_ID (key of ORDERS) and
-- Product_ID (key of PRODUCT).
-- =====================================================================
CREATE TEMP TABLE rejoined AS
SELECT o.order_id, o.order_date, c.customer_id, c.customer_name, c.customer_city,
       p.product_id, p.product_name, p.unit_price, i.quantity
FROM order_item i
JOIN orders   o ON o.order_id    = i.order_id
JOIN customer c ON c.customer_id = o.customer_id
JOIN product  p ON p.product_id  = i.product_id;

SELECT (SELECT COUNT(*) FROM order_record) AS original_rows,
       (SELECT COUNT(*) FROM rejoined)     AS rejoined_rows;

SELECT COUNT(*) AS rows_lost
FROM (SELECT * FROM order_record EXCEPT SELECT * FROM rejoined) x;

SELECT COUNT(*) AS spurious_rows
FROM (SELECT * FROM rejoined EXCEPT SELECT * FROM order_record) x;

-- =====================================================================
-- STEP 9: Dependency preservation
-- Every original FD must be checkable inside ONE relation, so that no
-- join is needed to enforce it. The table below shows where each FD lives.
-- =====================================================================
SELECT fd.label, fd.fd_text, r.relation AS enforced_inside
FROM (VALUES
        ('FD1', 'Order_ID -> Order_Date, Customer_ID',            '{Order_ID,Order_Date,Customer_ID}'::TEXT[]),
        ('FD2', 'Customer_ID -> Customer_Name, Customer_City',    '{Customer_ID,Customer_Name,Customer_City}'),
        ('FD3', 'Product_ID -> Product_Name, Unit_Price',         '{Product_ID,Product_Name,Unit_Price}'),
        ('FD4', 'Order_ID, Product_ID -> Quantity',               '{Order_ID,Product_ID,Quantity}')
     ) AS fd(label, fd_text, attrs)
JOIN (VALUES
        ('ORDERS',     '{Order_ID,Order_Date,Customer_ID}'::TEXT[]),
        ('CUSTOMER',   '{Customer_ID,Customer_Name,Customer_City}'),
        ('PRODUCT',    '{Product_ID,Product_Name,Unit_Price}'),
        ('ORDER_ITEM', '{Order_ID,Product_ID,Quantity}')
     ) AS r(relation, attrs) ON r.attrs @> fd.attrs
ORDER BY fd.label;
-- All 4 FDs are preserved.

-- =====================================================================
-- STEP 10: The anomalies are gone
-- =====================================================================
-- Insertion: a customer and a product can exist without any order
INSERT INTO customer VALUES ('C04', 'Meera Joshi', 'Jaipur');
INSERT INTO product  VALUES ('P06', 'Tablet', 8000);

-- Update: the city is stored once, so one UPDATE is enough
UPDATE customer SET customer_city = 'Gurugram' WHERE customer_id = 'C01';
SELECT o.order_id, c.customer_name, c.customer_city
FROM orders o JOIN customer c USING (customer_id)
WHERE c.customer_id = 'C01' ORDER BY o.order_id;

-- Deletion: removing Kabir's order does not remove Kabir
BEGIN;
DELETE FROM order_item WHERE order_id = 'O104';
DELETE FROM orders     WHERE order_id = 'O104';
SELECT customer_id, customer_name FROM customer WHERE customer_id = 'C03';
ROLLBACK;
