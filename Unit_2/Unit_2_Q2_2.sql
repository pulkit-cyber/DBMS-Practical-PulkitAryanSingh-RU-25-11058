-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 2
-- Question No. : 2.2
-- Practical    : Relational Model, Keys & Integrity Constraints
-- Platform     : PostgreSQL 16
-- =====================================================================
-- Online examination system: STUDENT, SUBJECT, EXAM, QUESTION and
-- STUDENT_RESPONSE. All objects live in the schema "exam_system".
-- This script is safe to re-run.

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS exam_system CASCADE;
CREATE SCHEMA exam_system;
SET search_path TO exam_system;
SET client_min_messages = notice;

-- ---------------------------------------------------------------------
-- STEP 1: Keys (analysis)
-- ---------------------------------------------------------------------
-- Super key     : any set of attributes that identifies a row uniquely.
-- Candidate key : a minimal super key (no attribute can be removed).
-- Primary key   : the one candidate key chosen to identify rows.
--
-- Relation          Candidate keys                          Primary key
-- STUDENT           {student_id}, {roll_no}, {email}        student_id
-- SUBJECT           {subject_id}, {subject_code},           subject_id
--                   {subject_name}
-- EXAM              {exam_id}, {subject_id, exam_date}      exam_id
-- QUESTION          {question_id}, {exam_id, question_no}   question_id
-- STUDENT_RESPONSE  {student_id, question_id}               (student_id, question_id)
--
-- Examples of super keys that are NOT candidate keys:
--   {student_id, email} (email can be removed), {exam_id, max_marks}.
-- Short numeric ids are chosen as primary keys because they never change
-- and are small, while roll numbers and emails may be corrected later.
--
-- Foreign keys:
--   EXAM.subject_id               -> SUBJECT.subject_id
--   QUESTION.exam_id              -> EXAM.exam_id
--   STUDENT_RESPONSE.student_id   -> STUDENT.student_id
--   STUDENT_RESPONSE.question_id  -> QUESTION.question_id

-- ---------------------------------------------------------------------
-- STEP 2: Schema with domain, entity and referential integrity
-- ---------------------------------------------------------------------
-- Domain integrity: values must come from an allowed set
CREATE DOMAIN option_code   AS CHAR(1)      CHECK (VALUE IN ('A', 'B', 'C', 'D'));
CREATE DOMAIN marks_value   AS NUMERIC(5,2) CHECK (VALUE >= 0);
CREATE DOMAIN email_address AS VARCHAR(100) CHECK (VALUE LIKE '_%@_%._%');

CREATE TABLE student (
    student_id     INT            PRIMARY KEY,                 -- entity integrity
    roll_no        VARCHAR(12)    NOT NULL UNIQUE,
    email          email_address  NOT NULL UNIQUE,
    full_name      VARCHAR(80)    NOT NULL,
    date_of_birth  DATE           NOT NULL
);

CREATE TABLE subject (
    subject_id    INT          PRIMARY KEY,
    subject_code  VARCHAR(10)  NOT NULL UNIQUE,
    subject_name  VARCHAR(80)  NOT NULL UNIQUE,
    credits       SMALLINT     NOT NULL CHECK (credits BETWEEN 1 AND 6)
);

CREATE TABLE exam (
    exam_id       INT          PRIMARY KEY,
    subject_id    INT          NOT NULL REFERENCES subject(subject_id)       -- referential integrity
                               ON UPDATE CASCADE ON DELETE RESTRICT,
    exam_date     DATE         NOT NULL,
    max_marks     marks_value  NOT NULL CHECK (max_marks > 0),
    duration_min  SMALLINT     NOT NULL CHECK (duration_min BETWEEN 10 AND 300),
    UNIQUE (subject_id, exam_date)
);

CREATE TABLE question (
    question_id     INT           PRIMARY KEY,
    exam_id         INT           NOT NULL REFERENCES exam(exam_id) ON DELETE CASCADE,
    question_no     SMALLINT      NOT NULL CHECK (question_no > 0),
    question_text   VARCHAR(300)  NOT NULL,
    correct_option  option_code   NOT NULL,
    marks           marks_value   NOT NULL CHECK (marks > 0),
    UNIQUE (exam_id, question_no)
);

