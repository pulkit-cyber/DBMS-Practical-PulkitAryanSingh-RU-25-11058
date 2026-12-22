-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 4
-- Question No. : 4.1
-- Practical    : Functional Dependency & Candidate-Key Analyzer
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Relation: UNIVERSITY_RECORD(Student_ID, Student_Name, Dept_ID, Dept_Name,
--           Course_ID, Course_Name, Faculty_ID, Faculty_Name, Grade)
-- Everything lives in the schema "fd_analysis". Attribute closures, keys
-- and dependency types are computed by PL/pgSQL code, not typed by hand.
-- This script is safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS fd_analysis CASCADE;
CREATE SCHEMA fd_analysis;
SET search_path TO fd_analysis;
SET client_min_messages = notice;

-- =====================================================================
-- STEP 1: Realistic functional dependencies
-- =====================================================================
-- Assumptions about the university:
--   * a student has one name and belongs to exactly one department
--   * a department id gives one department name
--   * a course has one name and is taught by exactly one faculty member
--   * a faculty id gives one faculty name
--   * a student gets one grade in each course
--
--   FD1: Student_ID            -> Student_Name, Dept_ID
--   FD2: Dept_ID               -> Dept_Name
--   FD3: Course_ID             -> Course_Name, Faculty_ID
--   FD4: Faculty_ID            -> Faculty_Name
--   FD5: Student_ID, Course_ID -> Grade
--
-- Scenario "A" is this realistic set. Scenario "B" is a what-if used later
-- to show how two candidate keys appear: each faculty member teaches
-- exactly one course (extra FD6: Faculty_ID -> Course_ID).

CREATE TABLE attribute (
    attr_no    INT  PRIMARY KEY,         -- bit position used for subsets
    attr_name  TEXT NOT NULL UNIQUE
);
INSERT INTO attribute VALUES
 (1, 'Student_ID'), (2, 'Student_Name'), (3, 'Dept_ID'), (4, 'Dept_Name'),
 (5, 'Course_ID'),  (6, 'Course_Name'),  (7, 'Faculty_ID'), (8, 'Faculty_Name'),
 (9, 'Grade');

CREATE TABLE fd (
    fd_id   SERIAL PRIMARY KEY,
    fd_set  TEXT   NOT NULL,             -- 'A' or 'B'
    label   TEXT   NOT NULL,
    lhs     TEXT[] NOT NULL,
    rhs     TEXT[] NOT NULL
);
INSERT INTO fd (fd_set, label, lhs, rhs) VALUES
 ('A', 'FD1', '{Student_ID}',             '{Student_Name,Dept_ID}'),
 ('A', 'FD2', '{Dept_ID}',                '{Dept_Name}'),
 ('A', 'FD3', '{Course_ID}',              '{Course_Name,Faculty_ID}'),
 ('A', 'FD4', '{Faculty_ID}',             '{Faculty_Name}'),
 ('A', 'FD5', '{Student_ID,Course_ID}',   '{Grade}'),
 ('B', 'FD1', '{Student_ID}',             '{Student_Name,Dept_ID}'),
 ('B', 'FD2', '{Dept_ID}',                '{Dept_Name}'),
 ('B', 'FD3', '{Course_ID}',              '{Course_Name,Faculty_ID}'),
 ('B', 'FD4', '{Faculty_ID}',             '{Faculty_Name}'),
 ('B', 'FD5', '{Student_ID,Course_ID}',   '{Grade}'),
 ('B', 'FD6', '{Faculty_ID}',             '{Course_ID}');

SELECT fd_set, label, array_to_string(lhs, ', ') || '  ->  ' || array_to_string(rhs, ', ') AS dependency
FROM fd ORDER BY fd_set, fd_id;

