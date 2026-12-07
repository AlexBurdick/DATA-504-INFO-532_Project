# DATA-504-INFO-532_Project
Repository for final project

# CS 432 / [Course #] — Database Systems Project

Oracle PL/SQL implementation of a university course-registration system:
schema, packages, procedures, and triggers for enrolling/dropping graduate
students, finding prerequisites, and auditing changes.

**Author:** Alex Burdick (aburdick3@gmail.com)
**Course:** DATA-504/INFO-532, Fall 2026
**Oracle version tested:** Oracle Database 19c Enterprise Edition 19.14.0.0.0
**Client:** SQL*Plus and Java Swing (via X11 forwarding)

---

## 1. What this project does

Implements the following operations against the `students`, `courses`,
`classes`, `g_enrollments`, `prerequisites`, `score_grade`, and `logs`
tables:

| # | Operation | Where |
|---|---|---|
| 1 | Create the sequence used for log primary keys | `log_seq.sql` |
| 2 | Show every tuple of every table | `school_pkg.show_*` |
| 3 | Show all students enrolled in a given class | `school_pkg.show_class_students` |
| 4 | Find all direct and indirect prerequisites of a course | `school_pkg.get_all_prerequisites` |
| 5 | Enroll a graduate student into a class (with 8 validations) | `school_pkg.enroll_graduate` |
| 6 | Drop a graduate student from a class (with 6 validations) | `school_pkg.drop_graduate` |
| 7 | Delete a student and cascade their enrollments | `school_pkg.delete_student` |
| 8 | Automatic class-size maintenance and audit logging | triggers in `trg_add_drop.sql` |

All data-changing operations are validated and either succeed or raise a
numbered `ORA-20xxx` application error with a human-readable message.

---

## 2. Repository layout

```text
.
├── README.md
├── r.sql                   <- Wrapper script to load all DB objects
├── sql/
│   ├── db_assembly.sql     <- Main SQL loader (calls the files below)
│   ├── schema.sql          <- DDL + seed data for all tables
│   ├── log_seq.sql         <- CREATE SEQUENCE log_seq
│   ├── school_pkg.sql      <- package SPEC (school_pkg)
│   ├── school_pkg_body.sql <- package BODY (school_pkg)
│   └── trg_add_drop.sql    <- triggers for enroll/drop/delete + logging
├── build.sh                <- Shell script to compile and run the Java app
├── SchoolApp.java          <- Swing GUI entry point
└── SchoolService.java      <- JDBC wrapper for PL/SQL procedures

---

## Java Application Architecture

The user interface is built as a Java Swing desktop application, allowing users to interact with the Oracle database without needing to type SQL commands manually. The Java code is split into two files:

*   **`SchoolApp.java`:** This is the front-end. It builds the Swing window, creates the buttons (one for each requirement), prompts the user for input using `JOptionPane`, and prints the results to a scrolling text area. It handles all the UI logic and error popups.
*   **`SchoolService.java`:** This is the data-access layer. It holds the JDBC connection and contains one method for every PL/SQL procedure/function in `school_pkg`. For example, `getStudentsResultSet()` executes the PL/SQL call and returns a `ResultSet` back to `SchoolApp.java`.

### How the GUI connects to the database
When the application starts, it presents a login dialog. Once the user enters their Oracle credentials, a `Connection` is established using `OracleDataSource` and passed to `SchoolService`.