-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 2
-- Question No. : 2.3
-- Practical    : Relational Algebra Query Workbench
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Every relational algebra expression is written in a comment and then run
-- as SQL step by step, so that the intermediate relations can be seen.
-- Symbols:  σ selection   π projection   ⋈ natural join   × product
--           ∪ union       − difference   ÷ division
-- Objects live in the schema "relalg". This script is safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS relalg CASCADE;
CREATE SCHEMA relalg;
SET search_path TO relalg;
SET client_min_messages = notice;

-- ---------------------------------------------------------------------
-- Relations
-- STUDENT(Student_ID, Name, Dept_ID)        DEPARTMENT(Dept_ID, Dept_Name)
-- COURSE(Course_ID, Title, Dept_ID)         ENROLLMENT(Student_ID, Course_ID, Grade)
-- ---------------------------------------------------------------------
CREATE TABLE department (
    dept_id    VARCHAR(4)  PRIMARY KEY,
    dept_name  VARCHAR(40) NOT NULL UNIQUE
);
CREATE TABLE student (
    student_id  VARCHAR(4)  PRIMARY KEY,
    name        VARCHAR(60) NOT NULL,
    dept_id     VARCHAR(4)  NOT NULL REFERENCES department(dept_id)
);
CREATE TABLE course (
    course_id  VARCHAR(6)  PRIMARY KEY,
    title      VARCHAR(60) NOT NULL,
    dept_id    VARCHAR(4)  NOT NULL REFERENCES department(dept_id)
);
CREATE TABLE enrollment (
    student_id  VARCHAR(4) NOT NULL REFERENCES student(student_id),
    course_id   VARCHAR(6) NOT NULL REFERENCES course(course_id),
    grade       CHAR(1),
    PRIMARY KEY (student_id, course_id)
);

INSERT INTO department VALUES ('CS', 'Computer Science'), ('MA', 'Mathematics'), ('PH', 'Physics');

INSERT INTO student VALUES
 ('S01', 'Aarav Sharma', 'CS'), ('S02', 'Diya Patel',   'CS'),
 ('S03', 'Kabir Singh',  'MA'), ('S04', 'Ananya Iyer',  'CS'),
 ('S05', 'Ishita Roy',   'MA'), ('S06', 'Rohan Mehta',  'PH'),
 ('S07', 'Meera Joshi',  'CS'), ('S08', 'Vikram Nair',  'MA');

INSERT INTO course VALUES
 ('CS101', 'Programming',      'CS'), ('CS102', 'Database Systems', 'CS'),
 ('CS103', 'Operating Systems','CS'), ('MA101', 'Calculus',         'MA'),
 ('MA102', 'Linear Algebra',   'MA'), ('PH101', 'Mechanics',        'PH');

INSERT INTO enrollment VALUES
 ('S01', 'CS101', 'A'), ('S01', 'CS102', 'B'), ('S01', 'CS103', 'A'),
 ('S02', 'CS101', 'B'), ('S02', 'CS102', 'A'),
 ('S03', 'MA101', 'A'), ('S03', 'CS102', 'C'),
 ('S04', 'CS101', 'A'), ('S04', 'CS102', 'A'), ('S04', 'CS103', 'B'),
 ('S05', 'MA101', 'B'),
 ('S06', 'CS101', 'C'),
 ('S07', 'CS102', 'B');

SELECT * FROM department ORDER BY dept_id;
SELECT * FROM student    ORDER BY student_id;
SELECT * FROM course     ORDER BY course_id;
SELECT * FROM enrollment ORDER BY student_id, course_id;

-- =====================================================================
-- QUERY 1: Students of the Computer Science department
--   R1     = σ Dept_Name='Computer Science' (DEPARTMENT)
--   R2     = STUDENT ⋈ R1
--   Result = π Name (R2)
-- =====================================================================
CREATE TEMP TABLE q1_r1 AS SELECT * FROM department WHERE dept_name = 'Computer Science';
SELECT * FROM q1_r1;                                           -- intermediate R1

CREATE TEMP TABLE q1_r2 AS SELECT * FROM student JOIN q1_r1 USING (dept_id);
SELECT * FROM q1_r2 ORDER BY student_id;                       -- intermediate R2

SELECT DISTINCT name FROM q1_r2 ORDER BY name;                 -- RESULT

-- =====================================================================
-- QUERY 2: Students enrolled in the course 'Database Systems'
--   R1     = σ Title='Database Systems' (COURSE)
--   R2     = ENROLLMENT ⋈ R1
--   R3     = STUDENT ⋈ R2
--   Result = π Student_ID, Name (R3)
-- =====================================================================
CREATE TEMP TABLE q2_r1 AS SELECT * FROM course WHERE title = 'Database Systems';
SELECT * FROM q2_r1;                                           -- intermediate R1

CREATE TEMP TABLE q2_r2 AS SELECT e.student_id, e.course_id, e.grade, r.title
                           FROM enrollment e JOIN q2_r1 r USING (course_id);
SELECT * FROM q2_r2 ORDER BY student_id;                       -- intermediate R2

CREATE TEMP TABLE q2_r3 AS SELECT s.student_id, s.name, s.dept_id, r.course_id, r.grade
                           FROM student s JOIN q2_r2 r USING (student_id);
SELECT * FROM q2_r3 ORDER BY student_id;                       -- intermediate R3

