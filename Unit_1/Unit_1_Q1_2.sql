-- =====================================================================
-- Name         : Pulkit Aryan Singh
-- Roll Number  : RU-25-11058
-- Unit Number  : 1
-- Question No. : 1.2
-- Practical    : Relational Database Design for a Clinic
-- Platform     : PostgreSQL 16
-- =====================================================================
-- This script is safe to re-run. All objects live in the schema "clinic".

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS clinic CASCADE;
CREATE SCHEMA clinic;
SET search_path TO clinic;
SET client_min_messages = notice;

-- ---------------------------------------------------------------------
-- STEP 1: Entities, attributes and data types (the design)
-- ---------------------------------------------------------------------
-- PATIENT      patient_id INT (PK), full_name VARCHAR(80), date_of_birth DATE,
--              gender CHAR(1), phone VARCHAR(15), address VARCHAR(150),
--              registered_on DATE
-- DOCTOR       doctor_id INT (PK), full_name VARCHAR(80),
--              specialization VARCHAR(50), phone VARCHAR(15),
--              consultation_fee NUMERIC(8,2)
-- APPOINTMENT  appointment_id INT (PK), patient_id (FK), doctor_id (FK),
--              appointment_time TIMESTAMP, reason VARCHAR(120), status VARCHAR(12)
-- PRESCRIPTION prescription_id INT (PK), appointment_id (FK),
--              medicine_name VARCHAR(80), dosage VARCHAR(40), duration_days SMALLINT
-- BILLING      bill_id INT (PK), appointment_id (FK, unique),
--              consultation_charge NUMERIC(8,2), medicine_charge NUMERIC(8,2),
--              total_amount NUMERIC(10,2) (calculated), payment_status VARCHAR(10),
--              paid_on DATE
--
-- Relationships:
--   PATIENT 1 --- N APPOINTMENT N --- 1 DOCTOR
--   APPOINTMENT 1 --- N PRESCRIPTION
--   APPOINTMENT 1 --- 1 BILLING

-- ---------------------------------------------------------------------
-- STEP 2: Database schema (table definitions)
-- ---------------------------------------------------------------------
CREATE TABLE patient (
    patient_id     INT          PRIMARY KEY,
    full_name      VARCHAR(80)  NOT NULL,
    date_of_birth  DATE         NOT NULL,
    gender         CHAR(1)      NOT NULL CHECK (gender IN ('M', 'F', 'O')),
    phone          VARCHAR(15)  NOT NULL UNIQUE,
    address        VARCHAR(150),
    registered_on  DATE         NOT NULL
);

CREATE TABLE doctor (
    doctor_id         INT           PRIMARY KEY,
    full_name         VARCHAR(80)   NOT NULL,
    specialization    VARCHAR(50)   NOT NULL,
    phone             VARCHAR(15)   NOT NULL UNIQUE,
    consultation_fee  NUMERIC(8,2)  NOT NULL CHECK (consultation_fee > 0)
);

CREATE TABLE appointment (
    appointment_id    INT          PRIMARY KEY,
    patient_id        INT          NOT NULL REFERENCES patient(patient_id),
    doctor_id         INT          NOT NULL REFERENCES doctor(doctor_id),
    appointment_time  TIMESTAMP    NOT NULL,
    reason            VARCHAR(120),
    status            VARCHAR(12)  NOT NULL DEFAULT 'Scheduled'
                      CHECK (status IN ('Scheduled', 'Completed', 'Cancelled')),
    UNIQUE (doctor_id, appointment_time)      -- a doctor cannot be double-booked
);

CREATE TABLE prescription (
    prescription_id  INT          PRIMARY KEY,
    appointment_id   INT          NOT NULL REFERENCES appointment(appointment_id),
    medicine_name    VARCHAR(80)  NOT NULL,
    dosage           VARCHAR(40)  NOT NULL,
    duration_days    SMALLINT     NOT NULL CHECK (duration_days > 0)
);

CREATE TABLE billing (
    bill_id              INT           PRIMARY KEY,
    appointment_id       INT           NOT NULL UNIQUE REFERENCES appointment(appointment_id),
    consultation_charge  NUMERIC(8,2)  NOT NULL CHECK (consultation_charge >= 0),
    medicine_charge      NUMERIC(8,2)  NOT NULL DEFAULT 0 CHECK (medicine_charge >= 0),
    total_amount         NUMERIC(10,2) GENERATED ALWAYS AS (consultation_charge + medicine_charge) STORED,
    payment_status       VARCHAR(10)   NOT NULL DEFAULT 'Pending'
                         CHECK (payment_status IN ('Pending', 'Paid')),
    paid_on              DATE,
    CHECK ((payment_status = 'Paid') = (paid_on IS NOT NULL))
);

