ECHO OFF
REM Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved.
REM This software is free to use and modify at your own risk.
REM
REM NAME: import_stats.bat
REM
REM DESCRIPTION
REM   Import statistics data from CSV file into Oracle database.
REM
REM   Recursively search %DATA_HOME%\RECEIVED for STATS*.CSV files.
REM   For each CSV file found:
REM     Reject filename collisions in DATA_IN, processed and error.
REM     Copy the file to DATA_IN and check the copy status and existence.
REM     Delete the received copy and check it has been removed before processing.
REM     Invoke SQL*Plus to run IMPORT_STATS.SQL:
REM       Validate the staged data and record validation errors in IMPORTERROR.
REM       If successful:
REM         Load data into STATS_PROJECT and STATS_DATA, move the file to processed,
REM         log the new project IDs, commit and generate statistics reports.
REM       If the import fails:
REM         Retain diagnostics and attempt to move a rejected file to error.
REM     Report failures and continue with the remaining files.
REM     Retain unresolved files for manual recovery.
REM     SQL*Plus status 2 indicates committed import with incomplete output.
REM     Check the commit status and recover output using logged project IDs.
REM     Do not re-import committed projects.
REM   Batch exit status: 0 if no failures detected; 1 if any failure detected.
REM
REM ---------------------------------------------------------------------------------------
REM MODIFICATION HISTORY
REM
REM Date         Name          Description
REM ---------------------------------------------------------------------------------------
REM 10/03/2026   Ian Bond      Created script
REM 28/11/2026   Ian Bond      Check copy, prevent filename collisions and return import status.
REM 05/12/2026   Ian Bond      Update description to reflect existing processing and exit status.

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
