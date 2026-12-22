-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 3
-- Question No. : 3.1
-- Practical    : Academic Records: DDL, DML & Constraints
-- Platform     : PostgreSQL 16
-- =====================================================================
-- The academic database lives in the schema "academic".
-- This script is safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS academic CASCADE;
CREATE SCHEMA academic;
SET search_path TO academic;
SET client_min_messages = notice;

-- =====================================================================
-- PART 1: DDL - CREATE TABLE with data types and constraints
-- =====================================================================
CREATE TABLE department (
    dept_id    INT          PRIMARY KEY,
    dept_name  VARCHAR(60)  NOT NULL UNIQUE,
    building   VARCHAR(40)
);

CREATE TABLE faculty (
    faculty_id    INT           PRIMARY KEY,
    faculty_name  VARCHAR(80)   NOT NULL,
    email         VARCHAR(100)  NOT NULL UNIQUE,
    dept_id       INT           NOT NULL REFERENCES department(dept_id),
    salary        NUMERIC(10,2) NOT NULL CHECK (salary > 0),
    hire_date     DATE          NOT NULL
);

CREATE TABLE student (
    student_id      INT          PRIMARY KEY,
    student_name    VARCHAR(80)  NOT NULL,
    email           VARCHAR(100) NOT NULL UNIQUE,
    gender          CHAR(1)      CHECK (gender IN ('M', 'F', 'O')),
    admission_year  SMALLINT     NOT NULL CHECK (admission_year BETWEEN 2000 AND 2100),
    cgpa            NUMERIC(4,2) CHECK (cgpa BETWEEN 0 AND 10),
    dept_id         INT          NOT NULL REFERENCES department(dept_id)
);

CREATE TABLE course (
    course_id     VARCHAR(8)   PRIMARY KEY,
    course_title  VARCHAR(80)  NOT NULL,
    credits       SMALLINT     NOT NULL CHECK (credits BETWEEN 1 AND 6),
    dept_id       INT          NOT NULL REFERENCES department(dept_id),
    faculty_id    INT          REFERENCES faculty(faculty_id)      -- instructor, may be unassigned
);

CREATE TABLE enrollment (
    enrollment_id  INT         GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id     INT         NOT NULL REFERENCES student(student_id),
    course_id      VARCHAR(8)  NOT NULL REFERENCES course(course_id),
    semester       SMALLINT    NOT NULL CHECK (semester BETWEEN 1 AND 8),
    grade          CHAR(1)     CHECK (grade IN ('A', 'B', 'C', 'D', 'F')),   -- NULL = not graded yet
    UNIQUE (student_id, course_id)
);

-- =====================================================================
-- PART 2: DML - INSERT sample data
-- =====================================================================
INSERT INTO department VALUES
 (10, 'Computer Science', 'Block A'),
 (20, 'Mathematics',      'Block B'),
 (30, 'Physics',          'Block C');

INSERT INTO faculty VALUES
 (201, 'Dr. Meena Kapoor', 'meena.kapoor@univ.edu', 10, 95000, '2015-07-01'),
 (202, 'Dr. Rakesh Jain',  'rakesh.jain@univ.edu',  10, 88000, '2018-01-15'),
 (203, 'Dr. Sunita Rao',   'sunita.rao@univ.edu',   20, 82000, '2012-08-20'),
 (204, 'Dr. Anil Desai',   'anil.desai@univ.edu',   30, 90000, '2016-06-10');

INSERT INTO course VALUES
 ('CS101', 'Programming Fundamentals', 4, 10, 201),
 ('CS201', 'Database Systems',         4, 10, 202),
 ('CS301', 'Operating Systems',        3, 10, 201),
 ('MA101', 'Calculus',                 4, 20, 203),
 ('MA201', 'Linear Algebra',           3, 20, 203),
 ('PH101', 'Mechanics',                4, 30, 204);

