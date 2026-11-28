/*
** Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved. 
** This software is free to use and modify at your own risk.
** 
** NAME   : import_demo.sql
**
** DESCRIPTION
**   Call a PL/SQL package function to:
**     Load CSV data into the staging table IMPORTCSV
**     Validate the data, recording all errors in table IMPORTERROR
**     If no errors
**       Load the imported data into the demo table
**       Move the CSV file to the processed directory
**     Else if errors found
**       Move the CSV file to the error directory
**       Exit with an error status
** 
**------------------------------------------------------------------------------------------------------------------------------
** MODIFICATION HISTORY
**
** Date         Name          Description
**------------------------------------------------------------------------------------------------------------------------------
** 24/07/2022   Ian Bond      Created
** 24/05/2026   Ian Bond      Note that there is no explicit commit after the PL/SQL function import.demo_imp returns.
**                            The program relies on the SQL*PLUS parameter EXITCOMMIT being set to ON.
**                            When SQL*Plus exits, if EXITCOMMIT is ON a COMMIT is issued, otherwise a ROLLBACK is issued.
** 28/11/2026   Ian Bond      Explicitly finalise all transactions and return import status.
*/

SET SERVEROUTPUT ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
VARIABLE import_status NUMBER
DECLARE
  v_filename VARCHAR2(100) := '&1';
  v_result BOOLEAN;
BEGIN
  :import_status := 1;
  util_admin.log_message('Data Import from file: '||v_filename);
  v_result := import.demo_imp(v_filename);
  IF v_result THEN
    COMMIT;  /* Commit new demo data before reporting success. */
    :import_status := 0;
    util_admin.log_message('Success!');
  ELSE
    /* DEMO_IMP has rejected the data or rolled back its failed changes. */
    util_admin.log_message('Demo import failed. View errors in IMPORTERROR for file '||v_filename,
                           NULL,'IMPORT_DEMO.SQL','B','E');
    COMMIT;  /* Retain diagnostics and staging cleanup. */
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;  /* Do not commit unknown pending business changes. */
    :import_status := 1;
    util_admin.log_message('Unexpected error importing file '||v_filename,SQLERRM,'IMPORT_DEMO.SQL','B','E');
    COMMIT;  /* Retain diagnostics written after rollback. */
END;
/
EXIT :import_status ROLLBACK
