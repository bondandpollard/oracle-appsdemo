# APPSDEMO regression testing

The scripts in this directory provide automated, self-checking regression tests for the APPSDEMO PL/SQL packages. They exercise public interfaces, normal and boundary inputs, error handling, database transactions and CSV file operations. Tests compare actual results with expected results and report PASS or FAIL. They supplement the individual development tests under `test/` and the operational acceptance test record in `test/acceptance-testing/`.

## Prerequisites

- Use a fully installed test APPSDEMO schema with the current packages compiled, the standard severity codes installed and at least one customer and employee. Run as APPSDEMO in a fresh SQL*Plus session, with no pending transactions.
- Stop all concurrent imports and exports. The four Oracle directory objects `DATA_IN`, `DATA_IN_PROCESSED`, `DATA_IN_ERROR` and `DATA_OUT` must be accessible and writable from the database server. Do not run against production data.
- Country code `ZZ`, customer ID `999999`, product ID `-999999` and order ID `-99999` must be unused. The relevant scripts check their fixture requirements.
- Use Gregorian calendar settings and dot-decimal numeric conventions. The date test can also be repeated under both UK and US NLS territories to verify weekday handling. Set these session options before testing, if necessary:

```sql
ALTER SESSION SET NLS_CALENDAR = 'GREGORIAN';
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';
```

## Execution

From the repository root, start SQL*Plus and connect to the test APPSDEMO schema. Run one package independently, for example:

```sql
@test/regression-testing/test_util_numeric.sql
```

Use the corrected UTIL_NUMERIC script (the local assertion procedure is named `assert_true`, not `check`). To run the complete suite:

```sql
@test/regression-testing/test_all.sql
```

The master uses `@@` to locate the child scripts relative to its own directory. Keep all 12 scripts in that directory. It exits SQL*Plus with success and rollback after reaching the end, or with failure and rollback on a trapped SQL/PLSQL or operating system error. Individual scripts return to the caller on success. A Windows batch caller can inspect `ERRORLEVEL`. SQL*Plus command errors are not necessarily trapped by `WHENEVER SQLERROR`; ensure all scripts exist and inspect the complete output for SQL*Plus diagnostics and all 12 package summaries before accepting a run as successful.

## Expected results

| Package | Script | Expected assertions |
|---|---|---:|
| PLSQL_CONSTANTS | [`test_plsql_constants.sql`](test_plsql_constants.sql) | 35 |
| PLSQL_TYPES | [`test_plsql_types.sql`](test_plsql_types.sql) | 33 |
| UTIL_ADMIN | [`test_util_admin.sql`](test_util_admin.sql) | 41 |
| UTIL_STRING | [`test_util_string.sql`](test_util_string.sql) | 75 |
| UTIL_NUMERIC | [`test_util_numeric.sql`](test_util_numeric.sql) | 146 |
| UTIL_DATE | [`test_util_date.sql`](test_util_date.sql) | 68 |
| UTIL_FILE | [`test_util_file.sql`](test_util_file.sql) | 35 |
| ORDERRP | [`test_orderrp.sql`](test_orderrp.sql) | 14 |
| SEARCH | [`test_search.sql`](test_search.sql) | 130 |
| STATS | [`test_stats.sql`](test_stats.sql) | 59 |
| IMPORT | [`test_import.sql`](test_import.sql) | 88 |
| EXPORT | [`test_export.sql`](test_export.sql) | 77 |
| **Total** | **12 package scripts** | **801** |

A successful baseline run should report these package counts with zero failed assertions. Counts refer to individual checks, not the number of distinct public functions or exhaustive test coverage. Invalid-input and deliberate failure-path tests produce expected application diagnostics (including missing files, rejected records and archive collisions). These are not failed assertions when the script reports PASS. Unexpected errors or missing summaries must be investigated.

## Transaction and file cleanup

Run only in a dedicated test session. Scripts roll back temporary database fixtures and explicitly remove temporary external files. Rollback does not undo filesystem operations or restore sequence and identity values. The EXPORT functions generate timestamp-based filenames; the export test checks candidate names, but this is not a concurrency lock. DEMO and ORDERS export existing rows as well as test fixtures. A database or operating system interruption may prevent normal cleanup; inspect the reported fixture names and file locations before removing any leftovers. Never remove unrelated application files.

## Maintenance

When changing a package, run its regression script and the complete suite before release. Add an independently checked assertion for each corrected defect where practical. Retain the existing development scripts and separate end-to-end acceptance tests for batch execution, commit and recovery behaviour. See [SEARCH.md](SEARCH.md) for additional SEARCH reference information and [Import acceptance tests](../acceptance-testing/IMPORT-ACCEPTANCE-TESTS.md) for operational testing evidence.

The baseline inventory is 801 expected assertions as of 5 December 2026. 
The complete regression suite was executed successfully on Oracle AI Database 26ai Free (23.26.1.0.0) on 5 December 2026. All 801 assertions across the 12 package suites passed, with zero failures.