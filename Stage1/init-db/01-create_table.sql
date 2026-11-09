
-- ============================================================
-- UNIVERSITY LIBRARY DATABASE
-- ============================================================


-- ============================================================
-- 1. BOOK
-- ============================================================
-- Description:
-- Represents a book title in the university library catalog.
-- A book can have multiple physical copies.
--
-- Attributes:
-- book_id          : Unique identifier of the book.
-- isbn             : International Standard Book Number.
-- title            : Title of the book.
-- category         : Subject area (Computer Science, Math, etc.).
-- language         : Language in which the book is written.
-- edition          : Edition number of the book.
-- author           : Author of the book.
-- publisher        : Publishing company.
-- publication_year : Year the book was published.
--
-- Primary Key: book_id
-- Alternate Key: isbn
--
-- Relationship:
-- BOOK (1) ---- (N) BOOK_COPY
-- ============================================================

CREATE TABLE BOOK (
    book_id INT PRIMARY KEY,
    isbn VARCHAR(13) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    category VARCHAR(50) NOT NULL,
    language VARCHAR(30) NOT NULL,
    edition INT NOT NULL,
    author VARCHAR(150) NOT NULL,
    publisher VARCHAR(100) NOT NULL,
    publication_year INT NOT NULL,

    CHECK (edition > 0),
    CHECK (publication_year > 0)
);


-- ============================================================
-- 2. BOOK_COPY (WEAK ENTITY)
-- ============================================================
-- Description:
-- Represents a physical copy of a book.
-- A book may have several copies, each with its own condition,
-- location, acquisition date, and availability status.
--
-- BOOK_COPY is a weak entity because its identification
-- depends on the BOOK entity.
--
-- Attributes:
-- copy_no          : Copy number within a specific book.
-- acquisition_date : Date the copy was acquired.
-- shelf_location   : Physical location in the library.
-- condition        : Physical condition (New, Good, Damaged).
-- status           : Availability (Available, Borrowed,
--                    Maintenance).
-- purchase_price   : Purchase price of the physical copy.
-- book_id          : Identifier of the associated book.
--
-- Composite Primary Key: (copy_no, book_id)
-- Partial Key: copy_no
-- Foreign Key: book_id -> BOOK(book_id)
--
-- Relationship:
-- BOOK (1) ---- HAS_COPY ---- (N) BOOK_COPY
-- Identifying relationship (weak entity).
-- ============================================================

CREATE TABLE BOOK_COPY (
    copy_no INT NOT NULL,
    acquisition_date DATE NOT NULL,
    shelf_location VARCHAR(30) NOT NULL,
    condition VARCHAR(20) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Available',
    purchase_price DECIMAL(8,2) NOT NULL,
    book_id INT NOT NULL,

    PRIMARY KEY (copy_no, book_id),

    FOREIGN KEY (book_id)
        REFERENCES BOOK(book_id),

    CHECK (copy_no > 0),
    CHECK (purchase_price >= 0),
    CHECK (condition IN ('New', 'Good', 'Damaged')),
    CHECK (status IN ('Available', 'Borrowed', 'Maintenance'))
);


-- ============================================================
-- 3. LIBRARY_MEMBER
-- ============================================================
-- Description:
-- Represents a person registered at the university library.
-- Stores information shared by students and professors.
--
-- LIBRARY_MEMBER is the parent entity in an ISA hierarchy.
-- STUDENT and PROFESSOR are its specialized subentities.
--
-- Attributes:
-- member_id         : Unique library member identifier.
-- university_id     : Unique university identifier.
-- registration_date : Date the member joined the library.
-- membership_status : Active, Suspended, or Expired.
-- borrowing_limit   : Maximum number of simultaneous loans.
-- membership_expiry : Date the membership expires.
--
-- Primary Key: member_id
-- Alternate Key: university_id
--
-- Relationships:
-- LIBRARY_MEMBER (1) ---- (N) LOAN
-- LIBRARY_MEMBER (1) ---- (N) RESERVATION
--
-- ISA Specialization:
-- LIBRARY_MEMBER -> STUDENT
-- LIBRARY_MEMBER -> PROFESSOR
--
-- Intended specialization: Total and Disjoint.
-- ============================================================

