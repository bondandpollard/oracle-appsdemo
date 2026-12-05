-- APPSDEMO master regression test script.
-- Run using SQL*Plus in a fresh session on an idle test installation.
-- See README.md for prerequisites, expected counts and cleanup limitations.
-- Each package script is also executable independently.
-- Fail fast on SQL/PLSQL or operating system errors.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK

PROMPT ========================================
PROMPT APPSDEMO regression tests
PROMPT ========================================

PROMPT [1/12] PLSQL_CONSTANTS - expected 35 assertions
@@test_plsql_constants.sql

PROMPT [2/12] PLSQL_TYPES - expected 33 assertions
@@test_plsql_types.sql

PROMPT [3/12] UTIL_ADMIN - expected 41 assertions
@@test_util_admin.sql

PROMPT [4/12] UTIL_STRING - expected 75 assertions
@@test_util_string.sql

PROMPT [5/12] UTIL_NUMERIC - expected 146 assertions
@@test_util_numeric.sql

PROMPT [6/12] UTIL_DATE - expected 68 assertions
@@test_util_date.sql

PROMPT [7/12] UTIL_FILE - expected 35 assertions
@@test_util_file.sql

PROMPT [8/12] ORDERRP - expected 14 assertions
@@test_orderrp.sql

PROMPT [9/12] SEARCH - expected 130 assertions
@@test_search.sql

PROMPT [10/12] STATS - expected 59 assertions
@@test_stats.sql

PROMPT [11/12] IMPORT - expected 88 assertions
@@test_import.sql

PROMPT [12/12] EXPORT - expected 77 assertions
@@test_export.sql

PROMPT ========================================
PROMPT End of APPSDEMO regression test runner
PROMPT Expected: 12 package summaries, 801 passed, 0 failed.
PROMPT Check each summary and any SQL*Plus diagnostics.
PROMPT ========================================
EXIT SUCCESS ROLLBACK
