/*
** Copyright (c) 2022 Bond & Pollard Ltd. All rights reserved.  
** This software is free to use and modify at your own risk.
**
** NAME   : import_stats.sql
**
** DESCRIPTION
**   Call a PL/SQL package function to:
**     Load statistics data from CSV file into the staging table IMPORTCSV
**     Validate the data, recording all errors in table IMPORTERROR
**     If no errors
**       Load the imported data into the STATS_DATA table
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
** 10/03/2026   Ian Bond      Created
** 24/03/2026   Ian Bond      Create CSV files for multiple imported projects
** 14/05/2026   Ian Bond      Function export.stats renamed to export.stats_export to avoid conflict with stats package
**                            Statistic functions moved from util_numeric to stats package.
**                            Types moved to plsql_types.
** 24/05/2026   Ian Bond      Add explicit COMMIT if PL/SQL function import.stats_imp returns with tb_project_id_tbl not NULL
**                            (import OK, table of new projects returned).
**                            Do not rely on SQL*Plus EXITCOMMIT parameter being set to ON.
** 28/11/2026   Ian Bond      Explicit transaction and exit status; distinguish import from output failure.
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