CREATE TABLE LIBRARY_MEMBER (
    member_id INT PRIMARY KEY,
    university_id INT NOT NULL UNIQUE,
    registration_date DATE NOT NULL DEFAULT CURRENT_DATE,
    membership_status VARCHAR(20) NOT NULL DEFAULT 'Active',
    borrowing_limit INT NOT NULL DEFAULT 5,
    membership_expiry DATE NOT NULL,

    CHECK (borrowing_limit >= 0),
    CHECK (membership_status IN ('Active', 'Suspended', 'Expired')),
    CHECK (membership_expiry >= registration_date)
);


-- ============================================================
-- 4. STUDENT (ISA LIBRARY_MEMBER)
-- ============================================================
-- Description:
-- Represents a university student registered at the library.
-- Inherits common membership information from LIBRARY_MEMBER.
--
-- Attributes:
-- student_number : Unique student identification number.
-- degree_program : Academic program (Software Engineering,
--                  Mathematics, Physics, etc.).
-- year_of_study  : Current academic year of the student.
-- member_id      : Identifier inherited from LIBRARY_MEMBER.
--
-- Primary Key: member_id
-- Alternate Key: student_number
-- Foreign Key: member_id -> LIBRARY_MEMBER(member_id)
--
-- Relationship:
-- STUDENT ISA LIBRARY_MEMBER
-- ============================================================

CREATE TABLE STUDENT (
    student_number VARCHAR(20) NOT NULL UNIQUE,
    degree_program VARCHAR(100) NOT NULL,
    year_of_study INT NOT NULL,
    member_id INT PRIMARY KEY,

    FOREIGN KEY (member_id)
        REFERENCES LIBRARY_MEMBER(member_id),

    CHECK (year_of_study > 0)
);


-- ============================================================
-- 5. PROFESSOR (ISA LIBRARY_MEMBER)
-- ============================================================
-- Description:
-- Represents a university professor registered at the library.
-- Inherits common membership information from LIBRARY_MEMBER.
--
-- Attributes:
-- employee_number : Unique university employee number.
-- academic_rank   : Academic position (Lecturer, Assistant
--                   Professor, Professor, etc.).
-- department      : University department of the professor.
-- member_id       : Identifier inherited from LIBRARY_MEMBER.
--
-- Primary Key: member_id
-- Alternate Key: employee_number
-- Foreign Key: member_id -> LIBRARY_MEMBER(member_id)
--
-- Relationship:
-- PROFESSOR ISA LIBRARY_MEMBER
-- ============================================================

CREATE TABLE PROFESSOR (
    employee_number VARCHAR(20) NOT NULL UNIQUE,
    academic_rank VARCHAR(50) NOT NULL,
    department VARCHAR(100) NOT NULL,
    member_id INT PRIMARY KEY,

    FOREIGN KEY (member_id)
        REFERENCES LIBRARY_MEMBER(member_id)
);


-- ============================================================
-- 6. RESERVATION
-- ============================================================
-- Description:
-- Represents a reservation made by a library member.
-- Reservations concern a book title, not a specific copy.
--
-- Members can join a waiting queue when a book is unavailable.
--
-- Attributes:
-- reservation_id   : Unique reservation identifier.
-- reservation_date : Date and time of the reservation.
-- expiry_date      : Deadline for collecting the reserved book.
--                    NULL if no deadline has been assigned.
-- status           : Pending, Ready, Cancelled, or Completed.
-- queue_position   : Position in the reservation waiting queue.
-- member_id        : Member who made the reservation.
-- book_id          : Book being reserved.
--
-- Primary Key: reservation_id
-- Foreign Keys:
-- member_id -> LIBRARY_MEMBER(member_id)
-- book_id   -> BOOK(book_id)
--
-- Relationships:
-- LIBRARY_MEMBER (1) ---- (N) RESERVATION
-- BOOK (1) ---- (N) RESERVATION
-- ============================================================

