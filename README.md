# DBMS Practical Assignment

- **Name:** Pulkit Aryan Singh
- **Roll Number:** RU-25-11058
- **Database platform:** PostgreSQL 16 (tested on 16.15)

## Questions attempted (exactly 2 per unit)

| Unit | Questions | Practicals | Scripts |
|------|-----------|------------|---------|
| 1 | 1.2, 1.3 | Relational Database Design for a Clinic; DBMS Selection & Data Management Case Study | `Unit_1_Q1_2.sql`, `Unit_1_Q1_3.sql` |
| 2 | 2.2, 2.3 | Relational Model, Keys & Integrity Constraints; Relational Algebra Query Workbench | `Unit_2_Q2_2.sql`, `Unit_2_Q2_3.sql` |
| 3 | 3.1, 3.2 | Academic Records: DDL, DML & Constraints; Retail Analytics Using Joins, Subqueries & Aggregates | `Unit_3_Q3_1.sql`, `Unit_3_Q3_2.sql` |
| 4 | 4.1, 4.2 | Functional Dependency & Candidate-Key Analyzer; Normalization Case Study: 1NF to BCNF | `Unit_4_Q4_1.sql`, `Unit_4_Q4_2.sql` |
| 5 | 5.1, 5.2 | PL/pgSQL Stored Procedure & Function Toolkit; Automated Audit Trail Using Triggers | `Unit_5_Q5_1.sql`, `Unit_5_Q5_2.sql` |

## Repository layout

```
DBMS-Practical-PulkitAryanSingh-RU-25-11058/
├── README.md
├── Unit_1/   2 .sql scripts + outputs/
├── Unit_2/   2 .sql scripts + outputs/
├── Unit_3/   2 .sql scripts + outputs/
├── Unit_4/   2 .sql scripts + outputs/
└── Unit_5/   2 .sql scripts + outputs/
```

Each script starts with a header (name, roll number, unit, question number, practical title). Each script creates its own schema (for example `clinic`, `exam_system`, `payroll`), so all ten can live in one database. Each script drops and recreates its own objects, so it can be run again at any time. The scripts contain the table creation, constraints, sample data, functions, procedures and triggers they need.

## How to run

1. Create a database and open it with `psql`:

   ```
   createdb dbms_practical
   psql -d dbms_practical
   ```

2. Run any script:

   ```
   \i Unit_1/Unit_1_Q1_2.sql
   ```

   or from the shell:

   ```
   psql -d dbms_practical -f Unit_3/Unit_3_Q3_1.sql
   ```

3. To record the output together with each statement (this is how the files in `outputs/` were made):

   ```
   psql -a -d dbms_practical -f Unit_3/Unit_3_Q3_1.sql > Unit_3/outputs/Unit_3_Q3_1_output.txt 2>&1
   ```

Notes:

- `Unit_1_Q1_3.sql` and `Unit_5_Q5_2.sql` create database roles, so run them as a superuser such as `postgres`.
- The `outputs/` folder holds the text output of every script. Some outputs contain `ERROR:` lines on purpose. They show constraints, permissions and checks rejecting invalid operations, as the questions require.