INSERT INTO student VALUES
 (1001, 'Aarav Sharma', 'aarav@univ.edu',  'M', 2024, 8.50, 10),
 (1002, 'Diya Patel',   'diya@univ.edu',   'F', 2024, 9.10, 10),
 (1003, 'Kabir Singh',  'kabir@univ.edu',  'M', 2023, 7.20, 20),
 (1004, 'Ananya Iyer',  'ananya@univ.edu', 'F', 2023, 8.80, 10),
 (1005, 'Ishita Roy',   'ishita@univ.edu', 'F', 2024, 7.90, 20),
 (1006, 'Rohan Mehta',  'rohan@univ.edu',  'M', 2022, 6.80, 30),
 (1007, 'Meera Joshi',  'meera@univ.edu',  'F', 2022, 8.20, 30),
 (1008, 'Vikram Nair',  'vikram@univ.edu', 'M', 2024, 7.40, 20),
 (1009, 'Neha Kapoor',  'neha@univ.edu',   'F', 2023, 6.50, 10);

INSERT INTO enrollment (student_id, course_id, semester, grade) VALUES
 (1001, 'CS101', 2, 'A'), (1001, 'CS201', 3, 'B'), (1001, 'MA101', 2, 'B'),
 (1002, 'CS101', 2, 'A'), (1002, 'CS201', 3, NULL),
 (1003, 'MA101', 3, 'C'), (1003, 'MA201', 4, 'B'),
 (1004, 'CS201', 4, 'A'), (1004, 'CS301', 4, 'B'),
 (1005, 'MA101', 2, 'B'),
 (1006, 'PH101', 6, 'C'), (1007, 'PH101', 6, 'B'),
 (1008, 'MA201', 2, NULL), (1009, 'CS101', 4, 'D');

SELECT 'department' AS tbl, COUNT(*) AS rows FROM department
UNION ALL SELECT 'faculty',    COUNT(*) FROM faculty
UNION ALL SELECT 'student',    COUNT(*) FROM student
UNION ALL SELECT 'course',     COUNT(*) FROM course
UNION ALL SELECT 'enrollment', COUNT(*) FROM enrollment;

SELECT s.student_id, s.student_name, d.dept_name, s.cgpa
FROM student s JOIN department d USING (dept_id) ORDER BY s.student_id;

-- =====================================================================
-- PART 3: DDL - ALTER TABLE operations
-- =====================================================================
-- 3a. ADD a column
ALTER TABLE student ADD COLUMN phone VARCHAR(10);

-- 3b. ADD a CHECK constraint on the new column
ALTER TABLE student ADD CONSTRAINT chk_student_phone CHECK (phone ~ '^[0-9]{10}$');

-- 3c. ADD a column with a default value and a rule
ALTER TABLE student ADD COLUMN status VARCHAR(10) NOT NULL DEFAULT 'Active'
      CHECK (status IN ('Active', 'Graduated', 'Suspended'));

-- 3d. RENAME a column
ALTER TABLE department RENAME COLUMN building TO building_name;

-- 3e. CHANGE a data type (wider salary column)
ALTER TABLE faculty ALTER COLUMN salary TYPE NUMERIC(12,2);

-- 3f. SET a default value
ALTER TABLE student ALTER COLUMN cgpa SET DEFAULT 0.00;

-- 3g. Make an optional column mandatory
ALTER TABLE course ALTER COLUMN faculty_id SET NOT NULL;

-- 3h. ADD then DROP a constraint
ALTER TABLE faculty ADD CONSTRAINT chk_faculty_hire CHECK (hire_date >= DATE '1990-01-01');
ALTER TABLE faculty DROP CONSTRAINT chk_faculty_hire;

-- 3i. DROP a column
ALTER TABLE student ADD COLUMN remarks TEXT;
ALTER TABLE student DROP COLUMN remarks;

-- 3j. DROP a table (a scratch copy of the enrolment structure)
CREATE TABLE enrollment_scratch (LIKE enrollment INCLUDING DEFAULTS);
DROP TABLE enrollment_scratch;

-- The structure of STUDENT after the changes
SELECT column_name, data_type, character_maximum_length AS max_len, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'academic' AND table_name = 'student'
ORDER BY ordinal_position;

