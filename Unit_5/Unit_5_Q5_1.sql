-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 5
-- Question No. : 5.1
-- Practical    : PL/pgSQL Stored Procedure & Function Toolkit
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Payroll database in the schema "payroll". Safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS payroll CASCADE;
CREATE SCHEMA payroll;
SET search_path TO payroll;
SET client_min_messages = notice;

-- =====================================================================
-- PART 1: Tables and sample data
-- =====================================================================
CREATE TABLE employee (
    emp_id       VARCHAR(5)    PRIMARY KEY,
    emp_name     VARCHAR(80)   NOT NULL,
    department   VARCHAR(40)   NOT NULL,
    designation  VARCHAR(40)   NOT NULL,
    basic_pay    NUMERIC(10,2) NOT NULL CHECK (basic_pay > 0),
    loan_emi     NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (loan_emi >= 0),
    status       VARCHAR(10)   NOT NULL DEFAULT 'Active' CHECK (status IN ('Active', 'Inactive'))
);

CREATE TABLE salary_transaction (
    txn_id        INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    emp_id        VARCHAR(5)    NOT NULL REFERENCES employee(emp_id),
    pay_month     DATE          NOT NULL CHECK (EXTRACT(DAY FROM pay_month) = 1),   -- first day of month
    basic_pay     NUMERIC(10,2) NOT NULL,
    allowances    NUMERIC(10,2) NOT NULL,
    deductions    NUMERIC(10,2) NOT NULL,
    net_salary    NUMERIC(10,2) NOT NULL,
    processed_on  TIMESTAMP     NOT NULL DEFAULT now(),
    UNIQUE (emp_id, pay_month)                      -- one salary per employee per month
);

INSERT INTO employee VALUES
 ('E001', 'Aarav Sharma', 'Engineering', 'Senior Engineer', 85000,     0, 'Active'),
 ('E002', 'Diya Patel',   'Engineering', 'Engineer',        60000,  5000, 'Active'),
 ('E003', 'Kabir Singh',  'Engineering', 'Junior Engineer', 35000,     0, 'Active'),
 ('E004', 'Rohan Mehta',  'Engineering', 'Engineer',        45000, 90000, 'Active'),   -- loan EMI is too high
 ('E009', 'Neha Kapoor',  'Engineering', 'Engineer',        50000,     0, 'Inactive'), -- left the company
 ('E005', 'Ananya Iyer',  'HR',          'Manager',         70000,     0, 'Active'),
 ('E006', 'Ishita Roy',   'HR',          'Executive',       30000,  2000, 'Active'),
 ('E007', 'Vikram Nair',  'Sales',       'Manager',         65000,     0, 'Active'),
 ('E008', 'Meera Joshi',  'Sales',       'Executive',       28000,     0, 'Active');

SELECT * FROM employee ORDER BY emp_id;

-- =====================================================================
-- PART 2: Stored functions
--   allowances = 20% HRA + 10% DA + 1500 transport
--   deductions = 12% PF + 200 professional tax + income tax slab + loan EMI
--                (income tax: 10% of basic above 80000, 5% above 50000, else 0)
--   net salary = basic + allowances - deductions
-- =====================================================================
CREATE FUNCTION calc_allowances(p_basic NUMERIC) RETURNS NUMERIC AS $$
BEGIN
    IF p_basic IS NULL OR p_basic <= 0 THEN
        RAISE EXCEPTION 'Basic pay must be a positive number (got %)', p_basic
              USING ERRCODE = '22023';
    END IF;
    RETURN ROUND(p_basic * 0.20 + p_basic * 0.10 + 1500, 2);
END $$ LANGUAGE plpgsql IMMUTABLE;

-- p_loan_emi has a DEFAULT, so it may be left out when calling
CREATE FUNCTION calc_deductions(p_basic NUMERIC, p_loan_emi NUMERIC DEFAULT 0) RETURNS NUMERIC AS $$
DECLARE
    v_pf        NUMERIC;
    v_tax       NUMERIC;
    c_prof_tax  CONSTANT NUMERIC := 200;
BEGIN
    IF p_basic IS NULL OR p_basic <= 0 OR p_loan_emi IS NULL OR p_loan_emi < 0 THEN
        RAISE EXCEPTION 'Invalid input: basic pay % and loan EMI % must be non-negative numbers',
              p_basic, p_loan_emi USING ERRCODE = '22023';
    END IF;

    v_pf := p_basic * 0.12;
    IF p_basic > 80000 THEN
        v_tax := p_basic * 0.10;
    ELSIF p_basic > 50000 THEN
        v_tax := p_basic * 0.05;
    ELSE
        v_tax := 0;
    END IF;
    RETURN ROUND(v_pf + v_tax + c_prof_tax + p_loan_emi, 2);
