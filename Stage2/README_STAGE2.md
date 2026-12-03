# Database Project – Stage 2

## Cover Page

| | |
|---|---|
| **Submitted by** | Elone EZRA 2379685 <br> Lior Benayoun 2367147 |
| **System** | University Management System |
| **Selected unit** | Library System |
| **Stage** | Stage 2 – Queries, Constraints, Transactions and Indexes |

---

## Table of Contents

1. [Introduction](#introduction)
2. [SELECT Queries](#select-queries)
3. [Comparison of the Double Queries](#comparison-of-the-double-queries)
4. [DELETE Queries](#delete-queries)
5. [UPDATE Queries](#update-queries)
6. [Constraints](#constraints)
7. [Commit and Rollback](#commit-and-rollback)
8. [Indexes](#indexes)
9. [Folder Structure](#folder-structure)

---

## Introduction

This stage works on the library database built in Stage 1 (500 books, 20,000 copies, 20,000 members, 5,000 loans, 1,000 reservations, 500 fines). It includes:

- **8 SELECT queries**. Queries 1–4 are each written in two equivalent forms, and the forms are compared for efficiency – [Queries.sql](Queries.sql)
- **3 DELETE and 3 UPDATE queries** – [Queries.sql](Queries.sql)
- **3 new constraints** added with `ALTER TABLE` – [Constraints.sql](Constraints.sql)
- **Examples of COMMIT and ROLLBACK** – [Rollback.sql](Rollback.sql)
- **3 indexes**, with execution times measured before and after – [Index.sql](Index.sql)

**Environment:** PostgreSQL 18.6 running in Docker. The queries were run from the PostgreSQL extension for VS Code.

**Execution times** come from the `Execution Time` line of `EXPLAIN ANALYZE`. Each value is the median of 3 runs with a warm cache. The times were measured after the 3 indexes of section 8 had been created.

---

## SELECT Queries

### SELECT 1A – Book inventory report (JOIN + GROUP BY)

**Description:** For every book in the catalog, the query shows the total number of physical copies and how many of them are currently available. The list is sorted by the number of available copies. The query is used by the catalog/inventory screen.

```sql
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
```

<!-- Screenshot of the execution: images/select1a_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select1a_result.png -->

**Execution time:** ≈ 19 ms

---

### SELECT 1B – Book inventory report (correlated subqueries)

**Description:** This report is the same as 1A. Here, each count is computed by a separate subquery that runs once for every book.

```sql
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
```

<!-- Screenshot of the execution: images/select1b_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select1b_result.png -->

**Execution time:** ≈ 23 ms with the index on `book_copy(book_id)`. Without the index it took ≈ 650–1,050 ms (see [Indexes](#indexes)).

---

### SELECT 2A – Member loan activity by year and month (JOIN + GROUP BY)

**Description:** For every member who borrowed books in 2025, the query shows:
- the member type (Student / Professor)
- the number of loans in each month
- the total amount of fines on those loans

The loan date is split into year and month. The query is used by the member activity screen.

```sql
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
```

<!-- Screenshot of the execution: images/select2a_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select2a_result.png -->

**Execution time:** ≈ 36 ms

---

### SELECT 2B – Member loan activity (correlated subqueries)

**Description:** This report is the same as 2A. The outer query lists each member and month. Two correlated subqueries then compute the number of loans and the total of fines for that member and month.

```sql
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
```

<!-- Screenshot of the execution: images/select2b_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select2b_result.png -->

**Execution time:** ≈ 877 ms

---

### SELECT 3A – Popular reserved books (IN)

**Description:** The query lists the books that have at least one active reservation (`Pending` or `Ready`). For each book it shows:
- the number of active reservations
- the first position in the waiting queue
- the date of the last reservation

The query is used by the reservations management screen.

```sql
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
```

<!-- Screenshot of the execution: images/select3a_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select3a_result.png -->

**Execution time:** ≈ 0.5 ms

---

### SELECT 3B – Popular reserved books (EXISTS)

**Description:** This report is the same as 3A. The filter on books that have an active reservation is written with `EXISTS` instead of `IN`.

```sql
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
```

<!-- Screenshot of the execution: images/select3b_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select3b_result.png -->

**Execution time:** ≈ 0.5 ms

---

### SELECT 4A – Members without unpaid fines (EXISTS / NOT EXISTS)

**Description:** The query finds the members who borrowed at least one book and have no unpaid fine. For each of them it shows:
- the total number of loans
- the date of the last loan

```sql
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
```

<!-- Screenshot of the execution: images/select4a_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select4a_result.png -->

**Execution time:** ≈ 42 ms

---

### SELECT 4B – Members without unpaid fines (LEFT JOIN + GROUP BY)

**Description:** This report is the same as 4A. A `LEFT JOIN` with the list of members who have unpaid fines is used. The members for which the join finds nothing (`IS NULL`) are the members without unpaid fines.

```sql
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
```

<!-- Screenshot of the execution: images/select4b_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select4b_result.png -->

**Execution time:** ≈ 25 ms

---

### SELECT 5 – Loan duration analysis

**Description:** For the loans of January 2025, the query shows:
- the book title and the member
- the day, month and year of the loan
- the planned duration of the loan (due date − loan date)
- its actual duration (return date, or today if the book is not returned, − loan date)

The result is sorted by actual duration and limited to 100 rows. The query is used by the loan history screen.

```sql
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
```

<!-- Screenshot of the execution: images/select5_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select5_result.png -->

**Execution time:** ≈ 20 ms

---

### SELECT 6 – Reservation activity by category and month

**Description:** The query groups the reservations by book category, reservation status and month. For each group it shows:
- the number of reservations
- the average position in the queue
- the number of different members

This gives the library an overview of the demand.

```sql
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
```

<!-- Screenshot of the execution: images/select6_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select6_result.png -->

**Execution time:** ≈ 10 ms

---

### SELECT 7 – Fine report by month and reason

**Description:** The query groups the fines by month of issue and by reason (Late / Lost / Damaged). For each group it shows:
- the number of fines
- the total amount
- the unpaid amount
- the number of members affected

The query is used by the financial report screen.

```sql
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
```

<!-- Screenshot of the execution: images/select7_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select7_result.png -->

**Execution time:** ≈ 3.5 ms

---

### SELECT 8 – Borrowing utilization by member type

**Description:** A nested aggregation in two steps:
1. The inner query counts the loans of each member and compares the count with the member's borrowing limit. It assigns a level: no loans / below half / half to limit / at or above limit.
2. The outer query groups the members by type (Student / Professor) and by level.

The query is used by the librarian dashboard.

```sql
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
```

<!-- Screenshot of the execution: images/select8_run.png -->
<!-- Screenshot of the result (up to 5 rows): images/select8_result.png -->

**Execution time:** ≈ 96 ms

---

## Comparison of the Double Queries

| Query | Form A | Time A | Form B | Time B | More efficient |
|---|---|---|---|---|---|
| 1 – Inventory | JOIN + GROUP BY | ≈ 19 ms | Correlated subqueries | ≈ 23 ms (≈ 650–1,050 ms without index) | **A** |
| 2 – Member activity | JOIN + GROUP BY | ≈ 36 ms | Correlated subqueries | ≈ 877 ms | **A** (≈ 24× faster) |
| 3 – Reserved books | IN | ≈ 0.5 ms | EXISTS | ≈ 0.5 ms | Equivalent |
| 4 – No unpaid fines | EXISTS / NOT EXISTS + subqueries | ≈ 42 ms | LEFT JOIN + GROUP BY | ≈ 25 ms | **B** |

**Query 1:** Form A reads `BOOK_COPY` once and computes both counts in one pass (`COUNT` and `COUNT ... FILTER`). Form B runs two subqueries for each of the 500 books, so `BOOK_COPY` is searched 1,000 times. With the index on `book_copy(book_id)`, each search is fast and the two forms become close. Without the index, form B is about 50 times slower. Form A is better because it does not depend on an index.

**Query 2:** This is the largest difference. In form B, the subqueries are correlated with each (member, month) row. They also filter on `EXTRACT(YEAR/MONTH FROM loan_date)`, and no index can be used on an expression like this. So `LOAN` is read again and again. Form A reads `LOAN` once and aggregates the fines in a single pre-grouped subquery, which makes it about 24 times faster.

**Query 3:** PostgreSQL turns both `IN (subquery)` and `EXISTS` into the same *semi-join*, so the execution plans and the times are the same. In general, `EXISTS` is preferred when only the existence of a row matters: it stops at the first match and it handles `NULL` values safely. Here the `RESERVATION` table is small (1,000 rows), so the difference cannot be seen.

**Query 4:** Form A runs two correlated subqueries (count of loans and last loan date) for every member that is kept. Form B reads `LOAN` once, builds the list of members with unpaid fines once, and then joins and groups. This makes form B about 1.7 times faster. The `LEFT JOIN ... IS NULL` written here does the same work as `NOT EXISTS` (an *anti-join*). The gain of form B comes from replacing the repeated subqueries in the `SELECT` clause with a single `GROUP BY`.

**General conclusion:** The form that reads each table once and aggregates the rows with `GROUP BY` (A for queries 1 and 2, B for query 4) is more efficient than correlated subqueries, which are re-run for every row of the outer query. The difference grows with the size of the tables.

---

## DELETE Queries

### DELETE 1 – Remove one expired completed reservation

**Description:** The query deletes one old reservation for a Computer Science book. The reservation must have status `Completed` and must have expired before 1 March 2025. If several reservations match, it deletes the oldest one (smallest `reservation_date`). `RETURNING` displays the deleted row.

```sql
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
```

### DELETE 2 – Remove one fine entered by mistake

**Description:** The query deletes one fine with reason `Damaged` on a Mathematics book. The loan of this fine was returned before its due date, so the fine is considered an input error. The fine is found through its loan and its book. If several fines match, the oldest one is deleted.

```sql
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
```

### DELETE 3 – Remove one old returned loan with no fine

**Description:** The query deletes one loan from the history. The loan must have been returned and must date from before 31 January 2025. The condition `NOT EXISTS` excludes the loans that have a fine, because the foreign key `FINE.loan_id` would block their deletion.

```sql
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
```

---

## UPDATE Queries

### UPDATE 1 – Record the payment of an unpaid fine

**Description:** The query marks the oldest unpaid fine of a returned loan as paid (`Paid`) and sets the payment date to today. Both columns are updated in the same statement, so that the CHECK constraint of `FINE` is respected. This constraint requires `paid_date` to be filled if and only if the status is `Paid`.

```sql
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
```

### UPDATE 2 – Renew a student's membership

**Description:** The query extends by one year the membership of one student. The student must be active and must have borrowed the most books. If several students have the same number of loans, the one whose membership expires first is chosen.

```sql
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
```

### UPDATE 3 – Send an available copy for maintenance

**Description:** The query chooses one copy of a Computer Science book. The copy must be `Available` and must not be on an open loan (no loan without a return date). If several copies match, the one acquired first is chosen. Its status is changed to `Maintenance`, which takes it out of circulation during the inspection.

```sql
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
```

---

## Constraints

Three business rules were added with `ALTER TABLE` ([Constraints.sql](Constraints.sql)). The existing data already respects these rules, so the constraints can be added without errors.

### Constraint 1 – At most 3 renewals per loan

**Change:** A `CHECK` constraint is added on `LOAN`. It limits `renewal_count` to 3, so a member cannot keep a book forever by renewing the loan again and again.

```sql
ALTER TABLE loan
ADD CONSTRAINT chk_loan_max_renewals
CHECK (renewal_count <= 3);
```

**Test – data that violates the constraint:**

```sql
UPDATE loan
SET renewal_count = 4
WHERE loan_id = 1;
```

```
ERROR:  new row for relation "loan" violates check constraint "chk_loan_max_renewals"
DETAIL:  Failing row contains (1, 2025-01-01, 2025-01-22, 2025-01-18, 4, 14, 1, 1).
```

### Constraint 2 – A loan period of at most 60 days

**Change:** A `CHECK` constraint is added on `LOAN`. The due date may not be more than 60 days after the loan date.

```sql
ALTER TABLE loan
ADD CONSTRAINT chk_loan_max_duration
CHECK (due_date <= loan_date + 60);
```

**Test – data that violates the constraint:**

```sql
UPDATE loan
SET due_date = loan_date + 61
WHERE loan_id = 1;
```

```
ERROR:  new row for relation "loan" violates check constraint "chk_loan_max_duration"
DETAIL:  Failing row contains (1, 2025-01-01, 2025-03-03, 2025-01-18, 0, 14, 1, 1).
```

### Constraint 3 – Borrowing limit between 1 and 10

**Change:** A `CHECK` constraint is added on `LIBRARY_MEMBER`. Before, the only rule was `borrowing_limit >= 0`. Now the limit must be between 1 and 10 books.

```sql
ALTER TABLE library_member
ADD CONSTRAINT chk_member_borrowing_limit_range
CHECK (borrowing_limit BETWEEN 1 AND 10);
```

**Test – data that violates the constraint:**

```sql
UPDATE library_member
SET borrowing_limit = 11
WHERE member_id = 1;
```

```
ERROR:  new row for relation "library_member" violates check constraint "chk_member_borrowing_limit_range"
DETAIL:  Failing row contains (1, 100001, 2025-09-01, Active, 11, 2028-09-01).
```

In each case, PostgreSQL refuses the change and the row keeps its previous value.

---

## Commit and Rollback

The examples are in [Rollback.sql](Rollback.sql). Both examples change the same row, copy n°1 of book n°1 in `BOOK_COPY`. The state of the row is displayed with this query:

```sql
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;
```

### Example 1 – ROLLBACK

A change made inside a transaction is cancelled. The database returns to its initial state.

**Step 1 – Initial state**

![Initial state](images/initial.png)

**Step 2 – Start the transaction and update the row**

```sql
BEGIN;

UPDATE book_copy
SET status = 'Maintenance',
    condition = 'Damaged'
WHERE book_id = 1 AND copy_no = 1;
```

**Step 3 – State after the update, inside the transaction.** The change is visible in this session, but it is not saved yet.

![State after update](images/after_update.png)

**Step 4 – Cancel the transaction**

```sql
ROLLBACK;
```

**Step 5 – State after ROLLBACK.** The row is back to its initial state.

![State after rollback](images/initial.png)

### Example 2 – COMMIT

A change made inside a transaction is saved permanently.

**Step 1 – Initial state**

![Initial state](images/initial.png)

**Step 2 – Start the transaction and update the row**

```sql
BEGIN;

UPDATE book_copy
SET status = 'Maintenance'
WHERE book_id = 1 AND copy_no = 1;
```

**Step 3 – State after the update, inside the transaction**

![State after update](images/after_update.png)

**Step 4 – Save the transaction**

```sql
COMMIT;
```

**Step 5 – State after COMMIT.** The change is permanent. A `ROLLBACK` run now would no longer cancel it.

![State after commit](images/after_update.png)

**Conclusion:**
- Until `COMMIT` is executed, a change exists only inside the transaction, and `ROLLBACK` can cancel it.
- After `COMMIT`, the change is permanent.

At the end of the file, a final `UPDATE` sets the row back to its original value, so that the script can be run again.

---

## Indexes

The indexes are in [Index.sql](Index.sql). For each index, the same query is run with `EXPLAIN ANALYZE` before and after the `CREATE INDEX`.

**Why these columns:** All three are foreign keys that the queries use in joins and subqueries. PostgreSQL automatically indexes only `PRIMARY KEY` and `UNIQUE` columns. It does not index foreign keys.

| Index | Column | Reason |
|---|---|---|
| `idx_book_copy_book_id` | `book_copy(book_id)` | The primary key is `(copy_no, book_id)`. Because `book_id` is its second column, the primary key cannot be used efficiently to search by `book_id` alone. |
| `idx_loan_member_id` | `loan(member_id)` | Searching the loans of a member (member card, queries 2, 4 and 8). |
| `idx_loan_book_id` | `loan(book_id)` | Borrowing history of a book. The existing index `one_active_loan_per_copy` covers only the loans that are not returned. |

```sql
CREATE INDEX idx_book_copy_book_id ON book_copy (book_id);
CREATE INDEX idx_loan_member_id    ON loan (member_id);
CREATE INDEX idx_loan_book_id      ON loan (book_id);
```

### Index 1 – `book_copy(book_id)` tested with SELECT 1B

**Before the index:** There is no index that starts with `book_id`. For each of the 500 books, PostgreSQL must scan the whole primary key index of `BOOK_COPY` (Bitmap Index Scan on `book_copy_pkey`, 20,523 index searches).

![Before index](images/before_index.png)

**After the index:** Each subquery goes directly to the 40 copies of the book (Index Only Scan / Index Scan on `idx_book_copy_book_id`, 500 index searches). The number of buffers read drops from 46,785 to 1,683.

![After index](images/after_index.png)

### Results

| Index | Test query | Plan before | Time before | Plan after | Time after | Gain |
|---|---|---|---|---|---|---|
| `idx_book_copy_book_id` | SELECT 1B | Full scan of `book_copy_pkey` × 500 | 654.8 ms | Index (Only) Scan × 500 | 21.2 ms | ≈ 31× faster |
| `idx_loan_member_id` | Loans of one member | Seq Scan on `loan` (5,000 rows) | 0.38 ms | Index Scan | 0.06 ms | ≈ 6× faster |
| `idx_loan_book_id` | History of one book | Seq Scan on `loan` (5,000 rows) | 0.49 ms | Bitmap Index Scan | 0.09 ms | ≈ 5× faster |

For indexes 2 and 3, the times are below 1 ms, so a single measurement is not reliable. These values are the median of 6 runs with a warm cache.

### Explanation of the results

- **The largest gain is on index 1:** 654.8 ms → 21.2 ms. Query 1B searches `BOOK_COPY` (20,000 rows) twice for each book, which makes 1,000 searches. Without the index, each search costs a full scan of the primary key index. With the index, each search reads only the 40 rows of the book. The cost estimated by the planner falls from 156,200 to 9,203.
- **Indexes 2 and 3 give a real gain of 5 to 6 times,** but the absolute times are small. `LOAN` contains only 5,000 rows, and a `Seq Scan` of this table already takes less than 1 ms. The gain will grow with the size of the table, because a `Seq Scan` grows linearly with the number of rows and an index search grows only logarithmically.
- **An index has a cost.** It takes disk space and slows down `INSERT`, `UPDATE` and `DELETE` a little, because the index must be updated too. An index should therefore be created only on columns that are often used in searches and joins, as was done here.

---

## Folder Structure

```
Stage2/
├── README_STAGE2.md     # this report
├── Queries.sql          # 8 SELECT (4 of them in two forms), 3 DELETE, 3 UPDATE
├── Constraints.sql      # 3 ALTER TABLE ... ADD CONSTRAINT + tests
├── Rollback.sql         # COMMIT and ROLLBACK examples
├── Index.sql            # 3 indexes + EXPLAIN ANALYZE before/after + results
└── images/              # screenshots used in this report
```
