# Stage C – Database Integration and Views

## Table of Contents

1. [Introduction](#1-introduction)
2. [Original Database – University Library Management System](#2-original-database--university-library-management-system)
   - [2.1. Database Entities](#21-database-entities) · [2.2. Original ERD](#22-original-erd) · [2.3. Original DSD](#23-original-dsd)
3. [Received Database – Human Resources Management System](#3-received-database--human-resources-management-system)
   - [3.1. Database Restoration](#31-database-restoration) · [3.2. Database Entities](#32-database-entities) · [3.3. Main Relationships](#33-main-relationships) · [3.4. Main Business Constraints](#34-main-business-constraints) · [3.5. Received Database DSD](#35-received-database-dsd)
4. [Reverse Engineering](#4-reverse-engineering)
   - [4.1. Objective](#41-objective) · [4.2. Algorithm](#42-reverse-engineering-algorithm) · [4.3. Rules](#43-reverse-engineering-rules) · [4.4. Application to the HR Database](#44-application-to-the-hr-database) · [4.5. Limitations](#45-limitations-of-reverse-engineering) · [4.6. HR Database ERD](#46-hr-database-erd)
5. [Database Integration](#5-database-integration)
   - [5.1. Integration Objective](#51-integration-objective)
   - [5.2. Decision 1 – Connecting Professors and Academic Staff](#52-integration-decision-1--connecting-professors-and-academic-staff)
   - [5.3. Decision 2 – Centralizing Department Information](#53-integration-decision-2--centralizing-department-information)
   - [5.4. Decision 3 – Removing the Library Employee Number](#54-integration-decision-3--removing-the-library-employee-number)
   - [5.5. Integration Decisions Summary](#55-integration-decisions-summary) · [5.6. Expected Benefits](#56-expected-benefits)
6. [Integrated Database Design](#6-integrated-database-design)
   - [6.1. Integrated ERD](#61-integrated-erd) · [6.2. Integrated DSD](#62-integrated-dsd)
7. [Integration Implementation](#7-integration-implementation)
   - [7.1. Integrated Database](#71-integrated-database) · [7.2. Integration Scripts](#72-integration-scripts) · [7.3. Integration Steps](#73-integration-steps) · [7.4. Validation](#74-validation) · [7.5. Impact on the Stage B Queries](#75-impact-on-the-stage-b-queries)
8. [Views](#8-views)
   - [8.1. Overview](#81-overview)
   - [8.2. View 1 – library_loan_monitoring](#82-view-1--library_loan_monitoring)
   - [8.3. View 2 – academic_staff_library_activity](#83-view-2--academic_staff_library_activity)
   - [8.4. Views Validation](#84-views-validation)

---

## 1. Introduction

The objective of this stage is to integrate two existing database systems into a single coherent system while preserving their original data, constraints, and functionalities.

The two systems involved in this integration are:

- **University Library Management System** – our original database.
- **College Manpower & HR Management System** – the database received from another project team.

Both systems operate within a university environment. Their integration will allow information to be shared between the library and the Human Resources department, particularly regarding academic staff and university departments.

The integration process consists of the following steps:

| Step | Description | Section |
|---|---|---|
| 1 | Restoring the received database backup | [3.1](#31-database-restoration) |
| 2 | Generating the DSD of the received database | [3.5](#35-received-database-dsd) |
| 3 | Reconstructing its ERD using reverse engineering | [4](#4-reverse-engineering) |
| 4 | Identifying common concepts between the two systems and reconciling their data | [5](#5-database-integration) |
| 5 | Designing an integrated ERD | [6.1](#61-integrated-erd) |
| 6 | Generating the integrated DSD | [6.2](#62-integrated-dsd) |
| 7 | Implementing the integration using SQL commands | [7.1–7.3](#7-integration-implementation) |
| 8 | Validating the integrated database | [7.4–7.5](#74-validation) |
| 9 | Creating database views and associated queries | [8](#8-views) |

---

## 2. Original Database – University Library Management System

Our original database manages the operations of a university library, including books, physical copies, library members, loans, reservations, and financial penalties.

### 2.1. Database Entities

| Entity | Description |
|---|---|
| `Book` | Books available in the university library catalog. |
| `Book_Copy` | Physical copies of books. |
| `Library_Member` | Registered library members. |
| `Student` | Library members who are university students. |
| `Professor` | Library members who are university professors. |
| `Loan` | Records of borrowed book copies. |
| `Reservation` | Book reservations made by library members. |
| `Fine` | Financial penalties associated with loans. |

The database contains a specialization hierarchy in which `Student` and `Professor` inherit from `Library_Member`.

It also contains a weak entity, `Book_Copy`, whose identification depends on the corresponding `Book` entity.

### 2.2. Original ERD

![Original Library ERD](../Stage1/images/ERD.png)

### 2.3. Original DSD

![Original Library DSD](../Stage1/images/DSD.png)

---

## 3. Received Database – Human Resources Management System

The received database manages the academic and administrative employees of a university.

It includes employee information, university departments, attendance records, professional training courses, and employee training history.

### 3.1. Database Restoration

The backup file was downloaded from the other team's GitHub repository and restored into a separate PostgreSQL database named `HR_DB` using pgAdmin.

During the initial restoration, ownership errors occurred because the original PostgreSQL role did not exist on our server.

The database was recreated, and the backup was successfully restored using the option that excludes original object ownership.

This allowed us to preserve the received database structure and data without modifying our original library database.

### 3.2. Database Entities

| Entity | Description | Entity Type |
|---|---|---|
| `Department` | University departments and their budgets. | Strong entity |
| `Employee` | General information about university employees. | Strong entity / Supertype |
| `AcademicStaff` | Academic employees, including professors and researchers. | Subtype |
| `AdministrativeStaff` | Administrative and operational employees. | Subtype |
| `AttendanceRecord` | Daily employee attendance records. | Weak entity |
| `TrainingCourse` | Catalog of professional training courses. | Strong entity |
| `Employee_Training` | History of completed employee training courses. | Associative weak entity |

### 3.3. Main Relationships

The HR database contains the following relationships:

| Entities | Relationship | Cardinality |
|---|---|---|
| Department – Employee | WorksIn | 1:N |
| Employee – AcademicStaff | ISA | Specialization |
| Employee – AdministrativeStaff | ISA | Specialization |
| Employee – AttendanceRecord | HasAttendance | 1:N |
| Employee – Employee_Training | Completes | 1:N |
| TrainingCourse – Employee_Training | ForCourse | 1:N |

The `Employee` entity is the supertype of `AcademicStaff` and `AdministrativeStaff`.

The `AttendanceRecord` entity depends on `Employee` for its identification.

The `Employee_Training` entity represents the many-to-many relationship between employees and training courses while allowing an employee to complete the same course on different dates.

### 3.4. Main Business Constraints

The SQL scripts of the received system define several business constraints, including:

- Department budgets must be non-negative.
- Employee identification numbers must contain nine characters.
- Employees must belong to an existing department.
- Employee salaries must be at least 5,000.
- Employees must be classified as academic or administrative staff.
- Attendance and training completion dates cannot be in the future.
- An employee can have only one attendance record per day.
- Clock-out time cannot be earlier than clock-in time.
- Clock-in time must be between 05:00 and 16:00.

These constraints must be preserved during the integration process, subject to verification against the restored database.

### 3.5. Received Database DSD

The following DSD was generated from the restored PostgreSQL database using the ERD Tool provided by pgAdmin.

It represents the relational structure of the received system, including its tables, attributes, primary keys, and foreign keys.

![HR Database DSD](Images/DSD_image_hr.png)

---

## 4. Reverse Engineering

### 4.1. Objective

Reverse engineering is the process of reconstructing a conceptual database model (ERD) from an existing relational database schema (DSD).

Unlike the traditional database design process, which transforms a conceptual model into a relational schema, reverse engineering follows the opposite direction.

```text
Database Backup
       |
       v
Restored PostgreSQL Database
       |
       v
Relational Schema (DSD)
       |
       v
Reverse Engineering
       |
       v
Conceptual Model (ERD)
```

The objective is to identify the original entities, attributes, relationships, cardinalities, weak entities, and specialization hierarchies.

The process relies on the DSD and the database metadata, since some constraints and business rules cannot be determined from the graphical DSD alone.

### 4.2. Reverse Engineering Algorithm

**Input:**

- Relational database schema (DSD).
- Tables and attributes.
- Primary keys.
- Foreign keys.
- Unique constraints.
- Nullability constraints.
- Additional business constraints.

**Output:**

- Conceptual Entity Relationship Diagram (ERD).

#### Algorithm

```text
ALGORITHM ReverseEngineering(DSD, Metadata)

BEGIN

    Initialize an empty ERD

    FOR each table T in the DSD DO

        Identify the attributes of T
        Identify the primary key of T
        Identify the foreign keys of T
        Identify the constraints of T

        IF the primary key is also a foreign key
           AND the table represents a specialization THEN

            Create a subtype entity
            Identify its supertype
            Create an ISA relationship

        ELSE IF the primary key consists only of
                foreign keys to multiple entities
                AND the table represents an association THEN

            Create a many-to-many relationship

        ELSE IF the primary key contains foreign keys
                to multiple entities and a partial key
                AND the table depends on those entities THEN

            Create an associative weak entity
            Create its identifying relationships
            Identify its partial key

        ELSE IF the primary key contains a foreign key
                and a partial key
                AND the table depends on the referenced entity THEN

            Create a weak entity
            Create an identifying relationship
            Identify its partial key

        ELSE

            Create a strong entity
            Identify its key attributes

        END IF

        Convert non-relational columns into attributes
        Identify mandatory and optional attributes

    END FOR

    FOR each foreign key not yet represented DO

        Create a relationship between the corresponding entities

        IF the foreign key is unique THEN

            Set the maximum number of referencing
            entities per referenced entity to 1

        ELSE

            Set the maximum number of referencing
            entities per referenced entity to N

        END IF

        IF the foreign key is mandatory THEN

            Set the minimum participation of the
            referencing entity to 1

        ELSE

            Set the minimum participation of the
            referencing entity to 0

        END IF

        Set the maximum participation of the
        referencing entity to 1

        Set the minimum participation of the
        referenced entity to 0 unless an additional
        constraint or business rule specifies otherwise

    END FOR

    Identify specialization constraints
    Identify additional business rules

    Document assumptions that cannot be determined
    from the relational schema alone

    Validate the reconstructed ERD against the DSD

    RETURN ERD

END
```

### 4.3. Reverse Engineering Rules

The following rules were used to reconstruct the conceptual model:

| Relational Structure | Conceptual Representation |
|---|---|
| Table with an independent primary key | Strong entity |
| Primary key that is also a foreign key, with specialization semantics | Subtype entity |
| Composite primary key containing an owner's foreign key and a partial key | Weak entity |
| Junction table identified by foreign keys to its participating entities | Many-to-many relationship |
| Dependent table identified by multiple foreign keys and a partial key | Associative weak entity |
| Non-unique foreign key | One-to-many relationship |
| Unique foreign key | One-to-one relationship |
| NOT NULL constraint | Mandatory attribute or participation |
| Nullable column | Optional attribute or participation |
| CHECK constraint | Additional business rule |

These rules provide a systematic approach to reverse engineering. However, some relational structures may have multiple valid conceptual representations. Therefore, business semantics must also be considered.

### 4.4. Application to the HR Database

The reverse engineering rules were applied to the received database as follows:

| Table | Observation | Result |
|---|---|---|
| `Department` | Independent primary key | Strong entity |
| `Employee` | Independent primary key and shared employee attributes | Strong entity and supertype |
| `AcademicStaff` | Primary key is also a foreign key referencing Employee | Subtype of Employee |
| `AdministrativeStaff` | Primary key is also a foreign key referencing Employee | Subtype of Employee |
| `AttendanceRecord` | Composite key containing EmployeeID and RecordID | Weak entity |
| `TrainingCourse` | Independent primary key | Strong entity |
| `Employee_Training` | Composite key containing EmployeeID, CourseID, and CompletionDate | Associative weak entity |

The foreign key `DepartmentID` in the `Employee` table was transformed into the `WorksIn` relationship.

The shared primary and foreign keys in `AcademicStaff` and `AdministrativeStaff` were interpreted as specialization relationships.

The composite primary key of `AttendanceRecord` allowed us to identify `RecordID` as its partial key and `Employee` as its owner entity.

Similarly, `Employee_Training` was represented as an associative weak entity with two identifying relationships and `CompletionDate` as its partial key.

This representation preserves the possibility of an employee completing the same training course multiple times on different dates.

### 4.5. Limitations of Reverse Engineering

Not all conceptual information can be recovered directly from a relational schema.

For example:

- A primary key that is also a foreign key may represent either a specialization or a one-to-one relationship.
- Specialization completeness and disjointness cannot always be determined from primary and foreign keys alone.
- Business constraints such as minimum salaries and valid attendance hours are not necessarily displayed in a graphical DSD.
- Minimum participation on the referenced side of a relationship cannot generally be inferred from a foreign key alone.

Therefore, the database metadata, SQL creation scripts, business descriptions, and original design documentation were consulted.

The original ERD available in the other team's GitHub repository was used as a reference to validate the reconstructed conceptual model.

### 4.6. HR Database ERD

![HR Database ERD](Images/ERD_image_hr.png)

---

## 5. Database Integration

### 5.1. Integration Objective

The objective of the integration is to connect the University Library Management System with the Human Resources Management System while preserving the existing functionality of both systems.

After analyzing the two database models, two main integration opportunities were identified:

1. Connecting library professors with their corresponding academic employee records.
2. Centralizing university department information.

The integration is designed to minimize structural modifications, avoid unnecessary duplication, and preserve existing data.

### 5.2. Integration Decision 1 – Connecting Professors and Academic Staff

In the original library database, the `Professor` entity represents professors registered as library members.

In the HR database, the `AcademicStaff` entity represents academic employees of the university, including professors, lecturers, and researchers.

Although these entities are related, they represent different roles within the university.

Therefore, merging them into a single entity would not be appropriate.

Instead, a new relationship named `CorrespondsTo` will be introduced between `Professor` and `AcademicStaff`.

```text
Library Management System          HR Management System

      Library_Member                     Employee
             |                               |
            ISA                             ISA
           /   \                           /   \
          /     \                         /     \
     Student   Professor          AcademicStaff  AdministrativeStaff
                   |                    |
                   +-- CorrespondsTo ---+
```

#### Relationship Cardinality

The proposed relationship is a one-to-one relationship.

| Entity | Minimum | Maximum |
|---|---:|---:|
| Professor | 1 | 1 |
| AcademicStaff | 0 | 1 |

The proposed business rules are:

- Every professor registered in the library corresponds to one academic employee.
- An academic employee may or may not be registered in the library.
- An academic employee cannot be associated with multiple professor accounts.

The mandatory participation of `Professor` assumes that all library professors belong to the university's academic staff.

#### Validation Against the Existing Data

Before implementing the relationship, the existing data of both systems was analyzed to determine how professors could be matched with academic employees.

| Observation | Library | HR |
|---|---|---|
| Number of records | 5,000 professors | 500 academic employees |
| Identifiers | `member_id` 15001–20000, `employee_number` PR015001–PR020000, `university_id` 115001–120000 | `EmployeeID` 1–1000, `ID_Number` 329000001–329001000 |
| Personal data | None (no names) | First and last names |
| Departments | All professors in `Computer Science` | Only 14 academic employees in `Computer Science` |

This analysis revealed three problems:

1. **Insufficient academic staff.** With 5,000 professors and only 500 academic employees, a one-to-one relationship with `NOT NULL` and `UNIQUE` constraints cannot be satisfied using the existing HR records.
2. **No reliable matching key.** No identifier of one system matches an identifier of the other, and the library stores no personal data. No professor can therefore be reliably identified among the existing employees.
3. **Conflicting departments.** Linking professors to existing employees would change the department of almost every professor.

The two datasets were generated independently. Linking professors to existing employees would therefore mean inventing correspondences.

#### Reconciliation Strategy

Instead of matching professors with existing employees, a new academic employee record (`Employee` + `AcademicStaff`) is created in the HR system for every professor registered in the library, using the professor's library data.

| HR attribute | Value | Source |
|---|---|---|
| `EmployeeID` | 1001–6000 (after the current maximum) | Generated |
| `FirstName`, `LastName` | Fictional names | Generated |
| `ID_Number` | `'4'` + `member_id` on 8 digits (e.g. `400015001`) | Generated |
| `HireDate` | Library registration date | Library |
| `BaseSalary` | 5,000 (HR minimum) | Placeholder |
| `DepartmentID` | 102 – `Computer Science` | Library (`Professor.department`) |
| `EmployeeType` | `Academic` | Library role |
| `ResearchField` | `Computer Science` | Library (`Professor.department`) |
| `TenureStatus` | `Adjunct` | Placeholder |

The generated `ID_Number` range does not overlap the existing range. It is used only once, during the integration, to link each professor to the HR record created for it.

This strategy:

- satisfies the `FOREIGN KEY`, `UNIQUE` and `NOT NULL` constraints;
- creates no arbitrary correspondence between independent records;
- preserves the department of every professor;
- leaves the 500 original academic employees unchanged. They are simply not registered in the library, which the `0..1` cardinality allows.

Generated and placeholder values are not real HR data and can be updated later by the HR department without affecting the relationship.

#### Justification

This relationship will allow the library system to access academic employee information without duplicating it.

Examples of accessible information include:

- First and last names.
- Research fields.
- Tenure status.
- University departments.

It will also allow the HR department to access library-related information concerning its academic employees.

### 5.3. Integration Decision 2 – Centralizing Department Information

In the original library database, the department of a professor is stored as a textual attribute:

```text
Professor
---------
Member_ID
Employee_Number
Academic_Rank
Department
```

In the HR database, university departments are represented by a dedicated entity:

```text
Department
----------
DepartmentID
DepartmentName
Budget
```

Each employee is associated with a department through the `WorksIn` relationship.

After introducing the relationship between `Professor` and `AcademicStaff`, the department of a professor can be retrieved through the following path:

```text
Professor
    |
    | CorrespondsTo
    v
AcademicStaff
    |
    | ISA
    v
Employee
    |
    | WorksIn
    v
Department
```

Therefore, introducing an additional direct relationship between `Professor` and `Department` is unnecessary.

The HR database will become the authoritative source for university department information.

The redundant `Department` attribute in the `Professor` entity is removed after the existing department information has been validated and reconciled.

Since the HR record of each professor is created in the department stored in `Professor.department`, the HR path returns the same department for every professor. The integration script verifies this before dropping the column, so no information is lost.

None of the Stage B queries uses `Professor.department`. They only join `Professor` on `member_id` to determine the member type, so no query needs to be adapted.

#### Justification

Centralizing department information provides several advantages:

- Reduction of data redundancy.
- Improved data consistency.
- Prevention of conflicting department information.
- Simplified department updates.
- Improved integration between the two systems.

### 5.4. Integration Decision 3 – Removing the Library Employee Number

The `Professor` entity also contains an `Employee_Number` attribute (e.g. `PR015001`), which identified the professor as a university employee.

After the integration, this role is fulfilled by the new `hr_employee_id` attribute, which references the professor's employee record in the HR system. Keeping both attributes would give the same person two different employee identifiers (e.g. `PR015001` and `1001`).

Therefore, the `Employee_Number` attribute is removed. The `hr_employee_id` attribute, which is `NOT NULL` and `UNIQUE`, becomes the alternate key of `Professor`.

None of the Stage B queries uses this attribute, and no foreign key references it.

After the integration, the `Professor` table contains:

| Attribute | Constraints |
|---|---|
| `member_id` | Primary key, foreign key to `Library_Member` |
| `academic_rank` | `NOT NULL` |
| `hr_employee_id` | `NOT NULL`, `UNIQUE`, foreign key to `AcademicStaff(EmployeeID)` |

### 5.5. Integration Decisions Summary

| Decision | Justification |
|---|---|
| Preserve all 15 existing tables | Maintain the original functionality of both systems. |
| Preserve both ISA hierarchies | Library membership and university employment represent different roles. |
| Introduce a relationship between Professor and AcademicStaff | Connect academic employees with their library accounts. |
| Use a one-to-one relationship | Prevent multiple professor accounts from referencing the same academic employee. |
| Centralize department information in the HR system | Avoid redundant and inconsistent department information. |
| Remove the redundant Professor.Department attribute after validation | Improve data consistency and reduce duplication. |
| Create an HR academic record for each library professor | No reliable match exists between the two independently generated datasets. |
| Remove the redundant Professor.Employee_Number attribute | The professor's employee identity is provided by `hr_employee_id`. |
| Preserve existing primary keys | Minimize the impact on existing relationships and queries. |
| Preserve existing constraints | Maintain data integrity and business rules. |
| Modify existing tables rather than recreate them | Comply with the project requirements and preserve existing data. |

### 5.6. Expected Benefits

The integrated database will allow new operations involving both departments, such as:

- Retrieving academic information about professors registered in the library.
- Identifying academic employees who use the library.
- Analyzing library loans by university department.
- Analyzing library usage according to research fields.
- Retrieving employee information together with library activity.

These capabilities will also provide a foundation for the database views required in this stage.

---

## 6. Integrated Database Design

### 6.1. Integrated ERD

The integrated ERD combines the conceptual models of the Library and HR systems while incorporating the integration decisions described above.

![Integrated ERD](Images/ERD_Integrated.png)

### 6.2. Integrated DSD

The integrated DSD represents the relational schema derived from the integrated ERD.

The existing database tables will be modified to implement this schema without recreating the entire database.

![Integrated DSD](Images/DSD_Integrated.png)

---

## 7. Integration Implementation

### 7.1. Integrated Database

The backups of both systems were restored into a new PostgreSQL database named `Integrated`, which contains the 15 tables and their original data. The original databases (`Elone` for the library and `HR_DB` for the HR system) were preserved.

Before the integration, the contents of `Integrated` were checked against the original databases:

- the 15 tables are present, with the same number of records as in the original databases;
- the primary keys, foreign keys, `CHECK` and `UNIQUE` constraints and indexes of both systems are present.

During this verification, we found that the three Stage B constraints (`chk_loan_max_renewals`, `chk_loan_max_duration` and `chk_member_borrowing_limit_range`) were missing from both `Integrated` and `Elone`. After checking that the existing data complied with them, they were added to both databases using the commands of `Stage2/Constraints.sql`.

### 7.2. Integration Scripts

The integration is implemented by two SQL scripts, executed in the following order on the `Integrated` database:

| Order | Script | Purpose |
|---|---|---|
| 1 | [`Insert_Professors_HR.sql`](Insert_Professors_HR.sql) | Creates an `Employee` and an `AcademicStaff` record for each library professor. |
| 2 | [`Integrate.sql`](Integrate.sql) | Creates the relationship, removes the redundant attributes and validates the integration. |

No table is dropped or recreated, and no existing record is deleted. The existing tables are modified with `ALTER TABLE`, `UPDATE` and `INSERT INTO` statements.

### 7.3. Integration Steps

**`Insert_Professors_HR.sql`** (one transaction):

1. `INSERT INTO Employee`: one academic employee per professor, using the values described in section 5.2.
2. `INSERT INTO AcademicStaff`: the corresponding subtype records.

**`Integrate.sql`** (one transaction):

1. Add the `hr_employee_id` column to `Professor`, without the `NOT NULL` constraint, since the existing rows have no value yet.
2. Fill `hr_employee_id` with the identifier of the HR record created for each professor.
3. Add the `FOREIGN KEY`, `UNIQUE` and `NOT NULL` constraints. PostgreSQL checks every existing row when adding them: a missing link, a duplicate or an invalid reference makes the transaction fail.
4. Verify that the HR department of every professor equals its library department.
5. Drop `Professor.department`.
6. Drop `Professor.employee_number`.

Each script runs in a single transaction. If any statement fails, no change is saved.

The foreign key uses `ON DELETE RESTRICT`: an academic employee who is still registered as a library professor cannot be deleted. This prevents a deletion in the HR system from cascading to the library data.

### 7.4. Validation

The validation queries at the end of `Integrate.sql` check:

| Check | Expected result |
|---|---|
| Presence of the 15 original tables | 15 tables |
| Preservation of the data of both systems | Same number of records as before the integration, plus 5,000 `Employee` and 5,000 `AcademicStaff` records |
| Validity of the foreign key | No professor references a missing academic employee |
| Uniqueness of the association | No academic employee is linked to several professors |
| Consistency of department information | All 5,000 professors reach the `Computer Science` department through the HR path |
| Stage B queries | The member type classification is unchanged (15,000 students, 5,000 professors) |

### 7.5. Impact on the Stage B Queries

The Stage B queries use the `Professor` table only through:

```sql
LEFT JOIN professor AS p
    ON p.member_id = lm.member_id
```

Since `member_id` is unchanged, all Stage B queries work without modification.

A query that needs the department of a professor must now follow the HR path:

```sql
SELECT p.member_id, e.firstname, e.lastname, d.departmentname
FROM professor     AS p
JOIN academicstaff AS a ON a.employeeid   = p.hr_employee_id
JOIN employee      AS e ON e.employeeid   = a.employeeid
JOIN department    AS d ON d.departmentid = e.departmentid;
```
---

## 8. Views

### 8.1. Overview

Two views were created, one for each department. Each view combines data from both integrated systems through the integration relationship `professor.hr_employee_id → academicstaff.employeeid`.

| View | Point of view | One row represents |
|---|---|---|
| `library_loan_monitoring` | Library department | One loan made by a professor |
| `academic_staff_library_activity` | Human Resources department | One academic employee |

Both views are regular (non-materialized) views: they store no data, and their content is computed from the current state of the tables each time they are queried.

The views and their queries are available in [`Views.sql`](Views.sql). Each query reads its view directly, not the original tables.

---

### 8.2. View 1 – `library_loan_monitoring`

#### Description

This view lists every loan made by a professor, together with the professor's HR information (name, department, research field), the borrowed book, and the current status of the loan.

#### Business Need

The library needs to follow the loans made by professors, detect late returns, and analyze the use of its resources by university department.

Before the integration, the library could not know the name, department, or research field of a professor. These attributes are now provided by the HR system through the `CorrespondsTo` relationship.

#### Tables Used

| Table | System | Role in the view |
|---|---|---|
| `Loan` | Library | One row per loan |
| `Book_Copy` | Library | Copy borrowed, joined on its composite key `(copy_no, book_id)` |
| `Book` | Library | Book title |
| `Professor` | Library | Restricts the view to professors' loans; provides `academic_rank` |
| `AcademicStaff` | HR | Research field, reached through `hr_employee_id` |
| `Employee` | HR | Professor's name |
| `Department` | HR | Department name |

#### Joins and Computed Columns

- `Loan` is joined with `Book_Copy` on **both** columns of its composite primary key (`copy_no`, `book_id`), since a copy number alone does not identify a copy.
- The `INNER JOIN` with `Professor` keeps only the loans made by professors.
- `loan_status` is computed with `CASE WHEN`:
  - `Returned`: `return_date` is not `NULL`;
  - `Overdue`: not returned and `due_date` is earlier than the current date;
  - `Active`: not returned and the due date has not passed.
- `days_overdue` is `CURRENT_DATE - due_date` for overdue loans and `0` for all other loans.

#### SQL Code

```sql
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
```

#### Preview

```sql
SELECT *
FROM library_loan_monitoring
LIMIT 10;
```

> **Screenshot:** result of `SELECT * FROM library_loan_monitoring LIMIT 10;` *(to be added)*

#### Query 1 – Overdue Professor Loans

**Objective:** list the professors' loans that are currently overdue, from the most to the least late.

**Business interest:** the library can contact first the professors whose returns are the most overdue, and recover its books.

```sql
SELECT
    professor_name,
    department_name,
    book_title,
    due_date,
    days_overdue
FROM library_loan_monitoring
WHERE loan_status = 'Overdue'
ORDER BY days_overdue DESC, professor_name;
```

> **Screenshot:** result of Query 1 *(to be added)*

**Note:** with the current data, this query returns no rows. All loans in the database have a return date, so no loan is overdue. The query is correct and will return results as soon as an unreturned loan passes its due date. The data was not modified to produce results.

#### Query 2 – Library Loans by Department

**Objective:** count the loans made by the professors of each university department.

**Business interest:** identify which departments use the library most, for example to adapt book acquisitions to their needs.

```sql
SELECT
    department_name,
    COUNT(*) AS total_loans
FROM library_loan_monitoring
GROUP BY department_name
ORDER BY total_loans DESC, department_name;
```

Since each row of the view represents one loan, `COUNT(*)` per department gives the number of loans.

> **Screenshot:** result of Query 2 *(to be added)*

**Note:** with the current data, all library professors belong to the `Computer Science` department, so this query returns a single row.

---

### 8.3. View 2 – `academic_staff_library_activity`

#### Description

This view lists every academic employee of the university, whether or not they are registered in the library, together with a summary of their library activity.

#### Business Need

The Human Resources department needs to analyze how its academic staff uses the library resources, including employees who are not registered in the library and employees who never borrowed a book.

Before the integration, HR had no access to library data. The integration relationship now connects each academic employee to their library account, if they have one.

#### Tables Used

| Table | System | Role in the view |
|---|---|---|
| `Employee` | HR | Employee identity |
| `AcademicStaff` | HR | Restricts the view to academic employees; research field and tenure status |
| `Department` | HR | Department name |
| `Professor` | Library | Library account of the employee, if any |
| `Loan` | Library | Loans of the employee |

#### Joins and Aggregations

- `Employee` is joined with `AcademicStaff` using an `INNER JOIN`, so only academic employees are kept.
- `AcademicStaff` is joined with `Professor` using a `LEFT JOIN`. Employees without a library account are kept, with `NULL` professor columns.
- `Professor` is joined with `Loan` using a `LEFT JOIN`. Library members without any loan are kept, with `NULL` loan columns.
- The `LEFT JOIN` with `Loan` produces one row per loan. `GROUP BY` brings the result back to **one row per employee**.
- `total_loans` uses `COUNT(l.loan_id)`, which counts only non-`NULL` values. The `NULL` row produced by the `LEFT JOIN` for an employee without loans is therefore not counted, and the employee gets `total_loans = 0`. `COUNT(*)` would wrongly return `1`.
- `active_loans` uses `COUNT(l.loan_id) FILTER (WHERE l.return_date IS NULL)` to count unreturned loans, whether overdue or not.
- `is_library_member` is the boolean expression `p.member_id IS NOT NULL`.
- Since `hr_employee_id` is `UNIQUE`, an employee matches at most one professor account, so the join cannot duplicate employees.

#### SQL Code

```sql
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
```

#### Preview

```sql
SELECT *
FROM academic_staff_library_activity
LIMIT 10;
```

> **Screenshot:** result of `SELECT * FROM academic_staff_library_activity LIMIT 10;` *(to be added)*

#### Query 1 – Academic Staff Without Library Membership

**Objective:** identify the academic employees who are not registered in the library.

**Business interest:** HR and the library can invite these employees to register, so that the whole academic staff has access to the library resources.

```sql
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
```

> **Screenshot:** result of Query 1 *(to be added)*

#### Query 2 – Average Library Usage by Department

**Objective:** for each department, display the number of academic employees, the total number of loans, and the average number of loans per academic employee.

**Business interest:** compare library usage between departments, taking into account the size of each department.

```sql
SELECT
    department_name,
    COUNT(*)                   AS academic_employees,
    SUM(total_loans)           AS total_loans,
    ROUND(AVG(total_loans), 2) AS average_loans_per_employee
FROM academic_staff_library_activity
GROUP BY department_name
ORDER BY average_loans_per_employee DESC, department_name;
```

Every academic employee is a row of the view, including those with `total_loans = 0` (never borrowed or not registered). They are therefore counted by `COUNT(*)` and included in the average.

> **Screenshot:** result of Query 2 *(to be added)*

---

### 8.4. Views Validation

The views and queries were tested inside a transaction that was rolled back. The following checks were performed:

| Check | Result |
|---|---|
| Creation of both views | Successful |
| `library_loan_monitoring`: one row per professor loan, no duplicate | Number of rows = number of distinct `loan_id` = number of professors' loans |
| `academic_staff_library_activity`: one row per academic employee, no duplicate | Number of rows = number of distinct `employee_id` = number of `AcademicStaff` rows |
| Employees without loans | Present, with `total_loans = 0` |
| Employees without a library account | Present, with `is_library_member = false` and no loans |
| Consistency between the two views | Sum of `total_loans` in View 2 = number of rows in View 1 |
| The four queries | Read the views directly; Query 1 of View 1 returns no rows (see note above) |
