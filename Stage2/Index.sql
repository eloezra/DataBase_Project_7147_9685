-- ============================================================
-- Stage 2 - INDEXES
-- University Library Database
-- PostgreSQL
--
-- For each index:
--   1. EXPLAIN ANALYZE the query WITHOUT the index (before)
--   2. CREATE INDEX
--   3. EXPLAIN ANALYZE the same query WITH the index (after)
-- Compare the plan (Seq Scan -> Index Scan / Bitmap Index Scan)
-- and the "Execution Time" line between before and after.
--
-- Why these columns: they are foreign keys used in joins and
-- correlated subqueries, but PostgreSQL does NOT create an index
-- automatically on a foreign key (only on PRIMARY KEY / UNIQUE).
--   - book_copy(book_id): the primary key is (copy_no, book_id),
--     book_id is the 2nd column, so searching by book_id alone
--     cannot use the primary key efficiently.
--   - loan(member_id) and loan(book_id): no index at all.
-- ============================================================


-- ------------------------------------------------------------
-- RESET - remove the indexes if they already exist, so the
-- "before" measurements are really done without them.
-- ------------------------------------------------------------
DROP INDEX IF EXISTS idx_book_copy_book_id;
DROP INDEX IF EXISTS idx_loan_member_id;
DROP INDEX IF EXISTS idx_loan_book_id;

-- Refresh the table statistics used by the planner
ANALYZE book_copy;
ANALYZE loan;


-- ============================================================
-- INDEX 1 - book_copy(book_id)
-- Test query: SELECT 1B (inventory with correlated subqueries).
-- For each of the 500 books, the subqueries search BOOK_COPY
-- (20 000 rows) by book_id.
-- ============================================================

-- BEFORE: no index starts with book_id, so PostgreSQL scans the whole
-- primary key index book_copy_pkey (copy_no, book_id) for every book
EXPLAIN ANALYZE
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

-- Create the index
CREATE INDEX idx_book_copy_book_id ON book_copy (book_id);
ANALYZE book_copy;

-- AFTER: expected Index Scan / Bitmap Index Scan using idx_book_copy_book_id
EXPLAIN ANALYZE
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
-- INDEX 2 - loan(member_id)
-- Test query: loan summary of one member (member card screen).
-- Without an index, PostgreSQL must read all 5 000 loans to find
-- the few loans of this member.
-- ============================================================

-- BEFORE: expected Seq Scan on loan with "Rows Removed by Filter"
EXPLAIN ANALYZE
SELECT
    l.member_id,
    COUNT(*) AS total_loans,
    MAX(l.loan_date) AS last_loan_date,
    COUNT(*) FILTER (WHERE l.return_date IS NULL) AS active_loans
FROM loan AS l
WHERE l.member_id = 1
GROUP BY l.member_id;

-- Create the index
CREATE INDEX idx_loan_member_id ON loan (member_id);
ANALYZE loan;

-- AFTER: expected Index Scan / Bitmap Index Scan using idx_loan_member_id
EXPLAIN ANALYZE
SELECT
    l.member_id,
    COUNT(*) AS total_loans,
    MAX(l.loan_date) AS last_loan_date,
    COUNT(*) FILTER (WHERE l.return_date IS NULL) AS active_loans
FROM loan AS l
WHERE l.member_id = 1
GROUP BY l.member_id;


-- ============================================================
-- INDEX 3 - loan(book_id)
-- Test query: borrowing history of one book (book detail screen).
-- The existing index one_active_loan_per_copy only covers loans
-- that are not returned, so it cannot be used for the full history.
-- ============================================================

-- BEFORE: expected Seq Scan on loan with "Rows Removed by Filter"
EXPLAIN ANALYZE
SELECT
    l.loan_id,
    l.copy_no,
    l.member_id,
    l.loan_date,
    l.due_date,
    l.return_date
FROM loan AS l
WHERE l.book_id = 1
ORDER BY l.loan_date DESC;

-- Create the index
CREATE INDEX idx_loan_book_id ON loan (book_id);
ANALYZE loan;

-- AFTER: expected Index Scan / Bitmap Index Scan using idx_loan_book_id
EXPLAIN ANALYZE
SELECT
    l.loan_id,
    l.copy_no,
    l.member_id,
    l.loan_date,
    l.due_date,
    l.return_date
FROM loan AS l
WHERE l.book_id = 1
ORDER BY l.loan_date DESC;


-- ============================================================
-- CHECK - list the indexes created on the tables
-- ============================================================
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE indexname IN ('idx_book_copy_book_id', 'idx_loan_member_id', 'idx_loan_book_id')
ORDER BY tablename, indexname;


-- ============================================================
-- RESULTS - measured on PostgreSQL 18.6 (Docker), 2026-11-30
-- "Execution Time" from EXPLAIN ANALYZE.
-- Index 1: single run of this script.
-- Indexes 2 and 3: median of 6 warm-cache runs, because a single
-- run below 1 ms is too noisy (the first run after CREATE INDEX was
-- even slower, 0.71 ms / 0.81 ms, because the index was not cached yet).
-- ============================================================
-- | Index                 | Plan before                          | Time before | Plan after                           | Time after | Gain      |
-- |-----------------------|--------------------------------------|-------------|--------------------------------------|------------|-----------|
-- | idx_book_copy_book_id | Full scan of book_copy_pkey x500     | 1049.39 ms  | Index (Only) Scan idx_book_copy_book_id x500 | 17.07 ms | ~61x faster |
-- | idx_loan_member_id    | Seq Scan on loan (5 000 rows read)   |    0.38 ms  | Index Scan idx_loan_member_id        |  0.06 ms   | ~6x faster  |
-- | idx_loan_book_id      | Seq Scan on loan (5 000 rows read)   |    0.49 ms  | Bitmap Index Scan idx_loan_book_id   |  0.09 ms   | ~5x faster  |
--
-- Index 1 details: each probe of book_copy dropped from ~0.1 ms to
-- ~0.01 ms, repeated 500 times (once per book) -> 1049 ms -> 17 ms.
-- The planner cost of the query dropped from 156 200 to 9 203.
--
-- Conclusion: the index on book_copy(book_id) gives the largest gain,
-- because the correlated subqueries search BOOK_COPY 1 000 times.
-- On LOAN (only 5 000 rows) the gain is real (5-6x) but small in
-- absolute time; it grows with the size of the table.
-- Note: member 1 has no loan, so query 2 returns 0 rows; the index
-- still avoids reading the 5 000 loans to find that out.
