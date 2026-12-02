CREATE OR REPLACE PACKAGE school_pkg AS

    -- Strongly-typed ref cursor used as the return type of every show_* function.
    -- (SYS_REFCURSOR is the built-in equivalent; this alias just names it.)
    TYPE ref_cursor IS REF CURSOR;

    -- ============================================================
    -- Task 2: display every tuple of every table
    -- Each function opens a cursor over "SELECT * FROM <table>" and
    -- returns it, so the caller (Java) can read the rows generically.
    -- ============================================================
    FUNCTION show_students        RETURN ref_cursor;
    FUNCTION show_courses         RETURN ref_cursor;
    FUNCTION show_course_credit   RETURN ref_cursor;
    FUNCTION show_classes         RETURN ref_cursor;
    FUNCTION show_g_enrollments   RETURN ref_cursor;
    FUNCTION show_score_grade     RETURN ref_cursor;
    FUNCTION show_prerequisites   RETURN ref_cursor;
    FUNCTION show_logs            RETURN ref_cursor;

    -- Lists all tables owned by the current schema (USER_TABLES).
    FUNCTION get_table_names      RETURN ref_cursor;

    -- Task 3: list every student enrolled in a given class.
    -- p_classid matches classes.classid (CHAR(5)); VARCHAR2 avoids %TYPE
    -- on a '#'-free but still column-anchored parameter.
    FUNCTION show_class_students (
        p_classid IN VARCHAR2
    ) RETURN ref_cursor;

    -- Task 4: return every direct AND indirect prerequisite of a course.
    -- The result is a cursor (OUT parameter) of (dept_code, course#) pairs.
    PROCEDURE get_all_prerequisites (
        p_dept_code IN  VARCHAR2,
        p_course    IN  NUMBER,
        p_result    OUT SYS_REFCURSOR
    );

    -- Task 5: enroll a graduate student in a class.
    -- Raises ORA-20011..-20018 on invalid input / rule violations.
    PROCEDURE enroll_graduate (
        p_B#      IN VARCHAR2,  -- students.B# is CHAR(9)
        p_classid IN VARCHAR2   -- classes.classid is CHAR(5)
    );

    -- Task 6: drop a graduate student from a class in the current semester.
    -- Raises ORA-20021..-20026 on invalid input / rule violations.
    PROCEDURE drop_graduate (
        p_B#      IN VARCHAR2,  -- students.B# is CHAR(9)
        p_classid IN VARCHAR2   -- classes.classid is CHAR(5)
    );

    -- Task 7: delete a student; the BEFORE DELETE trigger on students
    -- cascades to g_enrollments and writes a log row.
    PROCEDURE delete_student (
        p_B#      IN VARCHAR2   -- students.B# is CHAR(9)
    );

END school_pkg;
/
SHOW ERRORS;