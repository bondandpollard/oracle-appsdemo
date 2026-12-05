/*
** Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved. 
** This software is free to use and modify at your own risk.
** 
** NAME   : import_demo.sql
**
** DESCRIPTION
**   Call IMPORT.DEMO_IMP with the CSV filename supplied as parameter 1.
**   The function loads the file into IMPORTCSV and validates the data,
**   recording validation errors in IMPORTERROR.
**   On success, it loads the DEMO table, deletes matching old errors
**   and staging rows, and moves the CSV file to the processed directory.
**   If the function returns TRUE, commit the imported data and report success.
**   If it returns FALSE, log the failure and commit retained diagnostics and
**   staging cleanup. The function attempts to move a failed file to the error
**   directory if appropriate.
**   On an unexpected exception, roll back pending changes and log and commit
**   the diagnostic.
**
**   Import exit statuses:
**     0 - Import committed successfully.
**     1 - Import failed.
**   SQL*Plus SQL and operating system errors exit with FAILURE and ROLLBACK.
**   Transactions are finalised explicitly; EXIT does not commit pending changes.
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
** 05/12/2026   Ian Bond      Update description to reflect current import and exit status handling.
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
