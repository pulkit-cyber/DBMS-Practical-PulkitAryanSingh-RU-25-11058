-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 3
-- Question No. : 3.2
-- Practical    : Retail Analytics Using Joins, Subqueries & Aggregates
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Tables: CUSTOMER, PRODUCT, ORDERS, ORDER_ITEM in the schema "retail".
-- Revenue of an order line = quantity x unit_price (price at time of sale).
-- This script is safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS retail CASCADE;
CREATE SCHEMA retail;
SET search_path TO retail;
SET client_min_messages = notice;

CREATE TABLE customer (
    customer_id  INT          PRIMARY KEY,
    full_name    VARCHAR(80)  NOT NULL,
    email        VARCHAR(100) NOT NULL UNIQUE,
    city         VARCHAR(40)  NOT NULL
);

CREATE TABLE product (
    product_id    INT           PRIMARY KEY,
    product_name  VARCHAR(80)   NOT NULL,
    category      VARCHAR(40)   NOT NULL,
    unit_price    NUMERIC(10,2) NOT NULL CHECK (unit_price > 0)
);

CREATE TABLE orders (
    order_id     INT   PRIMARY KEY,
    customer_id  INT   NOT NULL REFERENCES customer(customer_id),
    order_date   DATE  NOT NULL
);

CREATE TABLE order_item (
    order_id    INT           NOT NULL REFERENCES orders(order_id),
    product_id  INT           NOT NULL REFERENCES product(product_id),
    quantity    INT           NOT NULL CHECK (quantity > 0),
    unit_price  NUMERIC(10,2) NOT NULL CHECK (unit_price > 0),
    PRIMARY KEY (order_id, product_id)
);

-- ---------------------------------------------------------------------
-- Sample data: 8 customers, 10 products, 14 orders
-- Customer 8 has never ordered. Products 109 and 110 have never been sold.
-- ---------------------------------------------------------------------
INSERT INTO customer VALUES
 (1, 'Aarav Sharma', 'aarav@example.com',  'Delhi'),
 (2, 'Diya Patel',   'diya@example.com',   'Mumbai'),
 (3, 'Kabir Singh',  'kabir@example.com',  'Delhi'),
 (4, 'Ananya Iyer',  'ananya@example.com', 'Chennai'),
 (5, 'Rohan Mehta',  'rohan@example.com',  'Pune'),
 (6, 'Ishita Roy',   'ishita@example.com', 'Kolkata'),
 (7, 'Vikram Nair',  'vikram@example.com', 'Kochi'),
 (8, 'Meera Joshi',  'meera@example.com',  'Jaipur');

INSERT INTO product VALUES
 (101, 'Laptop',        'Electronics',     55000),
 (102, 'Smartphone',    'Electronics',     20000),
 (103, 'Headphones',    'Electronics',      2500),
 (104, 'Office Chair',  'Furniture',        7500),
 (105, 'Study Desk',    'Furniture',        9000),
 (106, 'Notebook Pack', 'Stationery',        250),
 (107, 'Pen Set',       'Stationery',        400),
 (108, 'Water Bottle',  'Home & Kitchen',    600),
 (109, 'Desk Lamp',     'Home & Kitchen',   1200),
 (110, 'Backpack',      'Accessories',      1800);

INSERT INTO orders VALUES
 (1001, 1, '2026-01-05'), (1002, 2, '2026-01-18'), (1003, 3, '2026-01-25'),
 (1004, 1, '2026-02-03'), (1005, 4, '2026-02-14'), (1006, 5, '2026-02-20'),
 (1007, 2, '2026-03-02'), (1008, 6, '2026-03-10'), (1009, 3, '2026-03-15'),
 (1010, 7, '2026-03-28'), (1011, 4, '2026-04-04'), (1012, 1, '2026-04-12'),
 (1013, 5, '2026-04-19'), (1014, 6, '2026-04-27');

INSERT INTO order_item VALUES
 (1001, 101, 1, 55000), (1001, 103, 2, 2500),
 (1002, 102, 1, 20000), (1002, 106, 4,  250),
 (1003, 104, 2,  7500),
 (1004, 107, 5,   400), (1004, 108, 2,  600),
 (1005, 105, 1,  9000), (1005, 103, 1, 2500),
 (1006, 106, 10,  250), (1006, 107, 3,  400),
 (1007, 101, 1, 55000),
 (1008, 108, 3,   600), (1008, 106, 2,  250),
 (1009, 102, 1, 20000), (1009, 103, 1, 2500),
 (1010, 104, 1,  7500), (1010, 105, 1, 9000),
 (1011, 102, 2, 20000),
 (1012, 105, 1,  9000), (1012, 106, 6,  250),
 (1013, 103, 3,  2500),
 (1014, 107, 2,   400), (1014, 108, 1,  600);

SELECT 'customer' AS tbl, COUNT(*) AS rows FROM customer
UNION ALL SELECT 'product',    COUNT(*) FROM product
UNION ALL SELECT 'orders',     COUNT(*) FROM orders
UNION ALL SELECT 'order_item', COUNT(*) FROM order_item;

-- =====================================================================
-- Q1. Customer-wise order totals
-- LEFT JOIN keeps customers who never ordered (total 0).
-- =====================================================================
SELECT c.customer_id, c.full_name, c.city,
       COUNT(DISTINCT o.order_id)                      AS orders_placed,
       COALESCE(SUM(oi.quantity * oi.unit_price), 0)   AS total_spent
