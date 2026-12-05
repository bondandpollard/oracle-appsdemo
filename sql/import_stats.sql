/*
** Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved.  
** This software is free to use and modify at your own risk.
**
** NAME   : import_stats.sql
**
** DESCRIPTION
**   Call IMPORT.STATS_IMP with the CSV filename supplied as parameter 1.
**   The function loads the file into IMPORTCSV and validates the data,
**   recording validation errors in IMPORTERROR.
**   On success, it loads the STATS_PROJECT and STATS_DATA tables, deletes matching old errors
**   and staging rows, and moves the CSV file to the processed directory.
**   If the function returns a non-NULL IMPORT.TB_PROJECT collection:
**     Log the input filename and each new project ID, then commit the import.
**     Calculate statistics and export a CSV report for each project.
**   If the function returns NULL, log the failure and commit retained diagnostics
**   and staging cleanup. The function attempts to move a failed file to the
**   error directory if appropriate.
**   On an unexpected exception, roll back pending changes and log and commit
**   the diagnostic. An already committed import is not rolled back.
**
**   Import exit statuses:
**     0 - Import committed and all statistics reports produced.
**     1 - Import failed before commit.
**     2 - Import committed but statistics output incomplete; use the logged
**         project IDs to recover output. Do not re-import the file.
**   SQL*Plus SQL and operating system errors exit with FAILURE and ROLLBACK.
**   Transactions are finalised explicitly; EXIT does not commit pending changes.
** 
**------------------------------------------------------------------------------------------------------------------------------
** MODIFICATION HISTORY
**
** Date         Name          Description
**------------------------------------------------------------------------------------------------------------------------------
** 10/03/2026   Ian Bond      Created
** 24/03/2026   Ian Bond      Create CSV files for multiple imported projects
** 14/05/2026   Ian Bond      Function export.stats renamed to export.stats_export to avoid conflict with stats package
**                            Statistic functions moved from util_numeric to stats package.
**                            Types moved to plsql_types.
** 24/05/2026   Ian Bond      Add explicit COMMIT if PL/SQL function import.stats_imp returns with tb_project_id_tbl not NULL
**                            (import OK, table of new projects returned).
**                            Do not rely on SQL*Plus EXITCOMMIT parameter being set to ON.
** 28/11/2026   Ian Bond      Explicit transaction and exit status; distinguish import from output failure.
** 05/12/2026   Ian Bond      Update description to reflect current import and exit status handling.
*/

SET SERVEROUTPUT ON
WHENEVER OSERROR EXIT FAILURE ROLLBACK
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
VARIABLE import_status NUMBER
DECLARE
  v_filename plsql_constants.filenamelength_t := '&1';
  v_csv_fname plsql_constants.filenamelength_t;
  v_stats_result plsql_types.t_stats_result := plsql_types.t_stats_result();
  tb_project_id_tbl import.tb_project := import.tb_project();
  v_project_id stats_project.stats_project_id%TYPE;
  v_import_committed BOOLEAN := FALSE;
  v_stage VARCHAR2(40) := 'Import';
  e_get_stats_error EXCEPTION;
  e_export_stats_error EXCEPTION;
BEGIN
  :import_status := 1;
  util_admin.log_message('Data Import from file: '||v_filename);

  tb_project_id_tbl := import.stats_imp(v_filename);

  IF tb_project_id_tbl IS NOT NULL THEN
    -- Record every project ID with the input filename before committing,
    -- so output can be recovered without importing the file again.
    FOR i IN 1 .. tb_project_id_tbl.COUNT LOOP
      util_admin.log_message('File '||v_filename||' imported Project ID ['||
                             TO_CHAR(tb_project_id_tbl(i))||']',
                             NULL,'IMPORT_STATS.SQL','B','I');
    END LOOP;

    COMMIT;  /* Commit project data and its recovery diagnostics. */
    v_import_committed := TRUE;
    :import_status := 2;  /* Import committed; output not yet complete. */

    FOR i IN 1 .. tb_project_id_tbl.COUNT LOOP
      v_project_id := tb_project_id_tbl(i);

      v_stage := 'STATS.GET_STATS_PROJECT';
      v_stats_result := stats.get_stats_project(v_project_id);
      IF v_stats_result.stats.sum_values IS NULL THEN
        RAISE e_get_stats_error;
      END IF;

      v_stage := 'EXPORT.PROJECT_STATS';
      v_csv_fname := export.project_stats(v_project_id,v_stats_result);
      IF v_csv_fname IS NULL THEN
        RAISE e_export_stats_error;
      END IF;

      util_admin.log_message('Statistics for Project ID ['||TO_CHAR(v_project_id)||
                             '] exported to file: '||v_csv_fname,
                             NULL,'IMPORT_STATS.SQL','B','I');
      COMMIT;  /* Retain each completed output diagnostic. */
    END LOOP;

    :import_status := 0;
    util_admin.log_message('Success!');
  ELSE
    -- STATS_IMP has rejected the file or rolled back its failed changes.
    util_admin.log_message('Import failed (IMPORT.STATS_IMP). View errors in IMPORTERROR for file: '||
                           v_filename,NULL,'IMPORT_STATS.SQL','B','E');
    COMMIT;  /* Retain failure diagnostics. */
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;  /* Does not undo the earlier committed import. */
    IF v_import_committed THEN
      :import_status := 2;
      util_admin.log_message('Project data committed; output incomplete for file '||v_filename||
                             ', Project ID ['||TO_CHAR(v_project_id)||'], stage '||v_stage||'. Do not re-import.',
                             SQLERRM,'IMPORT_STATS.SQL','B','E');
    ELSE
      :import_status := 1;
      util_admin.log_message('Unexpected error importing file '||v_filename,
                             SQLERRM,'IMPORT_STATS.SQL','B','E');
    END IF;
    COMMIT;  /* Retain diagnostic written after rollback. */
END;
/
EXIT :import_status ROLLBACK
