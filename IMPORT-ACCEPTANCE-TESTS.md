# APPSDEMO – Import reliability acceptance tests

**Test date:** 28 November 2026  
**Environment:** Local Windows installation, Oracle AI Database 26ai Free (23.26.1.0.0), SQL*Plus, FREEPDB1, DEMO_CONNECT.  
**Scope:** Reliability changes to the three import batch scripts, their SQL callers, IMPORT and UTIL_FILE. The application owner reported successful package compilation and completion of the planned tests. This record summarises the reported tests; it is not a transcript or an independently executed test suite.

## Results

| No. | Test | Reported result and available evidence |
|---:|---|---|
| 1 | Valid sales order file | Pass – successful import reported. |
| 2 | Invalid sales order file | Pass – validation rejection reported; batch exit status 1 confirmed. |
| 3 | Correct and resubmit rejected order file | Pass – corrected `order_data 007 FIXED.csv` imported; user confirmed prior relevant errors removed. |
| 4 | Invalid quantity | Pass – `order_qty_test.csv`, five errors reported for zero, negative, fractional, over-limit and missing quantity. |
| 5 | Empty / header-only order files | Pass – `order_empty_test.csv` and `order_header_test.csv` rejected; diagnostics reported. |
| 6 | Working filename collision | Pass – existing working copy protected; incoming file retained. |
| 7 | Database connection failure | Pass – ORA-01017 / SP2-0751; nonzero batch status 1. |
| 8 | Recover file after connection failure | Pass – restore valid connection and return verified unprocessed file to RECEIVED; recovery confirmed by operator. |
| 9 | Initial copy failure | Pass – destination unavailable; zero files copied; original retained according to command output. |
| 10 | Processed archive move failure | Pass – ORA-29292 propagated through UTIL_FILE.RENAME_FILE and IMPORT.ORD_IMP; status 1; operator confirmed subsequent rollback, file and diagnostic checks OK. |
| 11 | Demo data import / rejection | Pass reported – rejected demo file explicitly confirmed; individual successful demo run details not retained in this record. |
| 12 | Multiple-project statistics import/export | Pass – `stats_multi_project.csv` imported projects 101, 102, 103 and reported three exported CSV files and Success. |
| 13 | Invalid statistics data | Pass reported in overall acceptance confirmation; no individual rejection transcript retained here. |
| 14 | Statistics export failure after commit | Pass – `stats-sunshine-cpp2.csv`, project 104, ORA-29283 at EXPORT.PROJECT_STATS; batch status 1 confirmed. APPLOG explicitly records committed project and incomplete output; advises against reimport. |
| 15 | Recover statistics output | Pass – operator confirmed successful recovery for project 104 after restoring DATA_OUT, without reimport. |

## Important diagnostic examples

Archive movement failure (test 10): `ORA-29292: file rename operation failed`; `IMPORT.ORD_IMP` reports unexpected import error; batch returns 1. Operator reported the rollback and file checks successful.

Statistics output failure (test 14):

> Project data committed; output incomplete for file stats-sunshine-cpp2.csv, Project ID [104], stage EXPORT.PROJECT_STATS. Do not re-import.

The message was confirmed in APPLOG. The SQL script specifies status 2 for handled post-commit processing failure, while the batch returns aggregate status 1. The latter was directly observed. Recovery from the existing project was confirmed by the operator.

## Release assessment and limitations

The planned acceptance sequence was reported complete by the application owner. Not every individual database query, directory listing or exit status was pasted into the conversation; the record distinguishes reported outcomes from observed output. In particular, the successful demo run and invalid statistics run have no separate retained transcript here. This is targeted regression and failure-path testing, not a claim of exhaustive production certification.

- A file is the import transaction unit; the batch may process other files after failure. The statistics export is a separate post-commit phase.
- Database rollback cannot undo filesystem changes. Reconcile the database and file locations after an interrupted or uncertain commit.
- Filename checks are not concurrency locks. Run imports sequentially and ensure delivery is complete.
- No specific separate test evidence was retained for archive-name collisions, failed error-directory movement, staging insert failure, mixed successful/failed batches, valid quantity boundary values, malformed statistics project-header variants or concurrent execution. These remain additional tests if needed for production use.
- Review the actual Git commit and tag when publishing. This record does not identify a verified remote commit hash.

## Recovery reference

For an uncommitted import: retain a backup, examine the command output, APPLOG, IMPORTERROR, IMPORTCSV and business tables, resolve the cause, and return only the verified unprocessed file to RECEIVED. Use a unique filename. For committed statistics projects with missing output: restore DATA_OUT and rerun STATS.GET_STATS_PROJECT and EXPORT.PROJECT_STATS for the existing project IDs; do not resubmit the input file.
