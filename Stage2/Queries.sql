-- ============================================================
-- Stage 2 - SELECT queries
-- University Library Database
-- PostgreSQL
--
-- Queries 1-4 are written in two equivalent forms.
-- The first form normally lets PostgreSQL optimize joins and
-- aggregations more efficiently than repeated correlated subqueries.
-- ============================================================


-- ============================================================
-- SELECT 1A - Book inventory report
-- Shows the number of copies and available copies for every book.
-- Join + GROUP BY form.
-- Suitable for the catalog/inventory screen.
-- ============================================================
SELECT
    b.book_id,
    b.title,
    b.category,
    COUNT(bc.copy_no) AS total_copies,
    COUNT(bc.copy_no) FILTER (WHERE bc.status = 'Available') AS available_copies
FROM book AS b
LEFT JOIN book_copy AS bc
    ON bc.book_id = b.book_id
GROUP BY b.book_id, b.title, b.category
ORDER BY available_copies DESC, b.title;


-- ============================================================
-- SELECT 1B - Same report using correlated subqueries
-- The result is equivalent to SELECT 1A.
-- Correlated subqueries may scan BOOK_COPY repeatedly, while the
-- grouped join can aggregate the matching rows in one operation.
-- ============================================================
SELECT
    b.book_id,
    b.title,
    b.category,
    (
        SELECT COUNT(*)
        FROM book_copy AS bc
        WHERE bc.book_id = b.book_id
    ) AS total_copies,
    (
        SELECT COUNT(*)
        FROM book_copy AS bc
        WHERE bc.book_id = b.book_id
          AND bc.status = 'Available'
    ) AS available_copies
FROM book AS b
ORDER BY available_copies DESC, b.title;


-- ============================================================
-- SELECT 2A - Member loan activity by year and month
-- Uses a grouped join and separates the loan date into year/month.
-- Fines are summed without losing members who have no fine.
-- Suitable for the member activity screen.
-- ============================================================
SELECT
    lm.member_id,
    lm.university_id,
    CASE
        WHEN s.member_id IS NOT NULL THEN 'Student'
        WHEN p.member_id IS NOT NULL THEN 'Professor'
        ELSE 'Member'
    END AS member_type,
    EXTRACT(YEAR FROM l.loan_date)::INT AS loan_year,
    EXTRACT(MONTH FROM l.loan_date)::INT AS loan_month,
    COUNT(DISTINCT l.loan_id) AS loans_count,
    COALESCE(SUM(f.loan_fine_total), 0.00) AS total_fines
FROM library_member AS lm
JOIN loan AS l
    ON l.member_id = lm.member_id
LEFT JOIN (
    SELECT loan_id, SUM(amount) AS loan_fine_total
    FROM fine
    GROUP BY loan_id
) AS f
    ON f.loan_id = l.loan_id
LEFT JOIN student AS s
    ON s.member_id = lm.member_id
LEFT JOIN professor AS p
    ON p.member_id = lm.member_id
WHERE l.loan_date >= DATE '2025-01-01'
  AND l.loan_date < DATE '2026-01-01'
GROUP BY
    lm.member_id,
    lm.university_id,
    CASE
        WHEN s.member_id IS NOT NULL THEN 'Student'
        WHEN p.member_id IS NOT NULL THEN 'Professor'
        ELSE 'Member'
    END,
    EXTRACT(YEAR FROM l.loan_date),
    EXTRACT(MONTH FROM l.loan_date)
ORDER BY loan_year, loan_month, loans_count DESC, lm.member_id;


