CREATE OR REPLACE PACKAGE BODY school_pkg AS

    ------------------------------------------------------------------
    -- 2. Show tuples for every table
    ------------------------------------------------------------------

    -- Open a cursor over the whole students table and return it.
    -- The caller (Java) formats the columns; the function itself does no I/O.
    FUNCTION show_students RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM students;
        RETURN rc;
    END show_students;

    -- Same pattern for courses.
    FUNCTION show_courses RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM courses;
        RETURN rc;
    END show_courses;

    -- Same pattern for course_credit.
    FUNCTION show_course_credit RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM course_credit;
        RETURN rc;
    END show_course_credit;

    -- Same pattern for classes. Note: the column "limit" is a reserved word,
    -- so it must be quoted as "LIMIT" in SQL (the SELECT * hides this from us).
    FUNCTION show_classes RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM classes;
        RETURN rc;
    END show_classes;

    -- Same pattern for g_enrollments.
    FUNCTION show_g_enrollments RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM g_enrollments;
        RETURN rc;
    END show_g_enrollments;

    -- Same pattern for score_grade.
    FUNCTION show_score_grade RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM score_grade;
        RETURN rc;
    END show_score_grade;

    -- Same pattern for prerequisites.
    FUNCTION show_prerequisites RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM prerequisites;
        RETURN rc;
    END show_prerequisites;

    -- Same pattern for logs.
    FUNCTION show_logs RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR SELECT * FROM logs;
        RETURN rc;
    END show_logs;

    -- USER_TABLES is a data-dictionary view listing only the tables owned by
    -- the current schema user (i.e., the ones created by schema.sql).
    -- ALL_TABLES would include granted tables from other schemas; DBA_TABLES
    -- would need DBA privileges.
    FUNCTION get_table_names RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR
            SELECT table_name
            FROM user_tables
            ORDER BY table_name;
        RETURN rc;
    END get_table_names;

    ------------------------------------------------------------------
    -- 3. Show all students in a class
    ------------------------------------------------------------------
    -- Join students to g_enrollments on B# and filter by the requested
    -- classid. Only students actually enrolled in that class are returned.
    FUNCTION show_class_students (
        p_classid IN VARCHAR2   -- classes.classid is CHAR(5)
    ) RETURN ref_cursor AS
        rc ref_cursor;
    BEGIN
        OPEN rc FOR
            SELECT s.B#, s.first_name, s.last_name
            FROM students s
            JOIN g_enrollments e
                ON s.B# = e.g_B#
            WHERE e.classid = p_classid;
        RETURN rc;
    END show_class_students;

    ------------------------------------------------------------------
    -- 4. Get a class's prerequisites
    ------------------------------------------------------------------
    -- Returns every DIRECT and INDIRECT prerequisite of (p_dept_code, p_course).
    -- A recursive WITH clause walks the prerequisites graph:
    --   anchor  = direct prerequisites of the requested course
    --   recursive = prerequisites of whatever the previous level produced
    -- UNION ALL is required by Oracle in a recursive CTE (ORA-32040);
    -- the outer DISTINCT removes duplicates reachable by multiple paths.
    PROCEDURE get_all_prerequisites (
        p_dept_code IN  VARCHAR2,
        p_course    IN  NUMBER,
        p_result    OUT SYS_REFCURSOR
    ) AS
        v_count NUMBER;
    BEGIN
        -- Validate that the course exists before opening the cursor.
        -- If it doesn't, raise a specific error the caller can catch.
        SELECT COUNT(*) INTO v_count
        FROM courses
        WHERE dept_code = p_dept_code AND course# = p_course;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20001,
                p_dept_code || p_course || ' does not exist.');
        END IF;

        OPEN p_result FOR
            WITH all_prereqs (pre_dept_code, pre_course#) AS (
                -- Anchor: the direct prerequisites of the requested course.
                SELECT pre_dept_code, pre_course#
                FROM prerequisites
                WHERE dept_code = p_dept_code AND course# = p_course
                UNION ALL
                -- Recursive step: join prerequisites to the rows already found,
                -- i.e. "prerequisites of the prerequisites". Repeats until
                -- no new rows are produced (arbitrary depth).
                SELECT p.pre_dept_code, p.pre_course#
                FROM prerequisites p
                JOIN all_prereqs  a
                    ON p.dept_code = a.pre_dept_code
                    AND p.course#   = a.pre_course#
            )
            -- DISTINCT collapses a prereq reachable via multiple paths so it
            -- appears only once in the result.
            SELECT DISTINCT pre_dept_code, pre_course#
            FROM all_prereqs;
    END get_all_prerequisites;

    ------------------------------------------------------------------
    -- 5. Enroll a graduate student into a class
    ------------------------------------------------------------------
    -- Validation order (each failure raises a distinct -20xxx code so the
    -- caller can tell which rule was violated):
    --   -20011  B# not in students
    --   -20012  student is not master/PhD
    --   -20013  classid not in classes
    --   -20014  class is in a PAST semester
    --   -20015  class is full
    --   -20016  student already enrolled in this class
    --   -20017  student already has 5 classes in the same term
    --   -20018  a prerequisite was not passed with grade >= C
    -- On success, inserts the enrollment with score = NULL and COMMITs.
    -- The AFTER INSERT trigger (trg_g_enroll_insert) bumps class_size and
    -- writes a log row; the procedure itself does neither.
    PROCEDURE enroll_graduate (
        p_B#      IN VARCHAR2,  -- students.B# is CHAR(9)
        p_classid IN VARCHAR2   -- classes.classid is CHAR(5)
    ) AS
        v_st_level   VARCHAR2(10);     -- students.st_level
        v_dept_code  VARCHAR2(4);      -- classes.dept_code
        v_course#    NUMBER;           -- classes.course#
        v_year       NUMBER;           -- classes.year
        v_semester   VARCHAR2(8);      -- classes.semester
        v_limit      NUMBER;           -- classes."LIMIT"
        v_size       NUMBER;           -- classes.class_size
        v_cnt        NUMBER;
        v_enrolled   NUMBER;
    BEGIN
        -- B# must exist. SELECT INTO raises NO_DATA_FOUND if absent;
        -- translate that into the application error code.
        BEGIN
            SELECT st_level INTO v_st_level
            FROM students
            WHERE B# = p_B#;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20011, 'The B# is invalid.');
        END;

        -- Only master/PhD students may enroll via this procedure.
        IF v_st_level NOT IN ('master', 'PhD') THEN
            RAISE_APPLICATION_ERROR(-20012,
                'This is not a graduate student.');
        END IF;

        -- classid must exist; same NO_DATA_FOUND -> -20013 translation.
        BEGIN
            SELECT dept_code, course#, year, semester, "LIMIT", class_size
            INTO v_dept_code, v_course#, v_year, v_semester, v_limit, v_size
            FROM classes
            WHERE classid = p_classid;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20013,
                    'The classid is invalid.');
        END;

        -- Semester rule: reject only PAST terms; allow current and future.
        -- Semesters don't sort lexicographically ('Fall' < 'Spring' as strings
        -- but Fall comes after Spring within a year), so rank them explicitly.
        DECLARE
            -- Current term derived from SYSDATE.
            v_cur_year     NUMBER := EXTRACT(YEAR  FROM SYSDATE);
            v_cur_month    NUMBER := EXTRACT(MONTH FROM SYSDATE);
            v_cur_semester VARCHAR2(8);
            v_cur_rank     NUMBER;
            v_cls_rank     NUMBER;
        BEGIN
            -- Calendar month -> academic term name.
            -- (Winter is not produced here; it's only used if data contains it.)
            v_cur_semester :=
                CASE
                    WHEN v_cur_month BETWEEN 1 AND 4  THEN 'Spring'
                    WHEN v_cur_month BETWEEN 5 AND 6  THEN 'Summer 1'
                    WHEN v_cur_month BETWEEN 7 AND 8  THEN 'Summer 2'
                    WHEN v_cur_month BETWEEN 9 AND 12 THEN 'Fall'
                END;

            -- Chronological rank within a year (Spring < Summer 1 < ... < Winter).
            v_cur_rank :=
                CASE v_cur_semester
                    WHEN 'Spring'   THEN 1
                    WHEN 'Summer 1' THEN 2
                    WHEN 'Summer 2' THEN 3
                    WHEN 'Fall'     THEN 4
                    WHEN 'Winter'   THEN 5
                END;

            v_cls_rank :=
                CASE v_semester
                    WHEN 'Spring'   THEN 1
                    WHEN 'Summer 1' THEN 2
                    WHEN 'Summer 2' THEN 3
                    WHEN 'Fall'     THEN 4
                    WHEN 'Winter'   THEN 5
                END;

            -- Past = smaller year, or same year with smaller term rank.
            -- Current and future pass this check.
            IF (v_year < v_cur_year)
               OR (v_year = v_cur_year AND v_cls_rank < v_cur_rank) THEN
                RAISE_APPLICATION_ERROR(-20014,
                    'Cannot enroll into a class from a previous semester.');
            END IF;
        END;

        -- Class must not be at or over its capacity.
        IF v_size >= v_limit THEN
            RAISE_APPLICATION_ERROR(-20015,
                'The class is already full.');
        END IF;

        -- A student may only hold one enrollment row per class (PK is
        -- (g_B#, classid)); check explicitly so we can raise -20016 instead
        -- of letting the INSERT fail with a generic ORA-00001.
        SELECT COUNT(*) INTO v_enrolled
        FROM g_enrollments
        WHERE g_B# = p_B# AND classid = p_classid;

        IF v_enrolled > 0 THEN
            RAISE_APPLICATION_ERROR(-20016,
                'The student is already in the class.');
        END IF;

        -- Cap: at most 5 classes in the same (year, semester) as the target.
        -- Note: this counts the target term, not "current" term — a student
        -- may take up to 5 classes in any one term.
        SELECT COUNT(*) INTO v_cnt
        FROM g_enrollments e
        JOIN classes c ON e.classid = c.classid
        WHERE e.g_B#       = p_B#
            AND c.year     = v_year
            AND c.semester = v_semester;

        IF v_cnt >= 5 THEN
            RAISE_APPLICATION_ERROR(-20017,
                'Students cannot be enrolled in more than five classes in the same semester.');
        END IF;

        -- Prerequisite check. get_all_prerequisites returns the full
        -- (direct + indirect) set as a cursor; we fetch it row by row and
        -- verify the student has a passing grade for each.
        DECLARE
            v_pre_cur   SYS_REFCURSOR;    -- cursor from get_all_prerequisites
            v_pre_dept  VARCHAR2(4);      -- prerequisites.dept_code
            v_pre_crs   NUMBER;           -- prerequisites.course#
            v_grade     VARCHAR2(2);      -- score_grade.lgrade
            v_missing   VARCHAR2(4000) := '';   -- collect unsatisfied prereqs
        BEGIN
            get_all_prerequisites(v_dept_code, v_course#, v_pre_cur);

            LOOP
                FETCH v_pre_cur INTO v_pre_dept, v_pre_crs;
                EXIT WHEN v_pre_cur%NOTFOUND;

                -- Look for ANY passing enrollment (grade >= C) of this
                -- prerequisite course by this student. The IN list is the
                -- set of grades considered "C or better" (C- is excluded).
                BEGIN
                    SELECT sg.lgrade INTO v_grade
                    FROM g_enrollments e
                    JOIN classes c ON e.classid = c.classid
                    JOIN score_grade sg ON e.score = sg.score
                    WHERE e.g_B# = p_B#
                        AND c.dept_code = v_pre_dept
                        AND c.course#   = v_pre_crs
                        AND sg.lgrade   IN ('A','A-','B+','B','B-','C+','C');

                    -- Found a passing grade -> prerequisite satisfied.
                    -- NULL; is a no-op statement; it documents the success
                    -- path so the exception branch below is the only other outcome.
                    NULL;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        -- Either never took it, or took it but grade < C
                        -- (or score is NULL). Record it for the error message.
                        v_missing := v_missing || v_pre_dept || v_pre_crs || ', ';
                END;
            END LOOP;

            CLOSE v_pre_cur;

            -- Report all missing prerequisites at once (not just the first).
            IF v_missing IS NOT NULL THEN
                RAISE_APPLICATION_ERROR(-20018,
                    'Prerequisite not satisfied: ' || RTRIM(v_missing, ', '));
            END IF;

        EXCEPTION
            WHEN OTHERS THEN
                -- Make sure the cursor is closed if anything unexpected
                -- (e.g. -20018) unwinds out of this block.
                IF v_pre_cur%ISOPEN THEN
                    CLOSE v_pre_cur;
                END IF;
                RAISE;
        END;

        -- All checks passed. Insert the enrollment with a NULL score
        -- (grades are recorded later, outside this procedure).
        -- The AFTER INSERT trigger (trg_g_enroll_insert) bumps class_size
        -- and writes the log row, so we don't touch either table here.
        INSERT INTO g_enrollments (g_B#, classid, score)
        VALUES (p_B#, p_classid, NULL);

        COMMIT;
    END enroll_graduate;

    ------------------------------------------------------------------
    -- 6. Drop a graduate student from a class
    ------------------------------------------------------------------
    -- Validation order (distinct -20xxx per rule):
    --   -20021  B# not in students
    --   -20022  student is not master/PhD
    --   -20023  classid not in classes
    --   -20024  student not enrolled in the class
    --   -20025  class is not in the CURRENT term (drop is current-only)
    --   -20026  this is the student's only class this term (can't drop)
    -- On success, DELETE the enrollment; triggers handle class_size and logs.
    PROCEDURE drop_graduate (
        p_B#      IN VARCHAR2,  -- students.B# is CHAR(9)
        p_classid IN VARCHAR2   -- classes.classid is CHAR(5)
    ) IS
        -- Local variables for checking
        v_count       NUMBER;
        v_st_level    VARCHAR2(10);      -- students.st_level
        v_semester    VARCHAR2(8);       -- classes.semester
        v_year        NUMBER;            -- classes.year
        v_class_count NUMBER;
        -- Current term (derived from SYSDATE)
        v_cur_year     NUMBER;
        v_cur_month    NUMBER;
        v_cur_semester VARCHAR2(8);
    BEGIN
        -- B# must exist.
        SELECT COUNT(*)
        INTO v_count
        FROM students
        WHERE B# = p_B#;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20021,
                'The B# is invalid.');
        END IF;

        -- Only graduate students (master/PhD) may be dropped here.
        SELECT st_level
        INTO v_st_level
        FROM students
        WHERE B# = p_B#;

        IF v_st_level NOT IN ('master', 'PhD') THEN
            RAISE_APPLICATION_ERROR(-20022,
                'This is not a graduate student.');
        END IF;

        -- classid must exist.
        SELECT COUNT(*)
        INTO v_count
        FROM classes
        WHERE classid = p_classid;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20023,
                'The classid is invalid.');
        END IF;

        -- The student must actually be enrolled in this class.
        SELECT COUNT(*)
        INTO v_count
        FROM g_enrollments
        WHERE g_B# = p_B# AND classid = p_classid;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20024,
                'The student is not enrolled in the class.');
        END IF;

        -- Derive the current term from SYSDATE (same mapping as enroll_graduate).
        v_cur_year  := EXTRACT(YEAR  FROM SYSDATE);
        v_cur_month := EXTRACT(MONTH FROM SYSDATE);
        v_cur_semester :=
            CASE
                WHEN v_cur_month BETWEEN 1 AND 4  THEN 'Spring'
                WHEN v_cur_month BETWEEN 5 AND 6  THEN 'Summer 1'
                WHEN v_cur_month BETWEEN 7 AND 8  THEN 'Summer 2'
                WHEN v_cur_month BETWEEN 9 AND 12 THEN 'Fall'
            END;

        -- Fetch the class's term so we can compare it to the current term.
        SELECT semester, year
        INTO v_semester, v_year
        FROM classes
        WHERE classid = p_classid;

        -- Drop is CURRENT-semester only (unlike enroll, which allows future).
        IF v_semester != v_cur_semester OR v_year != v_cur_year THEN
            RAISE_APPLICATION_ERROR(-20025,
                'Only enrollment in the current semester can be dropped.');
        END IF;

        -- Count how many CURRENT-term classes the student has. If exactly 1,
        -- dropping it would leave them with zero classes this term, which
        -- the assignment forbids.
        SELECT COUNT(*)
        INTO v_class_count
        FROM g_enrollments ge, classes c
        WHERE ge.g_B#    = p_B#
            AND ge.classid = c.classid
            AND c.semester = v_cur_semester
            AND c.year     = v_cur_year;

        IF v_class_count = 1 THEN
            RAISE_APPLICATION_ERROR(-20026,
                'This is the only class for this student in the current semester and cannot be dropped.');
        END IF;

        -- All checks pass: delete the enrollment. The AFTER DELETE trigger
        -- (trg_g_enroll_delete) decrements class_size and writes a log row.
        DELETE FROM g_enrollments
        WHERE g_B# = p_B#
            AND classid = p_classid;

        DBMS_OUTPUT.PUT_LINE('Student successfully dropped from class.');
    END drop_graduate;

    ------------------------------------------------------------------
    -- 7. Delete a student (cascades to enrollments via trg_student_delete)
    ------------------------------------------------------------------
    -- No enrollment checks here: the BEFORE DELETE trigger on students
    -- removes all of the student's g_enrollments rows (and logs each)
    -- before the parent row is deleted, avoiding an FK violation.
    PROCEDURE delete_student (
        p_B# IN VARCHAR2   -- students.B# is CHAR(9)
    ) AS
        v_count NUMBER;
    BEGIN
        -- B# must exist.
        SELECT COUNT(*) INTO v_count
        FROM students
        WHERE B# = p_B#;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20041,
                'The B# is invalid.');
        END IF;

        -- Delete the student. The BEFORE DELETE trigger on students
        -- (trg_student_delete) removes the enrollments and writes the log.
        DELETE FROM students WHERE B# = p_B#;

        DBMS_OUTPUT.PUT_LINE('Student ' || p_B# || ' deleted successfully.');
    END delete_student;

END school_pkg;
/
SHOW ERRORS;