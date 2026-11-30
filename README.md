# Oracle APPSDEMO

An open-source Oracle Database demonstration application and practical guide to developing business software using SQL and PL/SQL.

APPSDEMO brings together relational database design, reusable PL/SQL packages, batch processing, error handling, automated testing and technical documentation in a single working example.

The database schema is based on the classic SCOTT/TIGER training schema, extended to support data import and export, statistical analysis and holiday calendars.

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

**[Download the installation and development guide (PDF)](https://github.com/user-attachments/files/26331604/Read.Me.pdf)**

The guide explains how to configure the Oracle development environment, install APPSDEMO and work with the supplied example data and software components.

The project is designed for local development on Windows using Oracle Database and SQL*Plus. The repository includes a Windows installer (`setup.exe`), installation scripts and source code.

Review the installation instructions and supplied scripts before running them. Use a dedicated development database or schema, not a production system.

## Automated testing

The project includes repeatable PL/SQL test scripts that compare actual function results with expected results and report individual PASS/FAIL outcomes, together with a final summary.

| Test suite | Tests passed | Tests failed |
| --- | ---: | ---: |
| [SEARCH — test_search.sql](test/search/test_search.sql) | 130 | 0 |
| [STATS — test_stats.sql](test/statistics/test_stats.sql) | 59 | 0 |
| **Total** | **189** | **0** |

These results were recorded during local Oracle regression testing in November 2026. The tests cover normal operation, boundary conditions and invalid inputs, as applicable to each package. They can be rerun following changes to the software.

Further test documentation is available in [SEARCH.md](test/acceptance-testing/SEARCH.md) and [IMPORT-ACCEPTANCE-TESTS.md](test/acceptance-testing/IMPORT-ACCEPTANCE-TESTS.md).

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

## Scope and licence

APPSDEMO is intended for education, technical demonstration and experimentation. It illustrates techniques applicable to business software development but is not a production-ready commercial application.

Released under the [MIT Licence](LICENSE).
