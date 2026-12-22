-- ============================================================
-- Stage C - Integration
-- Insert_Professors_HR.sql
--
-- Database        : Integrated
-- Execution order : 1. Insert_Professors_HR.sql  (this file)
--                   2. Integrate.sql
--
-- Purpose:
-- Create one HR academic employee (EMPLOYEE + ACADEMICSTAFF) for
-- each of the 5 000 library professors, so that every PROFESSOR
-- can be linked to exactly one ACADEMICSTAFF row.
--
-- Why new HR records:
-- The two systems were generated independently. There are only
-- 500 academic employees for 5 000 professors, no shared
-- identifier and no personal data in the library (no names).
-- Matching professors to existing employees would be arbitrary,
-- so each professor gets its own HR record. The 500 original
-- academic employees are not modified.
--
-- Values that do not exist in the library are generated:
--   * first and last names are fictional, picked from two lists
--     according to member_id (20 x 20 = 400 combinations);
--   * salary and tenure status are placeholders that satisfy the
--     HR constraints.
-- They can be updated later by the HR department.
-- ============================================================

BEGIN;

-- EMPLOYEE (supertype): one row per professor.
--   employeeid   : continues after the current maximum (1000)
--   firstname    : list entry number (member_id % 20) + 1
--   lastname     : list entry number (member_id / 20 % 20) + 1
--   id_number    : '4' + member_id on 8 digits (e.g. 400015001),
--                  a 9-character value outside the existing
--                  range 329xxxxxx; Integrate.sql uses it to find
--                  the HR record of each professor
--   hiredate     : library registration date
--   departmentid : 102 = 'Computer Science', the department of
--                  every professor in PROFESSOR.department
INSERT INTO employee (employeeid, firstname, lastname, id_number,
                      hiredate, basesalary, departmentid, employeetype)
SELECT
    1000 + ROW_NUMBER() OVER (ORDER BY p.member_id),
    (ARRAY['David', 'Sarah', 'Michael', 'Rachel', 'Daniel', 'Leah',
           'Jonathan', 'Miriam', 'Benjamin', 'Hannah', 'Samuel', 'Rebecca',
           'Joseph', 'Esther', 'Nathan', 'Naomi', 'Aaron', 'Tamar',
           'Adam', 'Yael'])[p.member_id % 20 + 1],
    (ARRAY['Cohen', 'Levi', 'Mizrahi', 'Peretz', 'Biton', 'Friedman',
           'Shapiro', 'Katz', 'Azoulay', 'Weiss', 'Goldberg', 'Rosen',
           'Klein', 'Amar', 'Dahan', 'Ohayon', 'Stern', 'Hadad',
           'Ben-David', 'Avraham'])[p.member_id / 20 % 20 + 1],
    '4' || lpad(p.member_id::TEXT, 8, '0'),
    lm.registration_date,
    5000,
    102,
    'Academic'
FROM professor AS p
JOIN library_member AS lm
    ON lm.member_id = p.member_id;

-- ACADEMICSTAFF (subtype): completes the HR ISA hierarchy for the
-- employees created above.
INSERT INTO academicstaff (employeeid, researchfield, tenurestatus)
SELECT employeeid, 'Computer Science', 'Adjunct'
FROM employee
WHERE employeeid > 1000;

COMMIT;