-- ============================================================
-- SELECT 2B - Same member activity report using correlated subqueries
-- The outer query returns one row per member who had a loan in 2025.
-- The subqueries calculate the loan count and fine total separately.
-- This is easier to write for one member, but usually less efficient
-- for many members because the subqueries are correlated to each row.
-- ============================================================
SELECT
    lm.member_id,
    lm.university_id,
    CASE
        WHEN s.member_id IS NOT NULL THEN 'Student'
        WHEN p.member_id IS NOT NULL THEN 'Professor'
        ELSE 'Member'
    END AS member_type,
    first_loan.loan_year,
    first_loan.loan_month,
    (
        SELECT COUNT(*)
        FROM loan AS l2
        WHERE l2.member_id = lm.member_id
          AND EXTRACT(YEAR FROM l2.loan_date) = first_loan.loan_year
          AND EXTRACT(MONTH FROM l2.loan_date) = first_loan.loan_month
    ) AS loans_count,
    COALESCE((
        SELECT SUM(f2.amount)
        FROM fine AS f2
        JOIN loan AS l3
            ON l3.loan_id = f2.loan_id
        WHERE l3.member_id = lm.member_id
          AND EXTRACT(YEAR FROM l3.loan_date) = first_loan.loan_year
          AND EXTRACT(MONTH FROM l3.loan_date) = first_loan.loan_month
    ), 0.00) AS total_fines
FROM library_member AS lm
JOIN (
    SELECT
        member_id,
        EXTRACT(YEAR FROM loan_date)::INT AS loan_year,
        EXTRACT(MONTH FROM loan_date)::INT AS loan_month
    FROM loan
    WHERE loan_date >= DATE '2025-01-01'
      AND loan_date < DATE '2026-01-01'
    GROUP BY member_id, EXTRACT(YEAR FROM loan_date), EXTRACT(MONTH FROM loan_date)
) AS first_loan
    ON first_loan.member_id = lm.member_id
LEFT JOIN student AS s
    ON s.member_id = lm.member_id
LEFT JOIN professor AS p
    ON p.member_id = lm.member_id
ORDER BY loan_year, loan_month, loans_count DESC, lm.member_id;


-- ============================================================
-- SELECT 3A - Popular reserved books
-- IN form: finds books that have at least one Pending or Ready
-- reservation, then aggregates the reservation queue.
-- Suitable for the reservations management screen.
-- ============================================================
SELECT
    b.book_id,
    b.title,
    b.category,
    COUNT(r.reservation_id) AS active_reservations,
    MIN(r.queue_position) AS first_queue_position,
    MAX(r.reservation_date)::DATE AS last_reservation_date
FROM book AS b
JOIN reservation AS r
    ON r.book_id = b.book_id
WHERE b.book_id IN (
    SELECT r2.book_id
    FROM reservation AS r2
    WHERE r2.status IN ('Pending', 'Ready')
)
  AND r.status IN ('Pending', 'Ready')
GROUP BY b.book_id, b.title, b.category
ORDER BY active_reservations DESC, first_queue_position, b.title;


-- ============================================================
-- SELECT 3B - Same reservation report using EXISTS
-- EXISTS stops searching after the first matching reservation.
-- It is often preferable when only existence is needed; the outer
-- join still calculates the report aggregates.
-- ============================================================
SELECT
    b.book_id,
    b.title,
    b.category,
    COUNT(r.reservation_id) AS active_reservations,
    MIN(r.queue_position) AS first_queue_position,
    MAX(r.reservation_date)::DATE AS last_reservation_date
FROM book AS b
JOIN reservation AS r
    ON r.book_id = b.book_id
   AND r.status IN ('Pending', 'Ready')
WHERE EXISTS (
    SELECT 1
    FROM reservation AS r2
    WHERE r2.book_id = b.book_id
      AND r2.status IN ('Pending', 'Ready')
)
GROUP BY b.book_id, b.title, b.category
ORDER BY active_reservations DESC, first_queue_position, b.title;


-- ============================================================
-- SELECT 4A - Members without unpaid fines
-- Uses EXISTS and NOT EXISTS to find members who borrowed at least
-- one book but currently have no unpaid fine.
-- ============================================================
SELECT
    lm.member_id,
    lm.university_id,
    lm.membership_status,
    lm.borrowing_limit,
    (
        SELECT COUNT(*)
        FROM loan AS l
        WHERE l.member_id = lm.member_id
    ) AS total_loans,
    (
        SELECT MAX(l.loan_date)
        FROM loan AS l
        WHERE l.member_id = lm.member_id
    ) AS last_loan_date