-- =====================================================================
-- PART 4: DML - UPDATE selected records
-- =====================================================================
UPDATE student SET phone = '9810011111' WHERE student_id = 1001;
UPDATE student SET phone = '9820022222' WHERE student_id = 1002;

-- Correct one student's CGPA
UPDATE student SET cgpa = 8.90 WHERE student_id = 1003
RETURNING student_id, student_name, cgpa;

-- Enter a missing grade
UPDATE enrollment SET grade = 'A' WHERE student_id = 1002 AND course_id = 'CS201'
RETURNING student_id, course_id, grade;

-- 10 percent raise for Computer Science faculty only
UPDATE faculty SET salary = salary * 1.10 WHERE dept_id = 10
RETURNING faculty_id, faculty_name, salary;

-- Mark the final-year students (admitted 2022) as graduated
UPDATE student SET status = 'Graduated' WHERE admission_year = 2022;
SELECT student_id, student_name, admission_year, status FROM student ORDER BY student_id;

-- =====================================================================
-- PART 5: DML - DELETE safely
-- =====================================================================
-- Step 1: an unsafe delete is blocked. Student 1009 still has an enrolment
-- and the foreign key does not allow orphan rows.
DELETE FROM student WHERE student_id = 1009;

-- A department that still has faculty, students or courses cannot be removed either
DELETE FROM department WHERE dept_id = 30;

-- Step 2: safe delete. Look at the record first, then remove the child
-- rows and the parent in ONE transaction, so it is all or nothing.
SELECT s.student_id, s.student_name, COUNT(e.enrollment_id) AS enrolments
FROM student s LEFT JOIN enrollment e USING (student_id)
WHERE s.student_id = 1009
GROUP BY s.student_id, s.student_name;

BEGIN;
DELETE FROM enrollment WHERE student_id = 1009 RETURNING enrollment_id, course_id;
DELETE FROM student    WHERE student_id = 1009 RETURNING student_id, student_name;
COMMIT;

SELECT COUNT(*) AS students_left FROM student;
SELECT COUNT(*) AS enrolments_left FROM enrollment;

-- =====================================================================
-- PART 6: Constraints preventing invalid data
-- Every statement below fails with an ERROR and changes nothing.
-- =====================================================================
-- NOT NULL: the student name is missing
INSERT INTO student (student_id, student_name, email, admission_year, dept_id)
VALUES (1010, NULL, 'x1@univ.edu', 2024, 10);

-- UNIQUE: this email already belongs to another student
INSERT INTO student (student_id, student_name, email, admission_year, dept_id)
VALUES (1011, 'Copy Cat', 'aarav@univ.edu', 2024, 10);

-- CHECK: CGPA must be between 0 and 10
INSERT INTO student (student_id, student_name, email, admission_year, cgpa, dept_id)
VALUES (1012, 'High Scorer', 'x3@univ.edu', 2024, 11.5, 10);

-- CHECK: grade must be one of A, B, C, D, F
UPDATE enrollment SET grade = 'Z' WHERE student_id = 1001 AND course_id = 'CS101';

-- CHECK: phone must have exactly 10 digits
UPDATE student SET phone = '12345' WHERE student_id = 1001;

-- FOREIGN KEY: department 99 does not exist
INSERT INTO student (student_id, student_name, email, admission_year, dept_id)
VALUES (1013, 'Lost Student', 'x4@univ.edu', 2024, 99);

-- PRIMARY KEY: course id already exists
INSERT INTO course VALUES ('CS101', 'Duplicate Course', 3, 10, 201);

-- UNIQUE (student_id, course_id): the same student cannot enrol twice in a course
INSERT INTO enrollment (student_id, course_id, semester) VALUES (1001, 'CS101', 2);

-- The tables are unchanged by all the rejected statements
SELECT 'student' AS tbl, COUNT(*) AS rows FROM student
UNION ALL SELECT 'course',     COUNT(*) FROM course
UNION ALL SELECT 'enrollment', COUNT(*) FROM enrollment;