-- ---------------------------------------------------------------------
-- STEP 3: Data dictionary (descriptions are stored inside the database)
-- ---------------------------------------------------------------------
COMMENT ON TABLE patient      IS 'One row per registered patient';
COMMENT ON TABLE doctor       IS 'One row per doctor working in the clinic';
COMMENT ON TABLE appointment  IS 'A visit booked by a patient with a doctor';
COMMENT ON TABLE prescription IS 'Medicines prescribed during an appointment';
COMMENT ON TABLE billing      IS 'Bill raised for an appointment';

COMMENT ON COLUMN patient.patient_id     IS 'Unique patient number';
COMMENT ON COLUMN patient.full_name      IS 'Full name of the patient';
COMMENT ON COLUMN patient.date_of_birth  IS 'Used to calculate age';
COMMENT ON COLUMN patient.gender         IS 'M, F or O';
COMMENT ON COLUMN patient.phone          IS 'Contact number, unique';
COMMENT ON COLUMN patient.address        IS 'Residential address';
COMMENT ON COLUMN patient.registered_on  IS 'Date of first registration';

COMMENT ON COLUMN doctor.doctor_id         IS 'Unique doctor number';
COMMENT ON COLUMN doctor.full_name         IS 'Full name of the doctor';
COMMENT ON COLUMN doctor.specialization    IS 'Medical speciality';
COMMENT ON COLUMN doctor.phone             IS 'Contact number, unique';
COMMENT ON COLUMN doctor.consultation_fee  IS 'Fee per consultation in rupees';

COMMENT ON COLUMN appointment.appointment_id    IS 'Unique appointment number';
COMMENT ON COLUMN appointment.patient_id        IS 'Patient who booked';
COMMENT ON COLUMN appointment.doctor_id         IS 'Doctor consulted';
COMMENT ON COLUMN appointment.appointment_time  IS 'Date and time of the visit';
COMMENT ON COLUMN appointment.reason            IS 'Reason for the visit';
COMMENT ON COLUMN appointment.status            IS 'Scheduled, Completed or Cancelled';

COMMENT ON COLUMN prescription.prescription_id  IS 'Unique prescription line number';
COMMENT ON COLUMN prescription.appointment_id   IS 'Appointment it belongs to';
COMMENT ON COLUMN prescription.medicine_name    IS 'Name of the medicine';
COMMENT ON COLUMN prescription.dosage           IS 'How the medicine is taken';
COMMENT ON COLUMN prescription.duration_days    IS 'Number of days to take it';

COMMENT ON COLUMN billing.bill_id              IS 'Unique bill number';
COMMENT ON COLUMN billing.appointment_id       IS 'Appointment billed (one bill each)';
COMMENT ON COLUMN billing.consultation_charge  IS 'Doctor fee charged';
COMMENT ON COLUMN billing.medicine_charge      IS 'Cost of medicines';
COMMENT ON COLUMN billing.total_amount         IS 'Consultation + medicine (calculated)';
COMMENT ON COLUMN billing.payment_status       IS 'Pending or Paid';
COMMENT ON COLUMN billing.paid_on              IS 'Date of payment, empty if pending';

-- The data dictionary, produced from the system catalog
SELECT cls.relname                                  AS table_name,
       a.attnum                                     AS pos,
       a.attname                                    AS column_name,
       format_type(a.atttypid, a.atttypmod)         AS data_type,
       CASE WHEN a.attnotnull THEN 'NOT NULL' ELSE 'NULL' END AS nullable,
       CASE
           WHEN EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conrelid = cls.oid
                        AND c.contype = 'p' AND a.attnum = ANY (c.conkey)) THEN 'PK'
           WHEN EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conrelid = cls.oid
                        AND c.contype = 'f' AND a.attnum = ANY (c.conkey)) THEN 'FK'
           WHEN EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conrelid = cls.oid
                        AND c.contype = 'u' AND c.conkey = ARRAY[a.attnum]) THEN 'UNIQUE'
           ELSE ''
       END                                          AS key,
       col_description(cls.oid, a.attnum)           AS description