FROM library_member AS lm
WHERE EXISTS (
    SELECT 1
    FROM loan AS l1
    WHERE l1.member_id = lm.member_id
)
AND NOT EXISTS (
    SELECT 1
    FROM loan AS l2
    JOIN fine AS f
        ON f.loan_id = l2.loan_id
    WHERE l2.member_id = lm.member_id
      AND f.payment_status = 'Unpaid'
)
ORDER BY last_loan_date DESC NULLS LAST, lm.member_id;


-- ============================================================
-- SELECT 4B - Same report using LEFT JOIN and GROUP BY
-- The NULL test identifies members with no matching unpaid fine.
-- The grouped join generally avoids repeated correlated calculations.
-- ============================================================
SELECT
    lm.member_id,
    lm.university_id,
    lm.membership_status,
    lm.borrowing_limit,
    COUNT(DISTINCT l.loan_id) AS total_loans,
    MAX(l.loan_date) AS last_loan_date
FROM library_member AS lm
JOIN loan AS l
    ON l.member_id = lm.member_id
LEFT JOIN (
    SELECT DISTINCT l2.member_id
    FROM loan AS l2
    JOIN fine AS f2
        ON f2.loan_id = l2.loan_id
    WHERE f2.payment_status = 'Unpaid'
) AS members_with_unpaid_fines
    ON members_with_unpaid_fines.member_id = lm.member_id
WHERE members_with_unpaid_fines.member_id IS NULL
GROUP BY
    lm.member_id,
    lm.university_id,
    lm.membership_status,
    lm.borrowing_limit
ORDER BY last_loan_date DESC NULLS LAST, lm.member_id;


-- ============================================================
-- SELECT 5 - Loan duration analysis
-- Calculates the planned loan duration and the actual duration
-- in days, while displaying the loan year, month and day.
-- Useful for the loan history/report screen.
-- ============================================================
SELECT
    l.loan_id,
    b.title,
    lm.university_id,
    EXTRACT(YEAR FROM l.loan_date)::INT AS loan_year,
    EXTRACT(MONTH FROM l.loan_date)::INT AS loan_month,
    EXTRACT(DAY FROM l.loan_date)::INT AS loan_day,
    (l.due_date - l.loan_date) AS planned_days,
    (COALESCE(l.return_date, CURRENT_DATE) - l.loan_date) AS actual_days,
    l.renewal_count
FROM loan AS l
JOIN book AS b
    ON b.book_id = l.book_id
JOIN library_member AS lm
    ON lm.member_id = l.member_id
WHERE l.loan_date >= DATE '2025-01-01'
  AND l.loan_date < DATE '2025-02-01'
ORDER BY actual_days DESC, l.loan_id
LIMIT 100;


-- ============================================================
-- SELECT 6 - Reservation activity by category and month
-- Aggregates reservations by book category, status and reservation
-- month, giving the library a demand overview.
-- ============================================================
SELECT
    b.category,
    r.status,
    EXTRACT(YEAR FROM r.reservation_date)::INT AS reservation_year,
    EXTRACT(MONTH FROM r.reservation_date)::INT AS reservation_month,
    COUNT(*) AS reservations_count,
    ROUND(AVG(r.queue_position), 2) AS average_queue_position,
    COUNT(DISTINCT r.member_id) AS unique_members
FROM reservation AS r
JOIN book AS b
    ON b.book_id = r.book_id
GROUP BY
    b.category,
    r.status,
    EXTRACT(YEAR FROM r.reservation_date),
    EXTRACT(MONTH FROM r.reservation_date)
ORDER BY reservation_year, reservation_month, reservations_count DESC, b.category;