END $$ LANGUAGE plpgsql IMMUTABLE;

CREATE FUNCTION calc_net_salary(p_basic NUMERIC, p_allowances NUMERIC, p_deductions NUMERIC)
RETURNS NUMERIC AS $$
DECLARE
    v_gross NUMERIC;
BEGIN
    IF p_basic IS NULL OR p_allowances IS NULL OR p_deductions IS NULL THEN
        RAISE EXCEPTION 'Basic pay, allowances and deductions are all required'
              USING ERRCODE = '22004';
    END IF;
    IF p_basic < 0 OR p_allowances < 0 OR p_deductions < 0 THEN
        RAISE EXCEPTION 'Negative amounts are not allowed' USING ERRCODE = '22023';
    END IF;
    v_gross := p_basic + p_allowances;
    IF p_deductions > v_gross THEN
        RAISE EXCEPTION 'Deductions (%) are more than the gross salary (%)', p_deductions, v_gross
              USING ERRCODE = '23514';
    END IF;
    RETURN ROUND(v_gross - p_deductions, 2);
END $$ LANGUAGE plpgsql IMMUTABLE;

-- =====================================================================
-- PART 3: Testing the functions (parameter passing)
-- =====================================================================
-- Positional parameters, valid input
SELECT calc_allowances(50000) AS allowances,
       calc_deductions(50000) AS deductions,                        -- loan EMI left at its default 0
       calc_net_salary(50000, calc_allowances(50000), calc_deductions(50000)) AS net_salary;

-- Named parameters, in any order, using the default for p_loan_emi and then overriding it
SELECT calc_deductions(p_basic => 50000)                     AS without_loan,
       calc_deductions(p_loan_emi => 5000, p_basic => 50000) AS with_5000_loan;

-- Invalid inputs: each of these raises an error
SELECT calc_allowances(-100);
SELECT calc_deductions(40000, -1);
SELECT calc_net_salary(NULL, 1000, 100);
SELECT calc_net_salary(10000, 5000, 20000);

-- The same errors can be caught inside PL/pgSQL (exception handling)
DO $$
DECLARE
    v_result NUMERIC;
BEGIN
    BEGIN
        v_result := calc_net_salary(10000, 5000, 20000);
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'Caught check_violation: %', SQLERRM;
        WHEN invalid_parameter_value THEN
            RAISE NOTICE 'Caught invalid_parameter_value: %', SQLERRM;
    END;
    BEGIN
        v_result := calc_net_salary(NULL, 1, 1);
    EXCEPTION
        WHEN null_value_not_allowed THEN
            RAISE NOTICE 'Caught null_value_not_allowed: %', SQLERRM;
    END;
END $$;

-- =====================================================================
-- PART 4: Stored procedure with variables, IF/ELSE, a cursor and a loop
-- Parameters: p_department and p_month are IN, the two counters are INOUT
-- (they come back to the caller).
-- =====================================================================
CREATE PROCEDURE process_monthly_payroll(
    IN    p_department TEXT,
    IN    p_month      DATE,
    INOUT p_processed  INT DEFAULT 0,
    INOUT p_skipped    INT DEFAULT 0)
LANGUAGE plpgsql AS $$
DECLARE
    v_month   DATE;
    -- an explicit cursor with a parameter
    emp_cur CURSOR (c_dept TEXT) FOR
        SELECT emp_id, emp_name, basic_pay, loan_emi
        FROM employee
        WHERE department = c_dept AND status = 'Active'
        ORDER BY emp_id;
    rec        RECORD;
    v_allow    NUMERIC;
    v_deduct   NUMERIC;
    v_net      NUMERIC;
