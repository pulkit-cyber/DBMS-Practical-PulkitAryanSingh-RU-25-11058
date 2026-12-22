-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 5
-- Question No. : 5.2
-- Practical    : Automated Audit Trail Using Triggers
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Schema "audit_demo". Roles: app_admin, inventory_mgr, readonly_auditor.
-- Run this script as a superuser (for example postgres): it creates roles
-- and uses SET SESSION AUTHORIZATION to act as each of them.
-- Roles are shared by the whole server, so the script removes and
-- recreates them each time it runs. The roles have no password.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS audit_demo CASCADE;
DO $$
DECLARE
    r TEXT;
BEGIN
    FOREACH r IN ARRAY ARRAY['app_admin', 'inventory_mgr', 'readonly_auditor'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('DROP OWNED BY %I', r);
            EXECUTE format('DROP ROLE %I', r);
        END IF;
    END LOOP;
END $$;
CREATE SCHEMA audit_demo;
SET search_path TO audit_demo;
SET client_min_messages = notice;

-- =====================================================================
-- PART 1: Tables
-- =====================================================================
CREATE TABLE product (
    product_id    INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_name  VARCHAR(80)   NOT NULL,
    category      VARCHAR(40)   NOT NULL,
    price         NUMERIC(10,2) NOT NULL CHECK (price >= 0),
    stock         INT           NOT NULL CHECK (stock >= 0)
);

CREATE TABLE product_audit (
    audit_id      BIGINT        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id    INT           NOT NULL,          -- no foreign key: audit rows must outlive the product
    product_name  VARCHAR(80)   NOT NULL,
    operation     VARCHAR(6)    NOT NULL CHECK (operation IN ('UPDATE', 'DELETE')),
    old_price     NUMERIC(10,2),
    new_price     NUMERIC(10,2),
    old_stock     INT,
    new_stock     INT,
    changed_by    NAME          NOT NULL,          -- database user who made the change
    changed_at    TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- =====================================================================
-- PART 2: Trigger function and triggers
-- SECURITY DEFINER lets the trigger write to product_audit even though
-- the users who change products have no right to touch the audit table.
-- session_user is the real login, so the audit shows who really acted.
-- =====================================================================
CREATE FUNCTION fn_product_audit() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = audit_demo, pg_temp AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        INSERT INTO product_audit (product_id, product_name, operation,
                                   old_price, new_price, old_stock, new_stock, changed_by)
        VALUES (OLD.product_id, OLD.product_name, 'UPDATE',
                OLD.price, NEW.price, OLD.stock, NEW.stock, session_user);
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO product_audit (product_id, product_name, operation,
                                   old_price, new_price, old_stock, new_stock, changed_by)
        VALUES (OLD.product_id, OLD.product_name, 'DELETE',
                OLD.price, NULL, OLD.stock, NULL, session_user);
        RETURN OLD;
    END IF;
    RETURN NULL;
END $$;

-- Fires only when price or stock really changes
CREATE TRIGGER trg_product_update_audit
AFTER UPDATE OF price, stock ON product
FOR EACH ROW
WHEN (OLD.price IS DISTINCT FROM NEW.price OR OLD.stock IS DISTINCT FROM NEW.stock)
EXECUTE FUNCTION fn_product_audit();

-- Fires for every deleted product
CREATE TRIGGER trg_product_delete_audit
AFTER DELETE ON product
FOR EACH ROW
EXECUTE FUNCTION fn_product_audit();

INSERT INTO product (product_name, category, price, stock) VALUES
 ('Laptop',        'Electronics', 55000,  25),
 ('Smartphone',    'Electronics', 20000,  60),
 ('Headphones',    'Electronics',  2500, 120),
 ('Office Chair',  'Furniture',    7500,  40),
 ('Study Desk',    'Furniture',    9000,  30),
 ('Notebook Pack', 'Stationery',    250, 500);

SELECT * FROM product ORDER BY product_id;

-- =====================================================================
-- PART 3: Roles with least privilege
--   app_admin        : manages products (all four operations), can READ the
--                      audit trail but cannot change it
--   inventory_mgr    : reads products, adds new ones and changes ONLY price
--                      and stock; cannot delete, cannot see the audit table
--   readonly_auditor : reads products and the audit trail, nothing else
-- =====================================================================
CREATE ROLE app_admin        LOGIN;
CREATE ROLE inventory_mgr    LOGIN;
CREATE ROLE readonly_auditor LOGIN;

GRANT USAGE ON SCHEMA audit_demo TO app_admin, inventory_mgr, readonly_auditor;

GRANT SELECT, INSERT, UPDATE, DELETE ON product TO app_admin;
GRANT SELECT ON product_audit TO app_admin;

GRANT SELECT, INSERT ON product TO inventory_mgr;
GRANT UPDATE (price, stock) ON product TO inventory_mgr;

GRANT SELECT ON product, product_audit TO readonly_auditor;

-- Privilege matrix produced by the DBMS
SELECT r AS role,
       has_table_privilege(r, 'audit_demo.product', 'SELECT')        AS product_select,
       has_table_privilege(r, 'audit_demo.product', 'INSERT')        AS product_insert,
       has_column_privilege(r, 'audit_demo.product', 'price', 'UPDATE')        AS update_price,
       has_column_privilege(r, 'audit_demo.product', 'product_name', 'UPDATE') AS update_name,
       has_table_privilege(r, 'audit_demo.product', 'DELETE')        AS product_delete,
       has_table_privilege(r, 'audit_demo.product_audit', 'SELECT')  AS audit_select,
       has_table_privilege(r, 'audit_demo.product_audit', 'INSERT')  AS audit_insert
FROM (VALUES ('app_admin'), ('inventory_mgr'), ('readonly_auditor')) AS t(r);

-- =====================================================================
-- PART 4A: Acting as the ADMINISTRATOR
-- =====================================================================
SET SESSION AUTHORIZATION app_admin;
SELECT session_user AS acting_as;

-- permitted, and audited (price change)
UPDATE product SET price = 52000 WHERE product_id = 1;
-- permitted, and audited (delete)
DELETE FROM product WHERE product_id = 6;
-- permitted: the administrator can read the audit trail
SELECT audit_id, product_id, operation, old_price, new_price, changed_by FROM product_audit ORDER BY audit_id;
-- DENIED: nobody can write audit rows by hand
INSERT INTO product_audit (product_id, product_name, operation, changed_by)
VALUES (1, 'Laptop', 'UPDATE', 'someone_else');
-- DENIED: nobody can erase audit rows
DELETE FROM product_audit;
RESET SESSION AUTHORIZATION;

-- =====================================================================
-- PART 4B: Acting as the INVENTORY MANAGER
-- =====================================================================
SET SESSION AUTHORIZATION inventory_mgr;
SELECT session_user AS acting_as;

-- permitted
SELECT product_id, product_name, price, stock FROM product ORDER BY product_id;
-- permitted, and audited (stock sold: 60 -> 50)
UPDATE product SET stock = stock - 10 WHERE product_id = 2;
-- permitted, and audited (price and stock change in ONE row)
UPDATE product SET price = 2300, stock = stock + 50 WHERE product_id = 3;
-- permitted, not audited (a new product is not an update or delete)
INSERT INTO product (product_name, category, price, stock) VALUES ('Desk Lamp', 'Home', 1200, 80);
-- DENIED: no UPDATE right on the product_name column
UPDATE product SET product_name = 'Smartphone X' WHERE product_id = 2;
-- DENIED: no DELETE right
DELETE FROM product WHERE product_id = 4;
-- DENIED: the audit table is not visible to this role
SELECT * FROM product_audit;
RESET SESSION AUTHORIZATION;

-- =====================================================================
-- PART 4C: Acting as the READ-ONLY AUDITOR
-- =====================================================================
SET SESSION AUTHORIZATION readonly_auditor;
SELECT session_user AS acting_as;

-- permitted
SELECT COUNT(*) AS products_visible FROM product;
SELECT audit_id, product_id, product_name, operation, changed_by FROM product_audit ORDER BY audit_id;
-- DENIED
UPDATE product SET price = 1 WHERE product_id = 1;
DELETE FROM product WHERE product_id = 1;
INSERT INTO product (product_name, category, price, stock) VALUES ('Fake', 'None', 1, 1);
RESET SESSION AUTHORIZATION;

-- =====================================================================
-- PART 5: Verifying the audit trail
-- =====================================================================
SELECT COUNT(*) AS audit_rows_now FROM product_audit;

-- Changes that must NOT create audit rows:
-- (1) a change to a column that is not price or stock
UPDATE product SET product_name = 'Study Desk (Oak)' WHERE product_id = 5;
-- (2) an update that does not change any value
UPDATE product SET price = price WHERE product_id = 5;
-- (3) a change that is rolled back (the audit row is rolled back with it)
BEGIN;
UPDATE product SET stock = 0 WHERE product_id = 5;
ROLLBACK;
SELECT COUNT(*) AS audit_rows_unchanged FROM product_audit;

-- The complete audit trail: old and new values, operation, user, time
SELECT audit_id, product_id, product_name, operation,
       old_price, new_price, old_stock, new_stock,
       changed_by, to_char(changed_at, 'YYYY-MM-DD HH24:MI:SS') AS changed_at
FROM product_audit ORDER BY audit_id;

-- Summary: who did what
SELECT changed_by, operation, COUNT(*) AS changes
FROM product_audit GROUP BY changed_by, operation ORDER BY changed_by, operation;

-- Cross-check against the real data: the stock and price in the audit
-- trail match the current values for product 2 and product 3
SELECT p.product_id, p.product_name, p.price, p.stock,
       (SELECT new_stock FROM product_audit a WHERE a.product_id = p.product_id
        ORDER BY audit_id DESC LIMIT 1) AS last_audited_stock
FROM product p WHERE p.product_id IN (2, 3) ORDER BY p.product_id;