-- ============================================================
-- SELECT 7 - Fine report by month and reason
-- Splits the issue date into year/month and compares the number
-- of fines with the total amount and unpaid amount.
-- Useful for the fines/financial report screen.
-- ============================================================
SELECT
    EXTRACT(YEAR FROM f.issued_date)::INT AS issue_year,
    EXTRACT(MONTH FROM f.issued_date)::INT AS issue_month,
    f.reason,
    COUNT(*) AS fines_count,
    SUM(f.amount) AS total_amount,
    SUM(f.amount) FILTER (WHERE f.payment_status = 'Unpaid') AS unpaid_amount,
    COUNT(DISTINCT l.member_id) AS affected_members
FROM fine AS f
JOIN loan AS l
    ON l.loan_id = f.loan_id
JOIN book AS b
    ON b.book_id = l.book_id
GROUP BY
    EXTRACT(YEAR FROM f.issued_date),
    EXTRACT(MONTH FROM f.issued_date),
    f.reason
ORDER BY issue_year, issue_month, total_amount DESC, f.reason;


-- ============================================================
-- SELECT 8 - Borrowing utilization by member type
-- A nested aggregation compares each member's loans with the
-- borrowing limit and then summarizes the utilization level.
-- Suitable for a librarian dashboard.
-- ============================================================
SELECT
    member_type,
    utilization_level,
    COUNT(*) AS members_count,
    ROUND(AVG(total_loans), 2) AS average_loans,
    ROUND(AVG(borrowing_limit), 2) AS average_limit,
    MAX(total_loans) AS maximum_loans
FROM (
    SELECT
        lm.member_id,
        CASE
            WHEN s.member_id IS NOT NULL THEN 'Student'
            WHEN p.member_id IS NOT NULL THEN 'Professor'
            ELSE 'Member'
        END AS member_type,
        lm.borrowing_limit,
        COUNT(l.loan_id) AS total_loans,
        CASE
            WHEN COUNT(l.loan_id) = 0 THEN 'No loans'
            WHEN COUNT(l.loan_id) >= lm.borrowing_limit THEN 'At or above limit'
            WHEN COUNT(l.loan_id) * 2 >= lm.borrowing_limit THEN 'Half to limit'
            ELSE 'Below half'
        END AS utilization_level
    FROM library_member AS lm
    LEFT JOIN loan AS l
        ON l.member_id = lm.member_id
    LEFT JOIN student AS s
        ON s.member_id = lm.member_id
    LEFT JOIN professor AS p
        ON p.member_id = lm.member_id
    GROUP BY
        lm.member_id,
        lm.borrowing_limit,
        CASE
            WHEN s.member_id IS NOT NULL THEN 'Student'
            WHEN p.member_id IS NOT NULL THEN 'Professor'
            ELSE 'Member'
        END
) AS member_utilization
GROUP BY member_type, utilization_level
ORDER BY member_type, members_count DESC, utilization_level;


-- ============================================================
-- DELETE 1 - Remove one expired completed reservation
-- Deletes at most one old reservation for a Computer Science book.
-- Review the selected row before running this statement; DELETE is
-- permanent unless it is executed inside a transaction and rolled back.
-- ============================================================
DELETE FROM reservation AS r
WHERE r.reservation_id = (
    SELECT r2.reservation_id
    FROM reservation AS r2
    JOIN book AS b
        ON b.book_id = r2.book_id
    WHERE r2.status = 'Completed'
      AND r2.expiry_date < DATE '2025-03-01'
      AND b.category = 'Computer Science'
    ORDER BY r2.reservation_date, r2.reservation_id
    LIMIT 1
)
RETURNING reservation_id, member_id, book_id, status, expiry_date;


-- ============================================================
-- DELETE 2 - Remove one reviewed fine from a returned loan
-- The candidate is selected through its loan and book. Confirm that
-- the fine was entered incorrectly before executing the deletion.
-- ============================================================
DELETE FROM fine AS f
WHERE f.fine_id = (
    SELECT f2.fine_id
    FROM fine AS f2
    JOIN loan AS l
        ON l.loan_id = f2.loan_id
    JOIN book AS b
        ON b.book_id = l.book_id
    WHERE f2.reason = 'Damaged'
      AND l.return_date IS NOT NULL
      AND l.return_date < l.due_date
      AND b.category = 'Mathematics'
    ORDER BY f2.issued_date, f2.fine_id
    LIMIT 1
)
RETURNING fine_id, loan_id, amount, reason, payment_status;