CREATE TABLE RESERVATION (
    reservation_id INT PRIMARY KEY,
    reservation_date TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expiry_date DATE,
    status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    queue_position INT NOT NULL,
    member_id INT NOT NULL,
    book_id INT NOT NULL,

    FOREIGN KEY (member_id)
        REFERENCES LIBRARY_MEMBER(member_id),

    FOREIGN KEY (book_id)
        REFERENCES BOOK(book_id),

    CHECK (queue_position > 0),
    CHECK (status IN ('Pending', 'Ready', 'Cancelled', 'Completed')),
    CHECK (
        expiry_date IS NULL
        OR expiry_date >= reservation_date::DATE
    )
);


-- ============================================================
-- 7. LOAN
-- ============================================================
-- Description:
-- Represents the borrowing of a specific physical book copy
-- by a registered library member.
--
-- A copy can have many loans over time, but only one active
-- loan at a time.
--
-- Attributes:
-- loan_id       : Unique loan identifier.
-- loan_date     : Date the copy was borrowed.
-- due_date      : Expected return date.
-- return_date   : Actual return date.
--                 NULL if the copy has not been returned.
-- renewal_count : Number of times the loan was extended.
-- member_id     : Member who borrowed the copy.
-- copy_no       : Number of the borrowed physical copy.
-- book_id       : Book to which the copy belongs.
--
-- Primary Key: loan_id
-- Foreign Keys:
-- member_id          -> LIBRARY_MEMBER(member_id)
-- (copy_no, book_id)  -> BOOK_COPY(copy_no, book_id)
--
-- Relationships:
-- LIBRARY_MEMBER (1) ---- (N) LOAN
-- BOOK_COPY (1) ---- (N) LOAN
-- LOAN (1) ---- (N) FINE
-- ============================================================

CREATE TABLE LOAN (
    loan_id INT PRIMARY KEY,
    loan_date DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date DATE NOT NULL,
    return_date DATE,
    renewal_count INT NOT NULL DEFAULT 0,
    member_id INT NOT NULL,
    copy_no INT NOT NULL,
    book_id INT NOT NULL,

    FOREIGN KEY (member_id)
        REFERENCES LIBRARY_MEMBER(member_id),

    FOREIGN KEY (copy_no, book_id)
        REFERENCES BOOK_COPY(copy_no, book_id),

    CHECK (renewal_count >= 0),
    CHECK (due_date >= loan_date),
    CHECK (return_date IS NULL OR return_date >= loan_date)
);


-- Prevent two active loans for the same physical copy.
-- An active loan is identified by return_date IS NULL.

CREATE UNIQUE INDEX one_active_loan_per_copy
ON LOAN (copy_no, book_id)
WHERE return_date IS NULL;


-- ============================================================
-- 8. FINE
-- ============================================================
-- Description:
-- Represents a financial penalty associated with a loan.
-- Fines can be issued for late returns, lost books,
-- or damaged physical copies.
--
-- A loan may generate zero, one, or multiple fines.
--
-- Attributes:
-- fine_id        : Unique fine identifier.
-- amount         : Monetary amount of the fine.
-- reason         : Late, Lost, or Damaged.
-- issued_date    : Date the fine was issued.
-- paid_date      : Date the fine was paid.
--                  NULL if unpaid or cancelled.
-- payment_status : Unpaid, Paid, or Cancelled.
-- loan_id        : Loan associated with the fine.
--
-- Primary Key: fine_id
-- Foreign Key: loan_id -> LOAN(loan_id)
--
-- Relationship:
-- LOAN (1) ---- (N) FINE
-- ============================================================

CREATE TABLE FINE (
    fine_id INT PRIMARY KEY,
    amount DECIMAL(8,2) NOT NULL,
    reason VARCHAR(30) NOT NULL,
    issued_date DATE NOT NULL DEFAULT CURRENT_DATE,
    paid_date DATE,
    payment_status VARCHAR(20) NOT NULL DEFAULT 'Unpaid',
    loan_id INT NOT NULL,

    FOREIGN KEY (loan_id)
        REFERENCES LOAN(loan_id),

    CHECK (amount >= 0),
    CHECK (reason IN ('Late', 'Lost', 'Damaged')),
    CHECK (payment_status IN ('Unpaid', 'Paid', 'Cancelled')),
    CHECK (paid_date IS NULL OR paid_date >= issued_date),
    CHECK (
        (payment_status = 'Paid' AND paid_date IS NOT NULL)
        OR
        (payment_status <> 'Paid' AND paid_date IS NULL)
    )
);