CREATE TABLE student_response (
    student_id       INT          NOT NULL REFERENCES student(student_id)   ON DELETE CASCADE,
    question_id      INT          NOT NULL REFERENCES question(question_id) ON DELETE CASCADE,
    selected_option  option_code,                  -- NULL means the question was left unanswered
    answered_at      TIMESTAMP    NOT NULL,
    PRIMARY KEY (student_id, question_id)
);

-- Keys and constraints as stored by the DBMS
SELECT conrelid::regclass AS relation,
       CASE contype WHEN 'p' THEN 'PRIMARY KEY' WHEN 'u' THEN 'CANDIDATE (UNIQUE)'
                    WHEN 'f' THEN 'FOREIGN KEY' WHEN 'c' THEN 'CHECK' END AS kind,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE connamespace = 'exam_system'::regnamespace
ORDER BY conrelid::regclass::text, contype, conname;

-- ---------------------------------------------------------------------
-- STEP 3: Sample data (all of it valid)
-- ---------------------------------------------------------------------
INSERT INTO student VALUES
 (1, 'RU-25-0001', 'aarav@example.com',  'Aarav Sharma', '2007-03-14'),
 (2, 'RU-25-0002', 'diya@example.com',   'Diya Patel',   '2007-08-02'),
 (3, 'RU-25-0003', 'kabir@example.com',  'Kabir Singh',  '2006-12-21'),
 (4, 'RU-25-0004', 'ananya@example.com', 'Ananya Iyer',  '2007-05-30'),
 (5, 'RU-25-0005', 'rohan@example.com',  'Rohan Mehta',  '2007-01-09');

INSERT INTO subject VALUES
 (1, 'DBMS101', 'Database Management Systems', 4),
 (2, 'PYT101',  'Python Programming',          4),
 (3, 'MAT101',  'Engineering Mathematics',     3);

INSERT INTO exam VALUES
 (1, 1, '2026-03-10', 6, 60),
 (2, 2, '2026-03-12', 6, 60),
 (3, 3, '2026-03-14', 4, 45);

INSERT INTO question VALUES
 (1, 1, 1, 'Which key uniquely identifies a row in a table?',          'A', 2),
 (2, 1, 2, 'Which SQL command removes all rows and keeps the table?',  'C', 2),
 (3, 1, 3, 'A foreign key enforces which type of integrity?',          'B', 2),
 (4, 2, 1, 'Which type is mutable in Python?',                         'D', 2),
 (5, 2, 2, 'What does len([1, 2, 3]) return?',                         'A', 2),
 (6, 2, 3, 'Which keyword defines a function in Python?',              'B', 2),
 (7, 3, 1, 'What is the derivative of x squared?',                     'C', 2),
 (8, 3, 2, 'What is the value of 7 factorial divided by 5 factorial?', 'D', 2);

INSERT INTO student_response VALUES
 (1, 1, 'A', '2026-03-10 10:05'), (1, 2, 'C', '2026-03-10 10:12'), (1, 3, 'B', '2026-03-10 10:20'),
 (2, 1, 'A', '2026-03-10 10:06'), (2, 2, 'B', '2026-03-10 10:15'), (2, 3, NULL, '2026-03-10 10:25'),
 (3, 1, 'D', '2026-03-10 10:08'), (3, 2, 'C', '2026-03-10 10:18'),
 (1, 4, 'D', '2026-03-12 11:04'), (1, 5, 'A', '2026-03-12 11:10'),
 (4, 4, 'D', '2026-03-12 11:06'), (4, 6, 'B', '2026-03-12 11:30');

SELECT 'student' AS relation, COUNT(*) AS rows FROM student
UNION ALL SELECT 'subject',          COUNT(*) FROM subject
UNION ALL SELECT 'exam',             COUNT(*) FROM exam
UNION ALL SELECT 'question',         COUNT(*) FROM question
UNION ALL SELECT 'student_response', COUNT(*) FROM student_response;

-- ---------------------------------------------------------------------
-- STEP 4: Invalid inserts and updates that the DBMS must REJECT
-- Each statement below fails with an ERROR, and nothing is changed.
-- ---------------------------------------------------------------------