FROM customer c
LEFT JOIN orders     o  ON o.customer_id = c.customer_id
LEFT JOIN order_item oi ON oi.order_id   = o.order_id
GROUP BY c.customer_id, c.full_name, c.city
ORDER BY total_spent DESC, c.customer_id;

-- =====================================================================
-- Q2. Products that were never ordered
-- (a) LEFT JOIN ... IS NULL
-- =====================================================================
SELECT p.product_id, p.product_name, p.category, p.unit_price
FROM product p
LEFT JOIN order_item oi ON oi.product_id = p.product_id
WHERE oi.order_id IS NULL
ORDER BY p.product_id;

-- (b) The same answer with a CORRELATED subquery (NOT EXISTS)
SELECT p.product_id, p.product_name
FROM product p
WHERE NOT EXISTS (SELECT 1 FROM order_item oi WHERE oi.product_id = p.product_id)
ORDER BY p.product_id;

-- =====================================================================
-- Q3. Highest-value order
-- NON-CORRELATED subquery: the maximum order value is computed once.
-- =====================================================================
SELECT o.order_id, c.full_name, o.order_date,
       SUM(oi.quantity * oi.unit_price) AS order_value
FROM orders o
JOIN customer   c  ON c.customer_id = o.customer_id
JOIN order_item oi ON oi.order_id   = o.order_id
GROUP BY o.order_id, c.full_name, o.order_date
HAVING SUM(oi.quantity * oi.unit_price) = (
        SELECT MAX(order_value)
        FROM (SELECT SUM(quantity * unit_price) AS order_value
              FROM order_item GROUP BY order_id) AS order_totals);

-- =====================================================================
-- Q4. Monthly revenue
-- =====================================================================
SELECT to_char(o.order_date, 'YYYY-MM')           AS month,
       COUNT(DISTINCT o.order_id)                 AS orders,
       SUM(oi.quantity)                           AS units_sold,
       SUM(oi.quantity * oi.unit_price)           AS revenue
FROM orders o
JOIN order_item oi ON oi.order_id = o.order_id
GROUP BY to_char(o.order_date, 'YYYY-MM')
ORDER BY month;

-- =====================================================================
-- Q5. Category-wise sales (with each category's share of total revenue)
-- =====================================================================
SELECT p.category,
       SUM(oi.quantity)                                    AS units_sold,
       SUM(oi.quantity * oi.unit_price)                    AS revenue,
       ROUND(100.0 * SUM(oi.quantity * oi.unit_price)
             / SUM(SUM(oi.quantity * oi.unit_price)) OVER (), 2) AS percent_of_revenue
FROM order_item oi
JOIN product p ON p.product_id = oi.product_id
GROUP BY p.category
ORDER BY revenue DESC;

-- =====================================================================
-- Q6. Customers spending above the average customer
-- The subquery in HAVING is NON-CORRELATED: it gives the average of the
-- totals of all customers who have ordered.
-- =====================================================================
SELECT c.customer_id, c.full_name,
       SUM(oi.quantity * oi.unit_price) AS total_spent
FROM customer c
JOIN orders     o  ON o.customer_id = c.customer_id
JOIN order_item oi ON oi.order_id   = o.order_id
GROUP BY c.customer_id, c.full_name
HAVING SUM(oi.quantity * oi.unit_price) > (
        SELECT AVG(customer_total)
        FROM (SELECT SUM(oi2.quantity * oi2.unit_price) AS customer_total
              FROM orders o2
              JOIN order_item oi2 ON oi2.order_id = o2.order_id
              GROUP BY o2.customer_id) AS totals)
ORDER BY total_spent DESC;

-- The average used above, for reference
SELECT ROUND(AVG(customer_total), 2) AS average_customer_spend
FROM (SELECT SUM(oi.quantity * oi.unit_price) AS customer_total
      FROM orders o JOIN order_item oi ON oi.order_id = o.order_id
      GROUP BY o.customer_id) AS totals;

-- =====================================================================
-- Extra queries using GROUP BY ... HAVING and a CORRELATED subquery
-- =====================================================================
-- Repeat customers: more than one order
SELECT c.full_name, COUNT(*) AS orders_placed
FROM customer c JOIN orders o USING (customer_id)
GROUP BY c.full_name
HAVING COUNT(*) > 1
ORDER BY orders_placed DESC, c.full_name;

-- Categories with revenue above 10,000
SELECT p.category, SUM(oi.quantity * oi.unit_price) AS revenue
FROM order_item oi JOIN product p ON p.product_id = oi.product_id
GROUP BY p.category
HAVING SUM(oi.quantity * oi.unit_price) > 10000
ORDER BY revenue DESC;

-- Orders worth more than the same customer's own average order value.
-- The inner query refers to ov.customer_id of the outer row: CORRELATED.
WITH order_value AS (
    SELECT o.order_id, o.customer_id, o.order_date,
           SUM(oi.quantity * oi.unit_price) AS value
    FROM orders o JOIN order_item oi ON oi.order_id = o.order_id
    GROUP BY o.order_id, o.customer_id, o.order_date
)
SELECT ov.order_id, c.full_name, ov.order_date, ov.value,
       (SELECT ROUND(AVG(x.value), 2) FROM order_value x
        WHERE x.customer_id = ov.customer_id) AS customers_average_order
FROM order_value ov
JOIN customer c ON c.customer_id = ov.customer_id
WHERE ov.value > (SELECT AVG(x.value) FROM order_value x WHERE x.customer_id = ov.customer_id)
ORDER BY ov.order_id;
