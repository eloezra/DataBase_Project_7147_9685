-- ============================================================
-- Stage C - Views
-- Views.sql
--
-- Database : Integrated (Library + HR systems, after Integrate.sql)
--
-- Two views, one per department, each combining data from both
-- integrated systems through the integration relationship
--     professor.hr_employee_id -> academicstaff.employeeid
--
--   VIEW 1 - library_loan_monitoring          (Library point of view)
--   VIEW 2 - academic_staff_library_activity  (HR point of view)
--
-- Each view is followed by a SELECT * preview and two queries
-- that read the view directly.
-- ============================================================


-- ============================================================
-- VIEW 1 - library_loan_monitoring
-- Point of view: Library department.
--
-- Purpose: follow the loans made by professors, detect late
-- returns and analyze the use of library resources by
-- university department.
--
-- One row = one loan made by a professor.
--
-- Joins:
--   loan -> book_copy      on (copy_no, book_id): composite key
--                          of the weak entity BOOK_COPY, both
--                          columns are required to identify a copy
--   book_copy -> book      on book_id
--   loan -> professor      on member_id (INNER JOIN: only loans
--                          of professors are kept, student loans
--                          are excluded)
--   professor -> academicstaff on hr_employee_id (integration FK)
--   academicstaff -> employee  on employeeid (HR ISA hierarchy)
--   employee -> department     on departmentid
--
-- Computed columns (evaluated each time the view is queried,
-- since a regular view stores no data):
--   loan_status  : Returned / Overdue / Active
--   days_overdue : days past the due date for overdue loans,
--                  0 for the others
-- ============================================================
CREATE OR REPLACE VIEW library_loan_monitoring AS
SELECT
    l.loan_id,
    l.member_id,
    e.firstname || ' ' || e.lastname AS professor_name,
    d.departmentname                 AS department_name,
    p.academic_rank,
    a.researchfield                  AS research_field,
    b.title                          AS book_title,
    l.loan_date,
    l.due_date,
    l.return_date,
    CASE
        WHEN l.return_date IS NOT NULL THEN 'Returned'
        WHEN l.due_date < CURRENT_DATE THEN 'Overdue'
        ELSE 'Active'
    END AS loan_status,
    CASE
        WHEN l.return_date IS NULL AND l.due_date < CURRENT_DATE
            THEN CURRENT_DATE - l.due_date
        ELSE 0
    END AS days_overdue
FROM loan AS l
JOIN book_copy AS bc
    ON  bc.copy_no = l.copy_no
    AND bc.book_id = l.book_id
JOIN book AS b
    ON b.book_id = bc.book_id
JOIN professor AS p
    ON p.member_id = l.member_id
JOIN academicstaff AS a
    ON a.employeeid = p.hr_employee_id
JOIN employee AS e
    ON e.employeeid = a.employeeid
JOIN department AS d
    ON d.departmentid = e.departmentid;


-- Preview of the view.
SELECT *
FROM library_loan_monitoring
LIMIT 10;


-- ------------------------------------------------------------
-- VIEW 1 - QUERY 1: Overdue professor loans
-- Lists the loans of professors that are currently overdue,
-- from the most to the least late, so that the library can
-- contact the professors concerned first.
-- ------------------------------------------------------------
SELECT
    professor_name,
    department_name,
    book_title,
    due_date,
    days_overdue
FROM library_loan_monitoring
WHERE loan_status = 'Overdue'
ORDER BY days_overdue DESC, professor_name;


-- ------------------------------------------------------------
-- VIEW 1 - QUERY 2: Library loans by department
-- Counts the loans made by the professors of each university
-- department, to see which departments use the library most.
-- Each row of the view is one loan, so COUNT(*) per department
-- gives the number of loans.
-- ------------------------------------------------------------
SELECT
    department_name,
    COUNT(*) AS total_loans
FROM library_loan_monitoring
GROUP BY department_name
ORDER BY total_loans DESC, department_name;


-- ============================================================
-- VIEW 2 - academic_staff_library_activity
-- Point of view: Human Resources department.
--
-- Purpose: analyze how the academic staff uses the library,
-- including employees who are not registered in the library and
-- employees who never borrowed a book.
--
-- One row = one academic employee.
--
-- Joins:
--   employee -> academicstaff on employeeid (INNER JOIN: keeps
--                             only academic employees)
--   employee -> department    on departmentid
--   academicstaff -> professor on hr_employee_id (LEFT JOIN:
--                             keeps employees without a library
--                             account; professor columns are NULL)
--   professor -> loan         on member_id (LEFT JOIN: keeps
--                             members without any loan; loan
--                             columns are NULL)
--
-- Aggregation:
--   The LEFT JOIN on loan produces one row per loan, so the rows
--   are grouped back to one row per employee (GROUP BY).
--   COUNT(l.loan_id) counts only non-NULL values: the NULL row
--   produced by the LEFT JOIN for an employee without loans is not
--   counted, so total_loans = 0 for that employee.
--   (COUNT(*) would wrongly return 1.)
--   active_loans counts unreturned loans (overdue or not) with
--   FILTER on return_date IS NULL, still counting l.loan_id so
--   that the NULL rows of the LEFT JOIN are ignored.
--   Since hr_employee_id is UNIQUE, an employee matches at most
--   one professor, so no row is duplicated by the join.
-- ============================================================
CREATE OR REPLACE VIEW academic_staff_library_activity AS
SELECT
    e.employeeid                    AS employee_id,
    e.firstname                     AS first_name,
    e.lastname                      AS last_name,
    d.departmentname                AS department_name,
    a.researchfield                 AS research_field,
    a.tenurestatus                  AS tenure_status,
    (p.member_id IS NOT NULL)       AS is_library_member,
    COUNT(l.loan_id)                AS total_loans,
    COUNT(l.loan_id) FILTER (WHERE l.return_date IS NULL) AS active_loans
FROM employee AS e
JOIN academicstaff AS a
    ON a.employeeid = e.employeeid
JOIN department AS d
    ON d.departmentid = e.departmentid
LEFT JOIN professor AS p
    ON p.hr_employee_id = a.employeeid
LEFT JOIN loan AS l
    ON l.member_id = p.member_id
GROUP BY
    e.employeeid,
    e.firstname,
    e.lastname,
    d.departmentname,
    a.researchfield,
    a.tenurestatus,
    p.member_id;


-- Preview of the view.
SELECT *
FROM academic_staff_library_activity
LIMIT 10;


-- ------------------------------------------------------------
-- VIEW 2 - QUERY 1: Academic staff without library membership
-- Identifies the academic employees who have no library
-- account, for example to invite them to register.
-- ------------------------------------------------------------
SELECT
    employee_id,
    first_name,
    last_name,
    department_name,
    research_field,
    tenure_status
FROM academic_staff_library_activity
WHERE NOT is_library_member
ORDER BY department_name, last_name, first_name;


-- ------------------------------------------------------------
-- VIEW 2 - QUERY 2: Average library usage by department
-- For each department: number of academic employees, total
-- loans and average loans per academic employee.
-- Every academic employee is a row of the view, including those
-- with total_loans = 0 (no loan or no library account), so they
-- are counted in COUNT(*) and lower the average as expected.
-- ------------------------------------------------------------
SELECT
    department_name,
    COUNT(*)                   AS academic_employees,
    SUM(total_loans)           AS total_loans,
    ROUND(AVG(total_loans), 2) AS average_loans_per_employee
FROM academic_staff_library_activity
GROUP BY department_name
ORDER BY average_loans_per_employee DESC, department_name;