-- Case 1 (entity integrity): a primary key cannot be NULL.
-- Why rejected: a row without a key could not be identified.
INSERT INTO student VALUES (NULL, 'RU-25-0006', 'new1@example.com', 'No Key', '2007-01-01');

-- Case 2 (entity integrity): duplicate primary key.
-- Why rejected: student_id 1 already identifies Aarav Sharma.
INSERT INTO student VALUES (1, 'RU-25-0007', 'new2@example.com', 'Duplicate Id', '2007-01-01');

-- Case 3 (candidate key): duplicate roll number with a new student_id.
-- Why rejected: roll_no is also a candidate key, so it must be unique.
INSERT INTO student VALUES (6, 'RU-25-0001', 'new3@example.com', 'Same Roll', '2007-01-01');

-- Case 4 (domain integrity): option 'E' is outside the domain {A, B, C, D}.
-- Why rejected: the value does not belong to the attribute's domain.
INSERT INTO student_response VALUES (5, 1, 'E', '2026-03-10 10:09');

-- Case 5 (domain integrity): an email without '@' is not a valid email_address.
INSERT INTO student VALUES (6, 'RU-25-0006', 'not-an-email', 'Bad Email', '2007-01-01');

-- Case 6 (referential integrity, insert): student 99 does not exist.
-- Why rejected: a foreign key must match an existing parent row.
INSERT INTO student_response VALUES (99, 1, 'A', '2026-03-10 10:09');

-- Case 7 (referential integrity, update): move a response to a question that
-- does not exist.
UPDATE student_response SET question_id = 999 WHERE student_id = 1 AND question_id = 1;

-- Case 8 (referential integrity, delete): subject 1 still has an exam.
-- Why rejected: ON DELETE RESTRICT protects the child rows.
DELETE FROM subject WHERE subject_id = 1;

-- Case 9 (domain / CHECK on update): an exam cannot have zero marks.
UPDATE exam SET max_marks = 0 WHERE exam_id = 1;

-- Case 10 (candidate key on update): two questions cannot share a number in one exam.
UPDATE question SET question_no = 1 WHERE question_id = 2;

-- Nothing above changed the data: the row counts are the same as in STEP 3
SELECT 'student' AS relation, COUNT(*) AS rows FROM student
UNION ALL SELECT 'subject',          COUNT(*) FROM subject
UNION ALL SELECT 'exam',             COUNT(*) FROM exam
UNION ALL SELECT 'question',         COUNT(*) FROM question
UNION ALL SELECT 'student_response', COUNT(*) FROM student_response;

-- ---------------------------------------------------------------------
-- STEP 5: Valid changes, and the effect of ON DELETE CASCADE
-- ---------------------------------------------------------------------
-- An unanswered question (NULL option) is a valid response
INSERT INTO student_response VALUES (5, 1, NULL, '2026-03-10 10:30');

-- Deleting an exam also deletes its questions and responses (CASCADE).
-- It is done inside a transaction and undone so the data stays intact.
BEGIN;
DELETE FROM exam WHERE exam_id = 2;
SELECT (SELECT COUNT(*) FROM exam)             AS exams,
       (SELECT COUNT(*) FROM question)         AS questions,
       (SELECT COUNT(*) FROM student_response) AS responses;
ROLLBACK;
SELECT (SELECT COUNT(*) FROM exam)             AS exams,
       (SELECT COUNT(*) FROM question)         AS questions,
       (SELECT COUNT(*) FROM student_response) AS responses;

-- A query that relies on the keys: score of each student in exam 1
SELECT s.roll_no, s.full_name,
       SUM(CASE WHEN r.selected_option = q.correct_option THEN q.marks ELSE 0 END) AS score,
       e.max_marks
FROM student_response r
JOIN student  s ON s.student_id  = r.student_id
JOIN question q ON q.question_id = r.question_id
JOIN exam     e ON e.exam_id     = q.exam_id
WHERE e.exam_id = 1
GROUP BY s.roll_no, s.full_name, e.max_marks
ORDER BY score DESC, s.roll_no;