-- ---------------------------------------------------------------------
-- Check the FDs against real data. A dependency X -> Y holds in the data
-- when no value of X is linked to two different values of Y.
-- ---------------------------------------------------------------------
CREATE TABLE university_record (
    student_id TEXT, student_name TEXT, dept_id TEXT, dept_name TEXT,
    course_id TEXT, course_name TEXT, faculty_id TEXT, faculty_name TEXT, grade TEXT
);
INSERT INTO university_record VALUES
 ('S01', 'Aarav Sharma', 'CS', 'Computer Science', 'CS101', 'Programming',      'F1', 'Dr. Meena Kapoor', 'A'),
 ('S01', 'Aarav Sharma', 'CS', 'Computer Science', 'CS102', 'Database Systems', 'F2', 'Dr. Rakesh Jain',  'B'),
 ('S02', 'Diya Patel',   'CS', 'Computer Science', 'CS101', 'Programming',      'F1', 'Dr. Meena Kapoor', 'B'),
 ('S02', 'Diya Patel',   'CS', 'Computer Science', 'MA101', 'Calculus',         'F3', 'Dr. Sunita Rao',   'A'),
 ('S03', 'Kabir Singh',  'MA', 'Mathematics',      'MA101', 'Calculus',         'F3', 'Dr. Sunita Rao',   'C'),
 ('S03', 'Kabir Singh',  'MA', 'Mathematics',      'CS102', 'Database Systems', 'F2', 'Dr. Rakesh Jain',  'B'),
 ('S04', 'Ananya Iyer',  'PH', 'Physics',          'PH101', 'Mechanics',        'F4', 'Dr. Anil Desai',   'A'),
 ('S04', 'Ananya Iyer',  'PH', 'Physics',          'CS101', 'Programming',      'F1', 'Dr. Meena Kapoor', 'A');

CREATE FUNCTION fd_violations(p_lhs TEXT[], p_rhs TEXT[]) RETURNS BIGINT AS $$
DECLARE n BIGINT;
BEGIN
    EXECUTE format(
        'SELECT COUNT(*) FROM (SELECT 1 FROM fd_analysis.university_record
                               GROUP BY %s HAVING COUNT(DISTINCT (%s)) > 1) v',
        array_to_string(p_lhs, ', '), array_to_string(p_rhs, ', '))
    INTO n;
    RETURN n;
END $$ LANGUAGE plpgsql;

SELECT label, array_to_string(lhs, ', ') || ' -> ' || array_to_string(rhs, ', ') AS dependency,
       fd_violations(lhs, rhs) AS violations,
       CASE WHEN fd_violations(lhs, rhs) = 0 THEN 'holds in the data' ELSE 'VIOLATED' END AS verdict
FROM fd WHERE fd_set = 'A' ORDER BY fd_id;

-- A wrong dependency is caught (a department has many students):
SELECT 'Dept_ID -> Student_ID' AS dependency,
       fd_violations('{Dept_ID}', '{Student_ID}') AS violations,
       'VIOLATED, so it is not a real dependency' AS verdict;

-- =====================================================================
-- STEP 2: Attribute closure
-- X+ is the set of all attributes that X determines, directly or through
-- a chain of dependencies. Rule: if lhs is inside the closure, add rhs.
-- =====================================================================
CREATE FUNCTION attr_closure(p_attrs TEXT[], p_set TEXT) RETURNS TEXT[] AS $$
DECLARE
    result  TEXT[] := p_attrs;
    changed BOOLEAN := TRUE;
    r       RECORD;
BEGIN
    WHILE changed LOOP
        changed := FALSE;
        FOR r IN SELECT lhs, rhs FROM fd WHERE fd_set = p_set ORDER BY fd_id LOOP
            IF r.lhs <@ result AND NOT (r.rhs <@ result) THEN
                SELECT array_agg(DISTINCT x ORDER BY x) INTO result FROM unnest(result || r.rhs) AS x;
                changed := TRUE;
            END IF;
        END LOOP;
    END LOOP;
    RETURN (SELECT array_agg(x ORDER BY x) FROM unnest(result) AS x);
END $$ LANGUAGE plpgsql STABLE;