BEGIN
    -- input validation
    IF p_department IS NULL OR p_month IS NULL THEN
        RAISE EXCEPTION 'Department and month are both required';
    END IF;

    v_month := date_trunc('month', p_month)::DATE;       -- any date in the month is accepted
    IF v_month > date_trunc('month', CURRENT_DATE)::DATE THEN
        RAISE EXCEPTION 'Cannot process payroll for a future month (%)', to_char(v_month, 'Mon YYYY');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM employee WHERE department = p_department AND status = 'Active') THEN
        RAISE EXCEPTION 'No active employees found in department "%"', p_department;
    END IF;

    p_processed := 0;
    p_skipped   := 0;

    OPEN emp_cur(p_department);
    LOOP
        FETCH emp_cur INTO rec;
        EXIT WHEN NOT FOUND;

        BEGIN   -- one employee's problem must not stop the whole run
            IF EXISTS (SELECT 1 FROM salary_transaction
                       WHERE emp_id = rec.emp_id AND pay_month = v_month) THEN
                RAISE NOTICE '% (%) is already paid for %, skipped',
                             rec.emp_id, rec.emp_name, to_char(v_month, 'Mon YYYY');
                p_skipped := p_skipped + 1;
            ELSE
                v_allow  := calc_allowances(rec.basic_pay);
                v_deduct := calc_deductions(rec.basic_pay, rec.loan_emi);
                v_net    := calc_net_salary(rec.basic_pay, v_allow, v_deduct);

                INSERT INTO salary_transaction (emp_id, pay_month, basic_pay, allowances, deductions, net_salary)
                VALUES (rec.emp_id, v_month, rec.basic_pay, v_allow, v_deduct, v_net);

                p_processed := p_processed + 1;
                RAISE NOTICE 'Paid % (%): net salary %', rec.emp_id, rec.emp_name, v_net;
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                RAISE WARNING 'Skipping % (%): %', rec.emp_id, rec.emp_name, SQLERRM;
                p_skipped := p_skipped + 1;
        END;
    END LOOP;
    CLOSE emp_cur;

    RAISE NOTICE 'Payroll for % % finished: % processed, % skipped',
                 p_department, to_char(v_month, 'Mon YYYY'), p_processed, p_skipped;
END $$;

-- =====================================================================
-- PART 5: Running the procedure with valid and invalid inputs
-- =====================================================================
-- Valid: Engineering for April 2026. E004 has a loan EMI larger than the
-- salary, so calc_net_salary raises an error. The procedure catches it,
-- prints a warning and carries on with the next employee. E009 is
-- Inactive, so the cursor never fetches that employee at all.
CALL process_monthly_payroll('Engineering', DATE '2026-04-01', 0, 0);

-- Running it again: nobody is paid twice
CALL process_monthly_payroll('Engineering', DATE '2026-04-01', 0, 0);

-- Valid, with named parameters and a date in the middle of the month
-- (it is converted to the first day of that month)
CALL process_monthly_payroll(p_department => 'HR', p_month => DATE '2026-04-17',
                             p_processed => 0, p_skipped => 0);

-- Valid: a different department and month
CALL process_monthly_payroll('Sales', DATE '2026-05-01', 0, 0);

-- Invalid inputs: each one stops with a clear error and changes nothing
CALL process_monthly_payroll('Marketing', DATE '2026-04-01', 0, 0);   -- unknown department
CALL process_monthly_payroll(NULL, DATE '2026-04-01', 0, 0);          -- missing department
CALL process_monthly_payroll('HR', DATE '2099-01-01', 0, 0);          -- future month

-- Results
SELECT st.emp_id, e.emp_name, e.department, st.pay_month,
       st.basic_pay, st.allowances, st.deductions, st.net_salary
FROM salary_transaction st JOIN employee e USING (emp_id)
ORDER BY st.pay_month, st.emp_id;

SELECT e.department, st.pay_month, COUNT(*) AS employees_paid,
       SUM(st.net_salary) AS total_net_salary
FROM salary_transaction st JOIN employee e USING (emp_id)
GROUP BY e.department, st.pay_month
ORDER BY st.pay_month, e.department;

-- Hand check for E001 (basic 85000, no loan):
--   allowances = 17000 + 8500 + 1500 = 27000
--   deductions = 10200 (PF) + 8500 (10% tax) + 200 = 18900
--   net        = 85000 + 27000 - 18900 = 93100
SELECT emp_id, net_salary, net_salary = 93100 AS matches_hand_calculation
FROM salary_transaction WHERE emp_id = 'E001';

-- =====================================================================
-- PART 6: A cursor used directly in SQL (declare, fetch, close)
-- A cursor reads a result set a few rows at a time.
-- =====================================================================
BEGIN;
DECLARE top_pay CURSOR FOR
    SELECT emp_id, net_salary FROM salary_transaction ORDER BY net_salary DESC;
FETCH 3 FROM top_pay;          -- first three rows
FETCH 2 FROM top_pay;          -- the next two rows
CLOSE top_pay;
COMMIT;
