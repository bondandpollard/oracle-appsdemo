ECHO OFF
REM Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved.
REM This software is free to use and modify at your own risk.
REM
REM NAME: import_stats.bat
REM
REM DESCRIPTION
REM   Import statistics data from CSV file into Oracle database.
REM
REM   Search the received directory for CSV files named stats.
REM   For each CSV file found:
REM     Copy the CSV file to the DATA_IN import directory.
REM     Execute a PL/SQL function to validate the data and process as:
REM       If no errors:
REM         Load data into STATS_PROJECT and STATS_DATA.
REM         Move the CSV file to the processed directory, commit and export statistics.
REM       Else if errors found:
REM         Log all errors in the table IMPORTERROR, recording the filename, error message, data, user, date and time.
REM         Move the CSV file to the error directory.
REM     Remove the received file after successful copying, before invoking SQL*Plus.
REM     Retain unresolved files for manual recovery and report failures.
REM
REM ---------------------------------------------------------------------------------------
REM MODIFICATION HISTORY
REM
REM Date         Name          Description
REM ---------------------------------------------------------------------------------------
REM 10/03/2026   Ian Bond      Created script
REM 28/11/2026   Ian Bond      Check copy, prevent filename collisions and return import status.

SETLOCAL DisableDelayedExpansion
REM Set the application environment variables
CALL ..\config\SET_ENV
SET "IMPORT_FAILED=0"

IF NOT EXIST "%APP_HOME%\SQL\IMPORT_STATS.SQL" (
  ECHO ERROR: Import SQL script not found.
  EXIT /B 1
)

FOR /R "%DATA_HOME%\RECEIVED" %%F IN (STATS*.CSV) DO (
  ECHO CSV FILE FOUND: "%%F"

  REM Never overwrite an unresolved working copy or an archived file.
  IF EXIST "%DATA_HOME%\DATA_IN\%%~NXF" (
    ECHO ERROR: Working copy already exists. Retained "%%F" for manual recovery.
    SET "IMPORT_FAILED=1"
  ) ELSE IF EXIST "%DATA_HOME%\DATA_IN\processed\%%~NXF" (
    ECHO ERROR: Processed filename already exists. Retained "%%F".
    SET "IMPORT_FAILED=1"
  ) ELSE IF EXIST "%DATA_HOME%\DATA_IN\error\%%~NXF" (
    ECHO ERROR: Rejected filename already exists. Retained "%%F".
    SET "IMPORT_FAILED=1"
  ) ELSE (
    REM Copy and verify before removing the incoming file.
    COPY /B /V /Y "%%F" "%DATA_HOME%\DATA_IN\%%~NXF"
    IF ERRORLEVEL 1 (
      ECHO ERROR: Copy failed. Retained "%%F". Check for a partial working copy.
      SET "IMPORT_FAILED=1"
    ) ELSE IF NOT EXIST "%DATA_HOME%\DATA_IN\%%~NXF" (
      ECHO ERROR: Working copy missing. Retained "%%F".
      SET "IMPORT_FAILED=1"
    ) ELSE (
      REM DATA_IN now holds the working copy. Remove the incoming copy
      REM before processing to prevent an automatic retry after interruption.
      DEL "%%F"
      IF EXIST "%%F" (
        ECHO ERROR: Could not remove incoming copy. Import not started.
        SET "IMPORT_FAILED=1"
      ) ELSE (
        SQLPLUS -L %CONNECT_USER%/%CONNECT_PWD%@%DBCONNECT% @"%APP_HOME%\SQL\IMPORT_STATS.SQL" "%%~NXF"
        IF ERRORLEVEL 2 (
          ECHO ERROR: Statistics processing did not complete for "%%~NXF".
          ECHO Check whether project data was committed before recovering output.
          ECHO Do not re-import committed projects.
          SET "IMPORT_FAILED=1"
        ) ELSE IF ERRORLEVEL 1 (
          ECHO ERROR: Import failed for "%%~NXF". Check DATA_IN, error and processed.
          SET "IMPORT_FAILED=1"
        )
      )
    )
  )
)
EXIT /B %IMPORT_FAILED%
