-- ============================================================
-- Stage 2 - COMMIT and ROLLBACK
-- University Library Database
-- PostgreSQL
--
-- Run each block one statement at a time (select the line and
-- execute it) to observe the state of the database at every step.
-- Example row used: copy n°1 of book n°1 (status = 'Available').
-- ============================================================


-- ============================================================
-- EXAMPLE 1 - ROLLBACK
-- A change made inside a transaction is cancelled.
-- ============================================================

-- Step 1: initial state -> status = 'Available'
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;

-- Step 2: start the transaction
BEGIN;

-- Step 3: modify the row
UPDATE book_copy
SET status = 'Maintenance',
    condition = 'Damaged'
WHERE book_id = 1 AND copy_no = 1;

-- Step 4: state inside the transaction -> status = 'Maintenance', condition = 'Damaged'
-- (the change is visible only in this session, not yet saved)
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;

-- Step 5: cancel the transaction
ROLLBACK;

-- Step 6: state after ROLLBACK -> back to status = 'Available', condition = 'Good'
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;


-- ============================================================
-- EXAMPLE 2 - COMMIT
-- A change made inside a transaction is saved permanently.
-- ============================================================

-- Step 1: initial state -> status = 'Available'
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;

-- Step 2: start the transaction
BEGIN;

-- Step 3: modify the row
UPDATE book_copy
SET status = 'Maintenance'
WHERE book_id = 1 AND copy_no = 1;

-- Step 4: state inside the transaction -> status = 'Maintenance'
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;

-- Step 5: save the transaction
COMMIT;

-- Step 6: state after COMMIT -> status stays 'Maintenance'
-- (a ROLLBACK now has no effect: the change is permanent)
SELECT copy_no, book_id, status, condition
FROM book_copy
WHERE book_id = 1 AND copy_no = 1;


-- ============================================================
-- CLEANUP - put the row back to its original value
-- so the script can be run again.
-- ============================================================
UPDATE book_copy
SET status = 'Available'
WHERE book_id = 1 AND copy_no = 1;
