-- ============================================================
-- Stage 2 - Additional constraints
-- PostgreSQL
--
-- Run this file once, after confirming the existing data complies
-- with these rules. The current Stage 1 generated data complies.
-- ============================================================


-- A loan may be renewed at most three times.
ALTER TABLE loan
ADD CONSTRAINT chk_loan_max_renewals
CHECK (renewal_count <= 3);


-- A loan period may not exceed 60 days.
ALTER TABLE loan
ADD CONSTRAINT chk_loan_max_duration
CHECK (due_date <= loan_date + 60);


-- A member's borrowing limit must be between 1 and 10 copies.
ALTER TABLE library_member
ADD CONSTRAINT chk_member_borrowing_limit_range
CHECK (borrowing_limit BETWEEN 1 AND 10);


-- ============================================================
-- Constraint tests
-- Run each statement separately after applying the constraints.
-- Each statement is expected to fail with a CHECK constraint error.
-- Keep these tests commented so that running this file installs the
-- constraints without deliberately stopping on an expected error.
-- ============================================================

-- UPDATE loan
-- SET renewal_count = 4
-- WHERE loan_id = 1;
-- Expected: violates chk_loan_max_renewals.

-- UPDATE loan
-- SET due_date = loan_date + 61
-- WHERE loan_id = 1;
-- Expected: violates chk_loan_max_duration.

-- UPDATE library_member
-- SET borrowing_limit = 11
-- WHERE member_id = 1;
-- Expected: violates chk_member_borrowing_limit_range.