SELECT DISTINCT student_id, name FROM q2_r3 ORDER BY student_id;   -- RESULT

-- =====================================================================
-- QUERY 3: Courses with no enrolments
--   R1     = π Course_ID (COURSE)
--   R2     = π Course_ID (ENROLLMENT)
--   R3     = R1 − R2
--   Result = π Course_ID, Title (COURSE ⋈ R3)
-- =====================================================================
CREATE TEMP TABLE q3_r1 AS SELECT DISTINCT course_id FROM course;
SELECT * FROM q3_r1 ORDER BY course_id;                        -- intermediate R1

CREATE TEMP TABLE q3_r2 AS SELECT DISTINCT course_id FROM enrollment;
SELECT * FROM q3_r2 ORDER BY course_id;                        -- intermediate R2

CREATE TEMP TABLE q3_r3 AS SELECT course_id FROM q3_r1 EXCEPT SELECT course_id FROM q3_r2;
SELECT * FROM q3_r3 ORDER BY course_id;                        -- intermediate R3

SELECT DISTINCT c.course_id, c.title
FROM course c JOIN q3_r3 USING (course_id) ORDER BY c.course_id;   -- RESULT

-- =====================================================================
-- QUERY 4: Students enrolled in EVERY course offered by Computer Science
-- Division:  ENROLLMENT(Student_ID, Course_ID) ÷ CSCOURSES(Course_ID)
-- Division written with basic operators:
--   R1 = π Course_ID (σ Dept_Name='Computer Science' (COURSE ⋈ DEPARTMENT))   courses required
--   R2 = π Student_ID, Course_ID (ENROLLMENT)
--   R3 = π Student_ID (R2) × R1          every (student, required course) pair
--   R4 = R3 − R2                         pairs that are missing
--   R5 = π Student_ID (R4)               students missing at least one course
--   R6 = π Student_ID (R2) − R5          students missing none
--   Result = π Name (STUDENT ⋈ R6)
-- =====================================================================
CREATE TEMP TABLE q4_r1 AS
    SELECT DISTINCT c.course_id
    FROM course c JOIN department d USING (dept_id)
    WHERE d.dept_name = 'Computer Science';
SELECT * FROM q4_r1 ORDER BY course_id;                        -- intermediate R1

CREATE TEMP TABLE q4_r2 AS SELECT DISTINCT student_id, course_id FROM enrollment;
SELECT * FROM q4_r2 ORDER BY student_id, course_id;            -- intermediate R2

CREATE TEMP TABLE q4_r3 AS
    SELECT s.student_id, r.course_id
    FROM (SELECT DISTINCT student_id FROM q4_r2) s CROSS JOIN q4_r1 r;
SELECT COUNT(*) AS pairs_in_r3 FROM q4_r3;                     -- intermediate R3 (size only)

CREATE TEMP TABLE q4_r4 AS
    SELECT student_id, course_id FROM q4_r3
    EXCEPT
    SELECT student_id, course_id FROM q4_r2;
SELECT * FROM q4_r4 ORDER BY student_id, course_id;            -- intermediate R4: missing pairs

CREATE TEMP TABLE q4_r5 AS SELECT DISTINCT student_id FROM q4_r4;
SELECT * FROM q4_r5 ORDER BY student_id;                       -- intermediate R5

CREATE TEMP TABLE q4_r6 AS
    SELECT student_id FROM (SELECT DISTINCT student_id FROM q4_r2) x
    EXCEPT
    SELECT student_id FROM q4_r5;
SELECT * FROM q4_r6 ORDER BY student_id;                       -- intermediate R6

SELECT s.student_id, s.name
FROM student s JOIN q4_r6 USING (student_id) ORDER BY s.student_id;   -- RESULT

-- Cross-check with the usual "NOT EXISTS ... NOT EXISTS" form of division
SELECT s.student_id, s.name
FROM student s
WHERE NOT EXISTS (
        SELECT 1 FROM q4_r1 c
        WHERE NOT EXISTS (SELECT 1 FROM enrollment e
                          WHERE e.student_id = s.student_id AND e.course_id = c.course_id))
  AND EXISTS (SELECT 1 FROM enrollment e WHERE e.student_id = s.student_id)
ORDER BY s.student_id;

-- =====================================================================
-- QUERY 5: Students enrolled in either CS101 or MA101
--   R1     = π Student_ID (σ Course_ID='CS101' (ENROLLMENT))
--   R2     = π Student_ID (σ Course_ID='MA101' (ENROLLMENT))
--   R3     = R1 ∪ R2
--   Result = π Student_ID, Name (STUDENT ⋈ R3)
-- =====================================================================
CREATE TEMP TABLE q5_r1 AS SELECT DISTINCT student_id FROM enrollment WHERE course_id = 'CS101';
SELECT * FROM q5_r1 ORDER BY student_id;                       -- intermediate R1

CREATE TEMP TABLE q5_r2 AS SELECT DISTINCT student_id FROM enrollment WHERE course_id = 'MA101';
SELECT * FROM q5_r2 ORDER BY student_id;                       -- intermediate R2

CREATE TEMP TABLE q5_r3 AS SELECT student_id FROM q5_r1 UNION SELECT student_id FROM q5_r2;
SELECT * FROM q5_r3 ORDER BY student_id;                       -- intermediate R3

SELECT s.student_id, s.name
FROM student s JOIN q5_r3 USING (student_id) ORDER BY s.student_id;   -- RESULT
