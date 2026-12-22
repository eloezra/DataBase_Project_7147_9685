-- ============================================================
-- Stage C - Integration
-- Integrate.sql
--
-- Database        : Integrated (15 tables: 8 Library + 7 HR)
-- Execution order : 1. Insert_Professors_HR.sql
--                   2. Integrate.sql  (this file)
--
-- Integration decisions:
--   1. Keep the 15 tables, their data and their constraints
--      (no table is dropped or recreated).
--   2. One-to-one relationship between PROFESSOR and ACADEMICSTAFF
--      through the new column PROFESSOR.hr_employee_id:
--        FOREIGN KEY + NOT NULL : every professor is an academic
--                                 employee (Professor 1..1)
--        UNIQUE                 : an academic employee has at most
--                                 one professor account
--                                 (AcademicStaff 0..1)
--   3. Department information comes from the HR system:
--      Professor -> AcademicStaff -> Employee -> Department.
--      The redundant column PROFESSOR.department is dropped.
--   4. Employee identity comes from the HR system: the redundant
--      column PROFESSOR.employee_number is dropped, because
--      hr_employee_id now identifies the professor as an employee.
-- ============================================================


-- ============================================================
-- PART 1 - INTEGRATION
-- Single transaction: if any statement fails (for example a
-- constraint that the data does not satisfy), nothing is saved.
-- ============================================================

BEGIN;

-- 1. Add the relationship column, nullable for now because the
--    existing rows have no value yet.
ALTER TABLE professor
ADD COLUMN hr_employee_id INT;

-- 2. Link each professor to the HR record created for it by
--    Insert_Professors_HR.sql (found through its generated
--    id_number '4' + member_id on 8 digits).
UPDATE professor AS p
SET hr_employee_id = e.employeeid
FROM employee AS e
WHERE e.id_number = '4' || lpad(p.member_id::TEXT, 8, '0');

-- 3. Add the constraints. PostgreSQL checks every existing row:
--    a missing link (NOT NULL), a duplicate (UNIQUE) or an invalid
--    reference (FOREIGN KEY) makes the transaction fail.
--    ON DELETE RESTRICT: an academic employee who is still a
--    library professor cannot be deleted, which protects the
--    library data from the HR cascading deletes.
ALTER TABLE professor
ADD CONSTRAINT fk_professor_academicstaff
FOREIGN KEY (hr_employee_id) REFERENCES academicstaff (employeeid)
ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE professor
ADD CONSTRAINT uq_professor_hr_employee_id UNIQUE (hr_employee_id);

ALTER TABLE professor
ALTER COLUMN hr_employee_id SET NOT NULL;

-- 4. Department reconciliation before the drop: the HR department
--    must equal the library department for every professor.
--    Expected: 0. If not 0, run ROLLBACK instead of continuing.
SELECT COUNT(*) AS department_mismatches
FROM professor AS p
JOIN employee AS e   ON e.employeeid = p.hr_employee_id
JOIN department AS d ON d.departmentid = e.departmentid
WHERE d.departmentname <> p.department;

-- 5. Drop the redundant column. No Stage B query uses it
--    (they only join PROFESSOR on member_id).
ALTER TABLE professor
DROP COLUMN department;

-- 6. Drop the redundant employee number. A professor would
--    otherwise have two employee identifiers (e.g. PR015001 and
--    1001). hr_employee_id replaces it as the alternate key
--    (NOT NULL + UNIQUE). No Stage B query and no foreign key
--    uses employee_number.
ALTER TABLE professor
DROP COLUMN employee_number;

COMMIT;


-- ============================================================
-- PART 2 - VALIDATION (read-only)
-- ============================================================

-- The 15 original tables are present. Expected: 15.
SELECT COUNT(*) AS tables_present
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('book', 'book_copy', 'library_member', 'student',
                     'professor', 'loan', 'reservation', 'fine',
                     'department', 'employee', 'academicstaff',
                     'administrativestaff', 'attendancerecord',
                     'trainingcourse', 'employee_training');

-- Data of both systems is preserved. Expected:
--   library_member 20000, student 15000, professor 5000,
--   book 500, book_copy 20000, loan 5000, reservation 1000,
--   fine 500, department 500, administrativestaff 500,
--   attendancerecord 19465, trainingcourse 500,
--   employee_training 15284,
--   employee 6000 (1000 original + 5000 professors),
--   academicstaff 5500 (500 original + 5000 professors).
SELECT
    (SELECT COUNT(*) FROM library_member)      AS library_member,
    (SELECT COUNT(*) FROM student)             AS student,
    (SELECT COUNT(*) FROM professor)           AS professor,
    (SELECT COUNT(*) FROM book)                AS book,
    (SELECT COUNT(*) FROM book_copy)           AS book_copy,
    (SELECT COUNT(*) FROM loan)                AS loan,
    (SELECT COUNT(*) FROM reservation)         AS reservation,
    (SELECT COUNT(*) FROM fine)                AS fine,
    (SELECT COUNT(*) FROM department)          AS department,
    (SELECT COUNT(*) FROM employee)            AS employee,
    (SELECT COUNT(*) FROM academicstaff)       AS academicstaff,
    (SELECT COUNT(*) FROM administrativestaff) AS administrativestaff,
    (SELECT COUNT(*) FROM attendancerecord)    AS attendancerecord,
    (SELECT COUNT(*) FROM trainingcourse)      AS trainingcourse,
    (SELECT COUNT(*) FROM employee_training)   AS employee_training;

-- Foreign key validity: no professor references a missing
-- academic employee. Expected: 0.
SELECT COUNT(*) AS invalid_links
FROM professor AS p
LEFT JOIN academicstaff AS a ON a.employeeid = p.hr_employee_id
WHERE a.employeeid IS NULL;

-- Uniqueness of the association: no academic employee is linked
-- to several professors. Expected: 0 rows.
SELECT hr_employee_id, COUNT(*) AS professors
FROM professor
GROUP BY hr_employee_id
HAVING COUNT(*) > 1;

-- Department consistency: department of each professor through
-- the HR path. Expected: Computer Science = 5000.
SELECT d.departmentname, COUNT(*) AS professors
FROM professor AS p
JOIN academicstaff AS a ON a.employeeid = p.hr_employee_id
JOIN employee AS e      ON e.employeeid = a.employeeid
JOIN department AS d    ON d.departmentid = e.departmentid
GROUP BY d.departmentname;

-- Stage B queries: PROFESSOR is still joined on member_id, so the
-- member type classification is unchanged.
-- Expected: Professor 5000, Student 15000.
SELECT
    CASE WHEN s.member_id IS NOT NULL THEN 'Student'
         WHEN p.member_id IS NOT NULL THEN 'Professor'
         ELSE 'Member' END AS member_type,
    COUNT(*) AS members
FROM library_member AS lm
LEFT JOIN student AS s   ON s.member_id = lm.member_id
LEFT JOIN professor AS p ON p.member_id = lm.member_id
GROUP BY 1;