-- The same calculation, but showing every step
CREATE FUNCTION closure_trace(p_attrs TEXT[], p_set TEXT)
RETURNS TABLE (step INT, rule_applied TEXT, closure_so_far TEXT) AS $$
DECLARE
    result  TEXT[] := p_attrs;
    changed BOOLEAN := TRUE;
    r       RECORD;
BEGIN
    step := 0; rule_applied := 'start'; closure_so_far := array_to_string(result, ', ');
    RETURN NEXT;
    WHILE changed LOOP
        changed := FALSE;
        FOR r IN SELECT label, lhs, rhs FROM fd WHERE fd_set = p_set ORDER BY fd_id LOOP
            IF r.lhs <@ result AND NOT (r.rhs <@ result) THEN
                SELECT array_agg(DISTINCT x ORDER BY x) INTO result FROM unnest(result || r.rhs) AS x;
                changed := TRUE;
                step := step + 1;
                rule_applied := r.label || ': ' || array_to_string(r.lhs, ',') || ' -> ' || array_to_string(r.rhs, ',');
                closure_so_far := array_to_string(result, ', ');
                RETURN NEXT;
            END IF;
        END LOOP;
    END LOOP;
END $$ LANGUAGE plpgsql STABLE;

-- Closure of {Student_ID, Course_ID}: it reaches all 9 attributes
SELECT * FROM closure_trace('{Student_ID,Course_ID}', 'A');

-- Closures of the single attributes and other sets
SELECT * FROM closure_trace('{Student_ID}', 'A');
SELECT * FROM closure_trace('{Course_ID}',  'A');
SELECT * FROM closure_trace('{Dept_ID}',    'A');
SELECT * FROM closure_trace('{Faculty_ID}', 'A');
SELECT * FROM closure_trace('{Student_ID,Faculty_ID}', 'A');

-- Summary of closures, with a yes/no on "is it a super key?"
SELECT array_to_string(x, ', ') AS attribute_set,
       array_to_string(attr_closure(x, 'A'), ', ') AS closure,
       (attr_closure(x, 'A') @> (SELECT array_agg(attr_name) FROM attribute)) AS determines_all_9_attributes
FROM (VALUES ('{Student_ID}'::TEXT[]), ('{Course_ID}'), ('{Student_ID,Course_ID}'),
             ('{Student_ID,Faculty_ID}'), ('{Dept_ID}'), ('{Faculty_ID}')) AS t(x);

-- =====================================================================
-- STEP 3: Super keys and candidate keys
-- Every non-empty subset of the 9 attributes (511 subsets) is tested.
--   super key     : closure contains all attributes
--   candidate key : a super key with no smaller super key inside it
-- =====================================================================
CREATE FUNCTION subset_of(mask INT) RETURNS TEXT[] AS $$
    SELECT array_agg(attr_name ORDER BY attr_no)
    FROM attribute WHERE (mask >> (attr_no - 1)) & 1 = 1
$$ LANGUAGE sql STABLE;

CREATE TABLE key_analysis (
    fd_set        TEXT,
    mask          INT,
    attrs         TEXT[],
    is_super_key  BOOLEAN,
    is_candidate  BOOLEAN,
    PRIMARY KEY (fd_set, mask)
);

INSERT INTO key_analysis (fd_set, mask, attrs, is_super_key)
SELECT s.fd_set, m, subset_of(m),
       attr_closure(subset_of(m), s.fd_set) @> (SELECT array_agg(attr_name) FROM attribute)
FROM (VALUES ('A'), ('B')) AS s(fd_set), generate_series(1, 511) AS m;

UPDATE key_analysis k
SET is_candidate = k.is_super_key
    AND NOT EXISTS (SELECT 1 FROM key_analysis k2
                    WHERE k2.fd_set = k.fd_set AND k2.is_super_key
                      AND k2.mask <> k.mask AND (k2.mask & k.mask) = k2.mask);

-- How many of the 511 subsets are super keys, and how many are candidate keys
SELECT fd_set,
       COUNT(*) FILTER (WHERE is_super_key) AS super_keys,
       COUNT(*) FILTER (WHERE is_candidate) AS candidate_keys