-- ============================================================
-- DELETE 3 - Remove one old returned loan with no associated fine
-- The subquery excludes loans referenced by FINE, so the delete does
-- not violate the foreign-key relationship.
-- This removes historical data; use only after confirming the row.
-- ============================================================
DELETE FROM loan AS l
WHERE l.loan_id = (
    SELECT l2.loan_id
    FROM loan AS l2
    JOIN library_member AS lm
        ON lm.member_id = l2.member_id
    JOIN book AS b
        ON b.book_id = l2.book_id
    WHERE l2.return_date IS NOT NULL
      AND l2.loan_date < DATE '2025-01-31'
      AND NOT EXISTS (
          SELECT 1
          FROM fine AS f
          WHERE f.loan_id = l2.loan_id
      )
    ORDER BY l2.return_date, lm.member_id, b.book_id, l2.loan_id
    LIMIT 1
)
RETURNING loan_id, member_id, book_id, loan_date, return_date;


-- ============================================================
-- UPDATE 1 - Record payment of one unpaid fine
-- Sets both payment_status and paid_date so the existing FINE check
-- constraint remains satisfied.
-- ============================================================
UPDATE fine AS f
SET payment_status = 'Paid',
    paid_date = CURRENT_DATE
WHERE f.fine_id = (
    SELECT f2.fine_id
    FROM fine AS f2
    JOIN loan AS l
        ON l.loan_id = f2.loan_id
    JOIN library_member AS lm
        ON lm.member_id = l.member_id
    WHERE f2.payment_status = 'Unpaid'
      AND l.return_date IS NOT NULL
    ORDER BY f2.issued_date, lm.member_id, f2.fine_id
    LIMIT 1
)
RETURNING fine_id, loan_id, amount, payment_status, paid_date;


-- ============================================================
-- UPDATE 2 - Renew one active student's library membership
-- Selects a student with borrowing history and extends the expiry by
-- one year. Only one member is updated.
-- ============================================================
UPDATE library_member AS lm
SET membership_expiry = (lm.membership_expiry + INTERVAL '1 year')::DATE
WHERE lm.member_id = (
    SELECT s.member_id
    FROM student AS s
    JOIN library_member AS member_record
        ON member_record.member_id = s.member_id
    JOIN loan AS l
        ON l.member_id = s.member_id
    WHERE member_record.membership_status = 'Active'
    GROUP BY s.member_id, member_record.membership_expiry
    ORDER BY COUNT(l.loan_id) DESC, member_record.membership_expiry, s.member_id
    LIMIT 1
)
RETURNING member_id, university_id, membership_status, membership_expiry;


-- ============================================================
-- UPDATE 3 - Send one available copy for maintenance
-- Selects an available copy in a Computer Science title and changes
-- its status, keeping the copy out of circulation during inspection.
-- ============================================================
UPDATE book_copy AS bc
SET status = 'Maintenance'
WHERE (bc.copy_no, bc.book_id) = (
    SELECT bc2.copy_no, bc2.book_id
    FROM book_copy AS bc2
    JOIN book AS b
        ON b.book_id = bc2.book_id
    WHERE bc2.status = 'Available'
      AND b.category = 'Computer Science'
      AND NOT EXISTS (
          SELECT 1
          FROM loan AS l
          WHERE l.copy_no = bc2.copy_no
            AND l.book_id = bc2.book_id
            AND l.return_date IS NULL
      )
    ORDER BY bc2.acquisition_date, b.book_id, bc2.copy_no
    LIMIT 1
)
RETURNING book_id, copy_no, shelf_location, condition, status;
