-- Sequence used to generate primary keys for the logs table.
-- Every trigger that writes to logs calls log_seq.NEXTVAL.
--
-- Starts at 1000 (leaving 1..999 free for manual/test inserts) and
-- increments by 1. There is no CYCLE, so once it reaches its max
-- (10^28 - 1) it will raise ORA-08002; irrelevant for this project.
--
-- NOTE: Oracle has no CREATE OR REPLACE SEQUENCE. Re-running this file
-- on a schema where log_seq already exists raises ORA-00955. Drop it
-- first (see the DROP SEQUENCE at the top of schema.sql) or run
-- once on a fresh schema.
CREATE SEQUENCE log_seq
START WITH 1000
INCREMENT BY 1;