FROM pg_class cls
JOIN pg_namespace n ON n.oid = cls.relnamespace
JOIN pg_attribute a ON a.attrelid = cls.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname = 'clinic' AND cls.relkind = 'r'
ORDER BY cls.relname, a.attnum;

-- Constraints that protect the data
SELECT conrelid::regclass AS table_name,
       conname            AS constraint_name,
       CASE contype WHEN 'p' THEN 'PRIMARY KEY' WHEN 'f' THEN 'FOREIGN KEY'
                    WHEN 'u' THEN 'UNIQUE'      WHEN 'c' THEN 'CHECK' END AS type,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE connamespace = 'clinic'::regnamespace
ORDER BY conrelid::regclass::text, contype, conname;

-- ---------------------------------------------------------------------
-- STEP 4: Sample records (the database INSTANCE)
-- ---------------------------------------------------------------------
INSERT INTO patient VALUES
 (1, 'Aarav Sharma', '1990-04-12', 'M', '9810011111', 'Rohini, Delhi',        '2026-01-05'),
 (2, 'Diya Patel',   '1985-09-30', 'F', '9820022222', 'Andheri, Mumbai',      '2026-01-12'),
 (3, 'Kabir Singh',  '2001-02-18', 'M', '9830033333', 'Salt Lake, Kolkata',   '2026-02-03'),
 (4, 'Ananya Iyer',  '1978-11-25', 'F', '9840044444', 'T Nagar, Chennai',     '2026-02-14'),
 (5, 'Rohan Mehta',  '2015-07-08', 'M', '9850055555', 'Kothrud, Pune',        '2026-03-01'),
 (6, 'Meera Joshi',  '1995-12-03', 'F', '9860066666', 'Malviya Nagar, Jaipur','2026-03-09');

INSERT INTO doctor VALUES
 (1, 'Dr. Sunil Rao',    'General Physician', '9811100001',  500.00),
 (2, 'Dr. Kavita Menon', 'Pediatrician',      '9811100002',  700.00),
 (3, 'Dr. Arjun Bhatt',  'Cardiologist',      '9811100003', 1200.00);

INSERT INTO appointment VALUES
 (1, 1, 1, '2026-03-02 10:00', 'Fever and cough',  'Completed'),
 (2, 2, 3, '2026-03-02 11:30', 'Chest discomfort', 'Completed'),
 (3, 5, 2, '2026-03-03 09:30', 'Vaccination',      'Completed'),
 (4, 3, 1, '2026-03-04 16:00', 'Back pain',        'Completed'),
 (5, 4, 3, '2026-03-05 10:30', 'BP check-up',      'Cancelled'),
 (6, 6, 1, '2026-03-06 12:00', 'Skin allergy',     'Scheduled'),
 (7, 1, 3, '2026-03-10 15:00', 'Follow-up',        'Scheduled');

INSERT INTO prescription VALUES
 (1, 1, 'Paracetamol 500 mg',  '1 tablet, 3 times a day',          5),
 (2, 1, 'Cough syrup',         '10 ml, twice a day',               5),
 (3, 2, 'Aspirin 75 mg',       '1 tablet daily',                  30),
 (4, 2, 'Atorvastatin 10 mg',  '1 tablet at night',               30),
 (5, 3, 'Vitamin D drops',     '5 drops daily',                   14),
 (6, 4, 'Ibuprofen 400 mg',    '1 tablet after food, twice a day', 5);

INSERT INTO billing (bill_id, appointment_id, consultation_charge, medicine_charge, payment_status, paid_on) VALUES
 (1, 1,  500.00, 120.00, 'Paid',    '2026-03-02'),
 (2, 2, 1200.00, 450.00, 'Paid',    '2026-03-02'),
 (3, 3,  700.00, 200.00, 'Paid',    '2026-03-03'),
 (4, 4,  500.00,  60.00, 'Pending', NULL);

SELECT * FROM patient      ORDER BY patient_id;
SELECT * FROM doctor       ORDER BY doctor_id;
SELECT * FROM appointment  ORDER BY appointment_id;
SELECT * FROM prescription ORDER BY prescription_id;
SELECT * FROM billing      ORDER BY bill_id;

-- ---------------------------------------------------------------------
-- STEP 5: Schema versus instance
-- ---------------------------------------------------------------------
-- SCHEMA   = the structure (table names, columns, types, constraints).
--            It is designed once and changes rarely.
-- INSTANCE = the data stored at one moment. It changes with every
--            INSERT, UPDATE and DELETE.
-- The fingerprint below is a hash of the whole structure. It stays the
-- same while the rows change, which shows they are different things.

