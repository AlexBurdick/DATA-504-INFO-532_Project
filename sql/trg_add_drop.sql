-- ============================================================
-- Triggers that keep class_size and the logs table in sync with
-- changes to g_enrollments / students.
--
-- Design notes:
--  * Every trigger fires FOR EACH ROW, so a multi-row DML affects
--    class_size once per row and writes one log row per row.
--  * All three insert into logs using log_seq.NEXTVAL for log#.
--    The sequence must exist before these triggers are created;
--    otherwise they compile with ORA-02289 (sequence does not exist).
--  * The business update (class_size) and the audit insert (logs)
--    are in the SAME trigger and the SAME transaction, so they
--    commit or roll back together. No split "audit trigger" here.
-- ============================================================


-- Trigger for student delete.
-- BEFORE DELETE (not AFTER) so the child rows in g_enrollments are
-- removed BEFORE the parent row is deleted. g_enrollments.g_B# has a
-- foreign key to students.B# with no ON DELETE CASCADE, so an AFTER
-- DELETE trigger would run too late: Oracle would raise ORA-02292
-- (child record found) when the parent delete is attempted.
-- Doing it BEFORE also avoids the mutating-table error ORA-04091
-- that can occur when an AFTER row trigger modifies a table that
-- references the row being deleted.
CREATE OR REPLACE TRIGGER trg_student_delete
BEFORE DELETE ON students
FOR EACH ROW
BEGIN
    -- Cascade delete all enrollments for this student.
    -- Because this fires per student row, a single DELETE that
    -- removes N students removes each student's enrollments in turn.
    -- Each of those DELETE FROM g_enrollments rows will also fire
    -- trg_g_enroll_delete, producing N additional 'g_enrollments'
    -- delete log rows (one per enrollment) in addition to the
    -- 'students' delete log row written below.
    DELETE FROM g_enrollments WHERE g_B# = :OLD.B#;

    -- Records the student table deletion in logs table.
    -- :OLD.B# is the B# of the row being deleted (before-image).
    -- The logs PK comes from log_seq.
    INSERT INTO logs VALUES (
        log_seq.NEXTVAL,
        USER,
        SYSDATE,
        'students',
        'delete',
        :OLD.B#
    );
END;
/
SHOW ERRORS;


-- Trigger for enrolling in a class (insert into g_enrollments).
-- AFTER INSERT so class_size is only bumped once the enrollment row
-- actually exists. If the INSERT fails (e.g. duplicate PK), the
-- trigger does NOT fire, so class_size is not changed -- exactly
-- the desired "reject leaves size untouched" behavior.
CREATE OR REPLACE TRIGGER trg_g_enroll_insert
AFTER INSERT ON g_enrollments
FOR EACH ROW
BEGIN
    -- Update class size count for enrolled class.
    -- :NEW.classid is the classid of the newly inserted enrollment.
    -- A single-row INSERT bumps exactly one class by exactly 1.
    UPDATE classes
    SET class_size = class_size + 1
    WHERE classid = :NEW.classid;

    -- Record transaction in logs table using sequence and composite key.
    -- The tuple key is "B#,classid" so a log row identifies which
    -- (student, class) enrollment was inserted. Matches the PK of
    -- g_enrollments (g_B#, classid).
    INSERT INTO logs VALUES (
        log_seq.NEXTVAL,
        USER,
        SYSDATE,
        'g_enrollments',
        'insert',
        :NEW.g_B# || ',' || :NEW.classid
    );
END;
/
SHOW ERRORS;


-- Trigger for a student dropping a class (delete from g_enrollments).
-- AFTER DELETE so class_size only decrements once the enrollment
-- row is actually gone. :OLD refers to the deleted row's values.
CREATE OR REPLACE TRIGGER trg_g_enroll_delete
AFTER DELETE ON g_enrollments
FOR EACH ROW
BEGIN
    -- Update class size count for dropped class.
    -- :OLD.classid is the class the student was enrolled in.
    -- Decrements by exactly 1 per deleted enrollment row.
    UPDATE classes
    SET class_size = class_size - 1
    WHERE classid = :OLD.classid;

    -- Record transaction in the logs table.
    -- Same tuple key format as the insert trigger.
    INSERT INTO logs VALUES (
        log_seq.NEXTVAL,
        USER,
        SYSDATE,
        'g_enrollments',
        'delete',
        :OLD.g_B# || ',' || :OLD.classid
    );
END;
/
SHOW ERRORS;