-- PLSQL_CONSTANTS regression tests. Run as APPSDEMO in a fresh test session.
-- No database fixtures or files are created.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
PROMPT PLSQL_CONSTANTS regression tests
DECLARE
  l_pass PLS_INTEGER := 0;
  l_fail PLS_INTEGER := 0;
  l_maxvarchar2_t plsql_constants.maxvarchar2_t;
  l_filenamelength_t plsql_constants.filenamelength_t;
  l_csvfieldlength_t plsql_constants.csvfieldlength_t;
  l_dirdelimlength_t plsql_constants.dirdelimlength_t;
  l_csvfielddelim_t plsql_constants.csvfielddelim_t;
  PROCEDURE assert_true(p_name VARCHAR2, p_ok BOOLEAN) IS
  BEGIN
    IF p_ok THEN
      l_pass := l_pass + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      l_fail := l_fail + 1;
      dbms_output.put_line('FAIL: ' || p_name);
    END IF;
  END;
BEGIN
  assert_true('MONDAY', plsql_constants.monday = 1);
  assert_true('TUESDAY', plsql_constants.tuesday = 2);
  assert_true('WEDNESDAY', plsql_constants.wednesday = 3);
  assert_true('THURSDAY', plsql_constants.thursday = 4);
  assert_true('FRIDAY', plsql_constants.friday = 5);
  assert_true('SATURDAY', plsql_constants.saturday = 6);
  assert_true('SUNDAY', plsql_constants.sunday = 7);
  assert_true('MAX_ARRAYSIZE', plsql_constants.max_arraysize = 32767);
  assert_true('MAX_LINESIZE', plsql_constants.max_linesize = 32767);
  assert_true('SEVERITY_INFO', plsql_constants.severity_info = 'I');
  assert_true('SEVERITY_ERROR', plsql_constants.severity_error = 'E');
  assert_true('SEVERITY_WARN', plsql_constants.severity_warn = 'W');
  assert_true('IMPORT_DIRECTORY', plsql_constants.import_directory = 'DATA_IN');
  assert_true('IMPORT_ERROR_DIR', plsql_constants.import_error_dir = 'DATA_IN_ERROR');
  assert_true('IMPORT_PROCESSED_DIR', plsql_constants.import_processed_dir = 'DATA_IN_PROCESSED');
  assert_true('EXPORT_DIRECTORY', plsql_constants.export_directory = 'DATA_OUT');
  assert_true('BACKSLASH', plsql_constants.backslash = CHR(92));
  assert_true('DIRECTORY_DELIMITER', plsql_constants.directory_delimiter = CHR(92));
  assert_true('CSV_DELIMITER', plsql_constants.csv_delimiter = ',');
  assert_true('DOUBLE_QUOTE', plsql_constants.double_quote = '"');
  assert_true('NEWLINE', plsql_constants.newline = CHR(10));
  assert_true('NEWLINE_STRING', plsql_constants.newline_string = CHR(92) || 'n');
  assert_true('CARRIAGE_RETURN', plsql_constants.carriage_return = CHR(13));
  assert_true('CARRIAGE_RETURN_STRING', plsql_constants.carriage_return_string = CHR(92) || 'r');
  assert_true('TAB', plsql_constants.tab = CHR(9));
  assert_true('TAB_STRING', plsql_constants.tab_string = CHR(92) || 't');

  -- Check all five subtypes accept their documented maximum length.
  l_maxvarchar2_t := RPAD('X', 32767, 'X');
  assert_true('MAXVARCHAR2_T maximum length', LENGTH(l_maxvarchar2_t) = 32767);
  l_filenamelength_t := RPAD('X', 255, 'X');
  assert_true('FILENAMELENGTH_T maximum length', LENGTH(l_filenamelength_t) = 255);
  BEGIN
    l_filenamelength_t := RPAD('X', 256, 'X');
    assert_true('FILENAMELENGTH_T rejects overflow', FALSE);
  EXCEPTION
    WHEN VALUE_ERROR THEN
      assert_true('FILENAMELENGTH_T rejects overflow', TRUE);
  END;
  l_csvfieldlength_t := RPAD('X', 255, 'X');
  assert_true('CSVFIELDLENGTH_T maximum length', LENGTH(l_csvfieldlength_t) = 255);
  BEGIN
    l_csvfieldlength_t := RPAD('X', 256, 'X');
    assert_true('CSVFIELDLENGTH_T rejects overflow', FALSE);
  EXCEPTION
    WHEN VALUE_ERROR THEN
      assert_true('CSVFIELDLENGTH_T rejects overflow', TRUE);
  END;
  l_dirdelimlength_t := RPAD('X', 1, 'X');
  assert_true('DIRDELIMLENGTH_T maximum length', LENGTH(l_dirdelimlength_t) = 1);
  BEGIN
    l_dirdelimlength_t := RPAD('X', 2, 'X');
    assert_true('DIRDELIMLENGTH_T rejects overflow', FALSE);
  EXCEPTION
    WHEN VALUE_ERROR THEN
      assert_true('DIRDELIMLENGTH_T rejects overflow', TRUE);
  END;
  l_csvfielddelim_t := RPAD('X', 1, 'X');
  assert_true('CSVFIELDDELIM_T maximum length', LENGTH(l_csvfielddelim_t) = 1);
  BEGIN
    l_csvfielddelim_t := RPAD('X', 2, 'X');
    assert_true('CSVFIELDDELIM_T rejects overflow', FALSE);
  EXCEPTION
    WHEN VALUE_ERROR THEN
      assert_true('CSVFIELDDELIM_T rejects overflow', TRUE);
  END;
  dbms_output.put_line('PLSQL_CONSTANTS tests: ' || l_pass || ' passed, ' || l_fail || ' failed');
  IF l_fail > 0 THEN
    raise_application_error(-20099, 'PLSQL_CONSTANTS regression tests failed.');
  END IF;
END;
/
ROLLBACK;