FROM key_analysis GROUP BY fd_set ORDER BY fd_set;

-- Candidate keys
SELECT fd_set, array_to_string(attrs, ', ') AS candidate_key
FROM key_analysis WHERE is_candidate ORDER BY fd_set, attrs;

-- A few super keys that are NOT candidate keys (they contain extra attributes)
SELECT array_to_string(attrs, ', ') AS super_key_but_not_candidate, cardinality(attrs) AS size
FROM key_analysis
WHERE fd_set = 'A' AND is_super_key AND NOT is_candidate
ORDER BY cardinality(attrs), attrs LIMIT 5;

-- Why {Student_ID, Course_ID} is the only key in scenario A:
-- Student_ID and Course_ID never appear on the right side of any FD, so
-- every key must contain both, and together they already reach everything.
SELECT a.attr_name AS never_determined_by_others
FROM attribute a
WHERE NOT EXISTS (SELECT 1 FROM fd WHERE fd_set = 'A' AND a.attr_name = ANY (rhs))
ORDER BY a.attr_no;

-- =====================================================================
-- STEP 4: Candidate, primary and super keys (scenario A and B)
-- =====================================================================
-- Scenario A : candidate key = {Student_ID, Course_ID}.
--              It is also the PRIMARY KEY, since it is the only candidate.
-- Scenario B : two candidate keys exist: {Student_ID, Course_ID} and
--              {Student_ID, Faculty_ID}. The designer must pick ONE as the
--              primary key. {Student_ID, Course_ID} is chosen because
--              Course_ID is a stable short code used everywhere, while the
--              other key depends on the faculty assignment, which can change.
--              The other candidate becomes an alternate key (UNIQUE).
-- Super key  : any set that contains a candidate key, for example
--              {Student_ID, Course_ID, Grade} or all 9 attributes.

-- =====================================================================
-- STEP 5: Partial and transitive dependencies (scenario A)
-- Prime attributes = attributes inside some candidate key.
--   partial    : a part of a candidate key determines a non-prime attribute
--   transitive : a non-prime set (not a key) determines a non-prime attribute
--   full       : the whole candidate key determines the attribute
-- =====================================================================
CREATE TABLE fd_classification AS
WITH prime AS (
    SELECT DISTINCT unnest(attrs) AS attr FROM key_analysis WHERE fd_set = 'A' AND is_candidate
),
single AS (
    SELECT label, lhs, unnest(rhs) AS dependent FROM fd WHERE fd_set = 'A'
)
SELECT s.label,
       array_to_string(s.lhs, ', ') AS determinant,
       s.dependent,
       CASE
           WHEN s.dependent IN (SELECT attr FROM prime)                    THEN 'dependent is prime'
           WHEN EXISTS (SELECT 1 FROM key_analysis k
                        WHERE k.fd_set = 'A' AND k.is_candidate
                          AND s.lhs <@ k.attrs AND NOT (k.attrs <@ s.lhs)) THEN 'PARTIAL dependency'
           WHEN NOT (s.lhs && (SELECT array_agg(attr) FROM prime))         THEN 'TRANSITIVE dependency'
           ELSE 'full dependency'
       END AS kind
FROM single s;

SELECT * FROM fd_classification ORDER BY label, dependent;

-- Reading the result (the table lists the stated FDs; derived ones follow):
--   Partial   : Student_ID -> Student_Name, Dept_ID   (and so also Dept_Name)
--               Course_ID  -> Course_Name, Faculty_ID (and so also Faculty_Name)
--               Each depends on only PART of the key {Student_ID, Course_ID}.
--   Transitive: Dept_ID    -> Dept_Name      (Student_ID -> Dept_ID -> Dept_Name)
--               Faculty_ID -> Faculty_Name   (Course_ID -> Faculty_ID -> Faculty_Name)
--   Full      : {Student_ID, Course_ID} -> Grade
-- Partial dependencies break 2NF and transitive dependencies break 3NF,
-- so UNIVERSITY_RECORD must be decomposed (see practical 4.2 for the steps).
