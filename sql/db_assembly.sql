-- Wrapper script that loads the whole project in dependency order.
-- Run from SQL*Plus with:   @db_assembly.sql
-- Files must be in the same directory as this script (the @@ prefix
-- means "run this file from the current working directory").
--
-- Order matters:
--   schema.sql          tables + seed data (must be first: everything else
--                       references these tables)
--   log_seq.sql         sequence used by the triggers (must come before
--                       trg_add_drop.sql, or triggers compile with ORA-02289)
--   school_pkg.sql      package spec (must come before the body)
--   school_pkg_body.sql package body (compiles against the spec)
--   trg_add_drop.sql    triggers (reference both the tables and log_seq)
--
-- PROMPT prints a banner. It does NOT verify that the objects compiled
-- cleanly -- a package body with warnings still lets this script reach
-- "All objects loaded." Run SHOW ERRORS / check USER_OBJECTS afterward
-- to confirm everything is VALID.

SET SERVEROUTPUT ON SIZE UNLIMITED   -- so DBMS_OUTPUT from procedures is visible
SET DEFINE OFF                       -- so '&' in string literals is not treated as a substitution variable

-- Tolerate errors during the schema load: the DROP TABLE / DROP SEQUENCE
-- statements at the top of schema.sql fail on a fresh schema (nothing to
-- drop yet), and we still want the rest of the script to run.
WHENEVER SQLERROR CONTINUE
@@schema.sql

-- The line below, if uncommented, would make the script stop on the first
-- real SQL error from this point on and exit with the failing statement's
-- SQL error code as the process exit status. Useful for CI; commented out
-- so a fresh load (with harmless ORA-00942 on the initial DROPs) isn't
-- mistaken for a failure.
--WHENEVER SQLERROR EXIT SQL.SQLCODE

@@log_seq.sql
@@school_pkg.sql
@@school_pkg_body.sql
@@trg_add_drop.sql

-- Visible end-of-script marker. Purely informational -- it prints
-- regardless of whether the preceding creates succeeded.
PROMPT All objects loaded.