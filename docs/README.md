
# DATA-504-INFO-532_Project

## Database Systems Final Project

University course registration system using Oracle PL/SQL, Java,
JDBC, HTML, CSS, and JavaScript. The project provides a web-based
interface for managing students, courses, classes, graduate student
enrollments, and system logs.

**Authors:** Alex Burdick, Helena Danzi, Ryan Hartnett

**Course:** DATA-504 / INFO-532, Fall 2026

**Oracle version tested:** Oracle Database 19c Enterprise Edition 19.14.0.0.0

**Client:** SQL*Plus

---

## 1. What this project does

The project implements operations across eight database tables:
students, courses, classes, course_credit, g_enrollments,
prerequisites, score_grade, and logs.

| # | Operation | Implementation |
|---|---|---|
| 1 | Generate log primary keys | log_seq.sql |
| 2 | Display records from all eight tables | school_pkg.show_* |
| 3 | Show students enrolled in a class | school_pkg.show_class_students |
| 4 | Find direct and indirect course prerequisites | school_pkg.get_all_prerequisites |
| 5 | Enroll a graduate student | school_pkg.enroll_graduate |
| 6 | Drop a graduate student | school_pkg.drop_graduate |
| 7 | Delete a student | school_pkg.delete_student |
| 8 | Automatic class-size maintenance and logging | trg_add_drop.sql |

### Web Interface

The web interface provides the following functionality:

- Students: View, add, and delete students.
- Courses: View, add, and delete courses, retrieve prerequisites,
  and view course credits.
- Classes: View, add, and delete classes and view enrolled students.
- Enrollment: Enroll and drop students, view enrollments,
  check enrollment status, and view score grades.
- Logs: View recorded database operations.

Existing database constraints and triggers are enforced.
Database errors are displayed directly on the webpage.

---

## 2. File Responsibilities

| File | Description |
|---|---|
| README.md | Project documentation and execution instructions |
| r.sql | Wrapper script for database setup |
| sql/db_assembly.sql | Loads database objects in the correct order |
| sql/schema.sql | Creates and populates the eight database tables |
| sql/log_seq.sql | Creates the log sequence |
| sql/school_pkg.sql | PL/SQL package specification |
| sql/school_pkg_body.sql | PL/SQL package implementation |
| sql/trg_add_drop.sql | Database triggers for enrollment, deletion, and logging |
| WebServer.java | Java web server and JDBC database connection |
| index.html | Webpage structure and navigation |
| style.css | Webpage appearance and formatting |
| script.js | User input, forms, server requests, and results |

---

## 3. Prerequisites

- Oracle Database 11g R2 or later (tested on 19c).
- An Oracle schema user with the required database privileges.
- SQL*Plus.
- Java JDK 11 or later.
- Oracle JDBC driver (ojdbc8.jar).
- SSH client, such as PuTTY.
- Local terminal with SSH port forwarding capabilities.
- Web browser.

---

## 4. Setup and Run

The project folder must be located on the user's SUNY Binghamton
U: drive.

WebServer.java, index.html, style.css, and script.js must all be
located inside the project folder.

### Step 1: Load the Database

Connect to Harvey using PuTTY and open SQL*Plus:

    sqlplus YOUR_USERNAME@ACAD111

Enter your Oracle password.

Run the database wrapper script:

    @r.sql

This script creates the database tables, inserts starting records,
and loads the sequence, package, and triggers.

WARNING: This script drops existing project tables. Only run it
during initial setup or when intentionally resetting the database.

### Step 2: Compile and Run the Web Server

Exit SQL*Plus and navigate to the project folder:

    cd ~/DATA-504-INFO-532_Project

Compile and run the Java web server:

    javac -cp .:/usr/lib/oracle/18.3/client64/lib/ojdbc8.jar WebServer.java && java -cp .:/usr/lib/oracle/18.3/client64/lib/ojdbc8.jar WebServer

Enter your Oracle username and password.

The terminal should display:

    Connected to Oracle successfully.
    Web server running on port 8080.

Keep this terminal running.

### Step 3: Establish SSH Port Forwarding

Open a separate local terminal, such as the VS Code terminal.

Run:

    ssh -N -L 8081:127.0.0.1:8080 YOUR_USERNAME@harveyv.binghamton.edu

Replace YOUR_USERNAME with your Harvey username.

Enter your Harvey password and keep the terminal running.

### Step 4: Open the Webpage

Open the following address in a web browser:

    http://localhost:8081

The navigation menu provides access to student management,
course management, class management, enrollment management,
and system logs.

Both terminals must remain running while using the webpage.

### Step 5: Close the Application

Close the webpage and press Ctrl+C in both terminals to stop
the Java web server and SSH tunnel.

The web server is intended for temporary use in the course
environment and should not be left running unattended.

---

## 5. Testing

The web interface was tested using temporary student, course,
and class records.

Testing included:

- Displaying all eight database tables.
- Adding and deleting students, courses, and classes.
- Enrolling and dropping graduate students.
- Retrieving course prerequisites.
- Viewing students enrolled in a class.
- Checking individual student enrollment status.
- Verifying class-size updates and system logs.
- Displaying errors when registration constraints are violated.

Screenshots demonstrating the functionality are included
in the team report.

---

## 6. Tools and Resources

ChatGPT was used to assist with developing, debugging,
simplifying, and documenting the web-based interface.
The generated code was reviewed and tested against the
project's Oracle database.