SELECT 'before' AS moment,
       (SELECT COUNT(*) FROM patient) AS patient_rows,
       (SELECT COUNT(*) FROM appointment) AS appointment_rows,
       (SELECT md5(string_agg(table_name || '.' || column_name || ':' || data_type, ',' ORDER BY table_name, ordinal_position))
          FROM information_schema.columns WHERE table_schema = 'clinic') AS schema_fingerprint;

INSERT INTO patient VALUES (7, 'Vikram Nair', '1988-06-21', 'M', '9870077777', 'Marine Drive, Kochi', '2026-03-12');
INSERT INTO appointment VALUES (8, 7, 2, '2026-03-12 14:00', 'Child health check', 'Scheduled');
UPDATE appointment SET status = 'Completed' WHERE appointment_id = 6;

SELECT 'after' AS moment,
       (SELECT COUNT(*) FROM patient) AS patient_rows,
       (SELECT COUNT(*) FROM appointment) AS appointment_rows,
       (SELECT md5(string_agg(table_name || '.' || column_name || ':' || data_type, ',' ORDER BY table_name, ordinal_position))
          FROM information_schema.columns WHERE table_schema = 'clinic') AS schema_fingerprint;
-- Rows changed (instance), fingerprint is identical (schema).

-- ---------------------------------------------------------------------
-- STEP 6: Why a DBMS is better than independent files
-- ---------------------------------------------------------------------
-- A file-based clinic would keep one flat file of appointments, with
-- patient and doctor details copied into every record.
CREATE TABLE appointment_file AS
SELECT a.appointment_id, p.full_name AS patient_name, p.phone AS patient_phone,
       d.full_name AS doctor_name, d.consultation_fee, a.appointment_time
FROM appointment a
JOIN patient p ON p.patient_id = a.patient_id
JOIN doctor  d ON d.doctor_id  = a.doctor_id;

-- (a) REDUNDANCY: the same details are stored again and again
SELECT doctor_name, consultation_fee, COUNT(*) AS copies_of_this_doctor_in_file
FROM appointment_file
GROUP BY doctor_name, consultation_fee
ORDER BY copies_of_this_doctor_in_file DESC, doctor_name;
-- In the DBMS each doctor is stored once in the DOCTOR table.

-- (b) CONSISTENCY: a fee change is typed into only one copy by mistake
UPDATE appointment_file SET consultation_fee = 600
WHERE appointment_id = (SELECT MIN(appointment_id) FROM appointment_file WHERE doctor_name = 'Dr. Sunil Rao');

SELECT doctor_name, COUNT(DISTINCT consultation_fee) AS different_fees_for_same_doctor
FROM appointment_file
GROUP BY doctor_name
HAVING COUNT(DISTINCT consultation_fee) > 1;
-- The file now disagrees with itself. In the DBMS one UPDATE fixes everything:
UPDATE doctor SET consultation_fee = 600 WHERE doctor_id = 1;
SELECT a.appointment_id, d.full_name, d.consultation_fee
FROM appointment a JOIN doctor d USING (doctor_id)
WHERE d.doctor_id = 1 ORDER BY a.appointment_id;

-- (c) CONCURRENT ACCESS: two receptionists book the same doctor at the
-- same time. The UNIQUE (doctor_id, appointment_time) rule is checked by
-- the DBMS for all users together, so the second booking is rejected.
INSERT INTO appointment VALUES (9, 2, 1, '2026-03-06 12:00', 'Duplicate booking attempt', 'Scheduled');
-- (PostgreSQL also uses MVCC, so readers never block writers.)

-- (d) RECOVERY: a mistake or crash in the middle of work is undone
BEGIN;
DELETE FROM billing;
SELECT COUNT(*) AS bills_inside_transaction FROM billing;
ROLLBACK;
SELECT COUNT(*) AS bills_after_rollback FROM billing;
-- After a crash PostgreSQL replays its write-ahead log (WAL), and a
-- pg_dump backup can restore the whole database.

DROP TABLE appointment_file;

-- ---------------------------------------------------------------------
-- SUMMARY
-- ---------------------------------------------------------------------
-- Redundancy        : each fact is stored once (normalised tables)
-- Consistency       : constraints and one-place updates keep data correct
-- Concurrent access : locking/MVCC and UNIQUE rules protect simultaneous users
-- Recovery          : transactions, WAL and backups restore the data
