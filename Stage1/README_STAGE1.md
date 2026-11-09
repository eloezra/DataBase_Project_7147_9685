# Database Project – Stage 1

## Cover Page

| | |
|---|---|
| **Submitted by** | Elone EZRA 2379685 <br> Lior Benayoun 2367147 |
| **System** | University Management System |
| **Selected unit** | Library System – management of the book catalog, physical copies, members, loans, reservations and fines |

---

## Table of Contents

1. [Introduction](#introduction)
2. [System Screens (AI Studio)](#system-screens-ai-studio)
3. [ERD Diagram](#erd-diagram)
4. [DSD Diagram](#dsd-diagram)
5. [Design Decisions](#design-decisions)
6. [Data Insertion Methods](#data-insertion-methods)
7. [Backup and Restore](#backup-and-restore)
8. [Folder Structure](#folder-structure)

---

## Introduction

The system manages the day-to-day operations of a university library. It stores information about:

- **Books (BOOK)** – titles in the catalog: ISBN, title, author, publisher, publication year, edition, language and category.
- **Physical copies (BOOK_COPY)** – each book has several copies, each with its own shelf location, physical condition (New / Good / Damaged), availability status (Available / Borrowed / Maintenance), acquisition date and purchase price.
- **Library members (LIBRARY_MEMBER)** – every person registered at the library, with a university ID, membership status, expiry date and borrowing limit.
  - **Students (STUDENT)** – student number, degree program and year of study.
  - **Professors (PROFESSOR)** – employee number, academic rank and department.
- **Loans (LOAN)** – the borrowing of a specific physical copy by a member, with loan date, due date, actual return date and number of renewals.
- **Reservations (RESERVATION)** – a reservation of a book title (not a specific copy) with a waiting queue, a status (Pending / Ready / Cancelled / Completed) and a queue position.
- **Fines (FINE)** – a penalty linked to a loan (Late, Lost or Damaged), with amount, payment status and payment date.

**Main functionality:**

- Managing the book catalog and the physical copies of each book.
- Registering and managing library members (students and professors) and their borrowing limits.
- Lending and returning copies, renewing loans, and tracking active and overdue loans.
- Reserving unavailable books and managing the waiting queue.
- Issuing fines and tracking their payment.

The goal of the system is to give librarians a single place for all the information they need, and to enforce the library's rules at the database level (for example, a copy cannot be on loan twice at the same time).

---

## System Screens (AI Studio)

Website link: **[_https://ai.studio/apps/06c0984a-8a93-4cb3-b881-64f1e5079bd8_](#)**

<!-- Add the screenshots here -->
![Screen 1](images/screen1.png)
![Screen 2](images/screen2.png)
![Screen 3](images/screen3.png)

---

## ERD Diagram

![ERD](images/erd.png)

Source file: [Library_diagram_ERD.erdplus](Diagram/Library_diagram_ERD.erdplus)

**Entities and relationships:**

| Relationship | Type |
|---|---|
| BOOK – HAS_COPY – BOOK_COPY | 1:N, identifying relationship (BOOK_COPY is a weak entity) |
| LIBRARY_MEMBER → STUDENT / PROFESSOR | ISA (total and disjoint specialization) |
| LIBRARY_MEMBER – LOAN | 1:N |
| BOOK_COPY – LOAN | 1:N |
| LIBRARY_MEMBER – RESERVATION | 1:N |
| BOOK – RESERVATION | 1:N |
| LOAN – FINE | 1:N |

---

## DSD Diagram

![DSD](images/dsd.png)

Source file: [Library_diagram-Relational Schema.erdplus](Diagram/Library_diagram-Relational%20Schema.erdplus)

| Table | Primary key | Foreign keys | Alternate key |
|---|---|---|---|
| BOOK | book_id | – | isbn |
| BOOK_COPY | (copy_no, book_id) | book_id → BOOK | – |
| LIBRARY_MEMBER | member_id | – | university_id |
| STUDENT | member_id | member_id → LIBRARY_MEMBER | student_number |
| PROFESSOR | member_id | member_id → LIBRARY_MEMBER | employee_number |
| RESERVATION | reservation_id | member_id → LIBRARY_MEMBER, book_id → BOOK | – |
| LOAN | loan_id | member_id → LIBRARY_MEMBER, (copy_no, book_id) → BOOK_COPY | – |
| FINE | fine_id | loan_id → LOAN | – |

Table creation script: [01-create_table.sql](init-db/01-create_table.sql)

---

## Design Decisions

1. **Separating a book from its copies (BOOK / BOOK_COPY).** Title-level details (ISBN, author, publisher) are shared by all copies, so they are stored once in BOOK. Condition, location and availability belong to the physical copy, so they are stored in BOOK_COPY. This avoids data duplication.

2. **BOOK_COPY as a weak entity.** A copy number (copy_no) only identifies a copy within a given book ("copy #3 of book X"), so the primary key is the composite key (copy_no, book_id).

3. **ISA hierarchy for LIBRARY_MEMBER.** Students and professors share common attributes (membership status, borrowing limit, expiry) and have specific ones (degree program vs. academic rank). We implemented a supertype table plus one table per subtype, where the subtype's primary key is also a foreign key to the supertype. Loans and reservations are linked to LIBRARY_MEMBER, so they work the same way for both kinds of members.

4. **Reservations on a title, not a copy.** A reader wants a book, not a particular copy. RESERVATION is therefore linked to BOOK, and queue_position manages the waiting queue.

5. **Loans on a physical copy.** LOAN is linked to a specific copy through the composite foreign key (copy_no, book_id), so we know exactly which copy is held by whom.

6. **One active loan per copy.** The partial unique index `one_active_loan_per_copy` on (copy_no, book_id) `WHERE return_date IS NULL` prevents two open loans of the same copy, while still keeping the full loan history.

7. **Fines linked to loans.** Every fine comes from a loan (late return, lost or damaged copy), so FINE references LOAN. The member and the copy can be reached through the loan without duplicating that information.

8. **CHECK constraints instead of lookup tables.** Status values (copy condition, membership status, reservation status, fine reason, payment status) are short, fixed lists, so they are enforced with `CHECK (... IN (...))`.

9. **Integrity constraints on dates and amounts.** For example `due_date >= loan_date`, `return_date >= loan_date`, `membership_expiry >= registration_date`, non-negative amounts and prices, and for fines: `paid_date` is set if and only if `payment_status = 'Paid'`.

10. **Default values.** `CURRENT_DATE` for loan, registration and fine issue dates, `'Available'` for a new copy, `'Pending'` for a new reservation and `'Unpaid'` for a new fine, to simplify insertion.

11. **Meaningful NULLs.** `return_date IS NULL` means the loan is active, `paid_date IS NULL` means the fine has not been paid, and `expiry_date IS NULL` on a reservation means no pickup deadline has been set yet.

---

## Data Insertion Methods

Row counts after loading:

| Table | Rows | Method |
|---|---|---|
| BOOK | 500 | Method 1 – SQL INSERT statements |
| LIBRARY_MEMBER | 20,000 | Method 2 – Python script |
| STUDENT | 15,000 | Method 2 – Python script |
| PROFESSOR | 5,000 | Method 2 – Python script |
| BOOK_COPY | 20,000 (40 per book) | Method 2 – Python script |
| LOAN | 5,000 | Method 2 – Python script |
| FINE | 500 | Generated INSERT file |
| RESERVATION | 1,000 | Method 3 – CSV import |

The files in [init-db](init-db/) are loaded automatically by Docker (`/docker-entrypoint-initdb.d`) in numeric order.

### Method 1 – SQL INSERT statements

File: [02-insertTables.sql](init-db/02-insertTables.sql) – 500 `INSERT INTO book ...` statements inside a single transaction (`BEGIN` / `COMMIT`).



### Method 2 – Data generation with Python

File: [generate_data.py](init-db/Programming/generate_data.py) – the script generates SQL files containing INSERT statements:

- [03-generatedData.sql](init-db/03-generatedData.sql) – 20,000 members (15,000 students and 5,000 professors) and 20,000 physical copies.
- [04-generatedLoans.sql](init-db/04-generatedLoans.sql) – 5,000 loans.

The script uses `random.seed(42)` so the output is identical on every run, and it preserves data integrity: every loan references an existing member and copy, and no copy has two active loans.



### Method 3 – Import from a CSV file

Data file: [reservations.csv](init-db/Import_file/reservations.csv) (1,000 reservations).
Import script: [06-import-reservations.sql](init-db/06-import-reservations.sql)

```sql
COPY reservation
FROM '/docker-entrypoint-initdb.d/Import_file/reservations.csv'
WITH (FORMAT csv, HEADER true);
```


---

## Backup and Restore

The backup files are in [Backups](Backups/):

- [backup.sql](Backups/backup.sql) – plain SQL backup (`pg_dump`).
- [backup_2026-11-09.backup](Backups/library_backup_10-11-2026.backup) – custom-format backup, restored with `pg_restore`.

### Backup

![Backup](images/methode_1_backup.png) 
![](images/methode_2_backup.png)

### Restore

![Restore](images/restore1.png)
![Restore](images/restore2.png)


---

## Folder Structure

```
Stage1/
├── Backups/                 # backup files
├── Diagram/                 # ERD and DSD diagrams (ERDPlus)
├── init-db/
│   ├── 01-create_table.sql  # table creation
│   ├── 02-insertTables.sql  # Method 1 – INSERT
│   ├── 03-generatedData.sql # Method 2 - Python
│   ├── 04-generatedLoans.sql
│   ├── 05-generatedFines.sql
│   ├── 06-import-reservations.sql  # Method CSV
│   ├── Import_file/reservations.csv
│   └── Programming/generate_data.py
├── quey/
│   ├── 02-selectALL.sql     # select all tables
│   └── dropTables.sql       # drop all tables
└── README_STAGE1.md
```
