ECHO OFF
REM Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved.
REM This software is free to use and modify at your own risk.
REM
REM NAME: import_order.bat
REM
REM DESCRIPTION
REM   Import sales order data into the Oracle database.
REM
REM   Search the received directory for CSV files containing order data.
REM   For each CSV file found:
REM     Copy the CSV file to the DATA_IN import directory.
REM     Delete the received copy only after a successful working copy, before SQL*Plus.
REM     Execute a PL/SQL function to validate the data and process as:
REM       If no errors:
REM         Load the data into the order database tables.
REM         Move the CSV file to the processed directory.
REM       Else if errors found:
REM         Log all errors in the table IMPORTERROR, recording the filename, error message, data, user, date and time.
REM         Move the CSV file to the error directory.
REM     Retain unresolved files for manual recovery; report non-zero status on failure.
REM
REM ---------------------------------------------------------------------------------------
REM MODIFICATION HISTORY
REM
REM Date         Name          Description
REM ---------------------------------------------------------------------------------------
REM 21/07/2022   Ian Bond      Created script
REM 06/03/2023   Ian Bond      Use CONNECT_USER to connect to the database. This user
REM                            does not own any application schema objects.
REM 28/11/2026   Ian Bond      Check copy, prevent filename collisions and return import status.


SETLOCAL DisableDelayedExpansion
REM Set the application environment variables
CALL ..\config\SET_ENV
SET "IMPORT_FAILED=0"

IF NOT EXIST "%APP_HOME%\SQL\IMPORT_ORDER.SQL" (
  ECHO ERROR: Import SQL script not found.
  EXIT /B 1
)

FOR /R "%DATA_HOME%\RECEIVED" %%F IN (ORDER*.CSV) DO (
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
        SQLPLUS -L %CONNECT_USER%/%CONNECT_PWD%@%DBCONNECT% @"%APP_HOME%\SQL\IMPORT_ORDER.SQL" "%%~NXF"
        IF ERRORLEVEL 1 (
          ECHO ERROR: Import failed for "%%~NXF". Check DATA_IN, error and processed.
          SET "IMPORT_FAILED=1"
        )
      )
    )
  )
)
EXIT /B %IMPORT_FAILED%
