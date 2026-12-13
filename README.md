# Oracle APPSDEMO

An open-source Oracle Database demonstration application and practical guide to developing business software using SQL and PL/SQL.

APPSDEMO brings together relational database design, reusable PL/SQL packages, batch processing, error handling, automated testing and technical documentation in a single working example.

The database schema is based on the classic SCOTT/TIGER training schema, extended to support data import and export, statistical analysis and holiday calendars.

## Scope and licence

APPSDEMO is intended for education, technical demonstration and experimentation. It illustrates techniques applicable to business software development but is not a production-ready commercial application.

Released under the [MIT Licence](LICENSE).

## Features

- Relational database schema and sample business data.
- Application logging, exception handling and diagnostic information.
- CSV record parsing, field extraction, data import and export.
- Batch processing, transaction management and error recovery.
- Reusable numeric, date and string functions.
- Sorting, duplicate removal, binary search and range searches.
- Descriptive statistics, frequency distributions and percentile calculations.
- Automated functional and regression testing.
- Windows installation and command-line processing scripts.

## Getting started

**[Download installation guide](https://www.bondpollard.co.uk/documents/Read%20Me.pdf)**

The guide explains how to configure the Oracle development environment, install APPSDEMO and work with the supplied example data and software components.

The project is designed for local development on Windows using Oracle Database and SQL*Plus. The repository includes a Windows installer (`setup.exe`), installation scripts and source code.

Review the installation instructions and supplied scripts before running them. Use a dedicated development database or schema, not a production system.

## Automated testing

APPSDEMO includes automated, self-checking regression tests for all 12 PL/SQL packages, covering normal operation, boundary conditions, invalid inputs, error handling, database transactions, CSV file operations and integration between packages.

The complete suite was executed successfully on Oracle AI Database 26ai Free (23.26.1.0.0) on 5 December 2026: **801 assertions passed, 0 failed**.

From the repository root, connect to a dedicated APPSDEMO test schema using SQL*Plus and run:

```sql
@test/regression-testing/test_all.sql
```

Each package can also be tested independently. The scripts report individual PASS/FAIL outcomes and package summaries, roll back temporary database changes and explicitly remove temporary test files. Deliberate failure-path tests may produce expected application error messages.

See the [regression testing guide](test/regression-testing/README.md) for prerequisites, individual test scripts, expected assertion counts and cleanup limitations. Read the prerequisites before running the tests.

Separate [import acceptance tests](test/acceptance-testing/IMPORT-ACCEPTANCE-TESTS.md) cover end-to-end batch processing, transaction outcomes and recovery. Additional SEARCH test documentation is available in [SEARCH.md](test/regression-testing/SEARCH.md).

## Repository structure

| Directory | Contents |
| --- | --- |
| [`plsql/`](plsql/) | PL/SQL source code and reusable packages |
| [`sql/`](sql/) | SQL scripts |
| [`install/`](install/) | Installation resources |
| [`bin/`](bin/) and [`com/`](com/) | Executable and command-line resources |
| [`config/`](config/) | Configuration resources |
| [`data/`](data/) | Example data and data processing resources |
| [`test/`](test/) | Test scripts and test data |
| [`documentation/`](documentation/) | Project documentation |

## Technical articles and related projects

The [Bond & Pollard website](https://www.bondpollard.co.uk/) contains a series of technical articles explaining the design and implementation of APPSDEMO, including database design, PL/SQL programming, CSV processing, searching, statistics and Oracle APEX environment setup.

The companion [C++ Statistics project](https://github.com/bondandpollard/statistics) demonstrates statistical calculations and CSV data interchange with APPSDEMO. It is a separate, optional application and is not required to use APPSDEMO.


