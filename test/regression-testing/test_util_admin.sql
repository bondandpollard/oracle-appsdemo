-- UTIL_ADMIN regression tests. Run as APPSDEMO in a fresh test session.
-- No input prompts. APPLOG inserts are rolled back; identity values may advance.
-- DBMS_OUTPUT messages are captured and checked before reporting results.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  TYPE t_results IS TABLE OF VARCHAR2(4000) INDEX BY PLS_INTEGER;
  l_results t_results;
  l_pass PLS_INTEGER := 0;
  l_fail PLS_INTEGER := 0;
  l_tag VARCHAR2(60) := 'REG_ADMIN_' || RAWTOHEX(SYS_GUID());
  l_line VARCHAR2(32767);
  l_output VARCHAR2(32767);
  l_status INTEGER;
  l_lines PLS_INTEGER;
  l_count NUMBER;
  l_row applog%ROWTYPE;
  l_before TIMESTAMP;
  l_after TIMESTAMP;

  PROCEDURE assert_true(p_name VARCHAR2, p_ok BOOLEAN) IS
  BEGIN
    IF p_ok THEN
      l_pass := l_pass + 1;
      l_results(l_pass + l_fail) := 'PASS: ' || p_name;
    ELSE
      l_fail := l_fail + 1;
      l_results(l_pass + l_fail) := 'FAIL: ' || p_name;
    END IF;
  END;

  PROCEDURE capture_output IS
  BEGIN
    l_output := NULL;
    l_lines := 0;
    LOOP
      dbms_output.get_line(l_line, l_status);
      EXIT WHEN l_status <> 0;
      l_lines := l_lines + 1;
      l_output := l_output || l_line || CHR(10);
    END LOOP;
  END;

  FUNCTION row_count(p_suffix VARCHAR2) RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM applog WHERE message = l_tag || p_suffix;
    RETURN l_n;
  END;

  PROCEDURE read_row(p_suffix VARCHAR2) IS
  BEGIN
    SELECT * INTO l_row FROM applog WHERE message = l_tag || p_suffix;
  EXCEPTION
    WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
      -- Reset all fields to NULL, so subsequent assertions report failures.
      SELECT NULL, NULL, NULL, NULL, NULL, NULL, NULL INTO
        l_row.recid, l_row.message, l_row.logged_at, l_row.user_name,
        l_row.applog_sqlerrm, l_row.program_name, l_row.severity FROM dual;
  END;
BEGIN
  SAVEPOINT admin_regression;
  capture_output;

  assert_true('Current database user', util_admin.get_user = SYS_CONTEXT('USERENV','CURRENT_USER'));
  FOR s IN (SELECT severity, severity_desc FROM appseverity WHERE severity IN ('I','W','E') ORDER BY severity) LOOP
    assert_true('Severity description ' || s.severity,
      util_admin.severity_desc(s.severity) = s.severity_desc AND s.severity_desc IS NOT NULL);
  END LOOP;
  SELECT COUNT(*) INTO l_count FROM appseverity WHERE severity IN ('I','W','E');
  assert_true('Three standard severity codes installed', l_count = 3);
  capture_output;
  assert_true('Invalid severity lookup', util_admin.severity_desc('?') = 'NOT FOUND');
  capture_output;
  assert_true('Invalid lookup diagnostic', l_lines = 1 AND INSTR(l_output,'No description found on APPSEVERITY') > 0);
  assert_true('NULL severity lookup', util_admin.severity_desc(NULL) = 'NOT FOUND');
  capture_output;

  util_admin.log_message(l_tag || '_brief');
  capture_output;
  assert_true('Brief screen message', l_lines = 1 AND l_output = l_tag || '_brief' || CHR(10));
  assert_true('Brief message not stored', row_count('_brief') = 0);
  util_admin.log_message();
  capture_output;
  assert_true('All NULL parameters print blank line', l_lines = 1 AND l_output = CHR(10));

  util_admin.log_message(l_tag || '_screen', 'Example error', 'REG_TEST', 'S', 'W');
  capture_output;
  assert_true('Screen mode prints verbose message', l_lines = 1 AND INSTR(l_output,l_tag || '_screen') > 0);
  assert_true('Screen mode includes program', INSTR(l_output,'from program REG_TEST') > 0);
  assert_true('Screen mode includes mode', INSTR(l_output,'[Log mode is S]') > 0);
  assert_true('Screen mode includes error text', INSTR(l_output,'SQLERRM is Example error') > 0);
  assert_true('Screen mode not stored', row_count('_screen') = 0);

  util_admin.log_message(l_tag || '_off', NULL, NULL, 'X', 'I');
  capture_output;
  assert_true('Disabled mode prints nothing', l_lines = 0);
  assert_true('Disabled mode stores nothing', row_count('_off') = 0);

  l_before := LOCALTIMESTAMP;
  util_admin.log_message(l_tag || '_file', NULL, NULL, 'F', NULL);
  l_after := LOCALTIMESTAMP;
  capture_output;
  assert_true('File mode prints nothing', l_lines = 0);
  assert_true('File mode inserts one row', row_count('_file') = 1);
  read_row('_file');
  assert_true('Default severity I', l_row.severity = 'I');
  assert_true('Default program name', l_row.program_name = 'Not Named');
  assert_true('Default SQLERRM', l_row.applog_sqlerrm = 'No SQLERRM');
  assert_true('Logged user', l_row.user_name = SYS_CONTEXT('USERENV','CURRENT_USER'));
  assert_true('Logged timestamp', l_row.logged_at BETWEEN l_before AND l_after);

  util_admin.log_message(l_tag || '_both', 'Test error', 'REG_TEST', 'B', 'E');
  capture_output;
  assert_true('Both mode prints message', l_lines = 1 AND INSTR(l_output,l_tag || '_both') > 0);
  assert_true('Both mode inserts one row', row_count('_both') = 1);
  read_row('_both');
  assert_true('Explicit severity E', l_row.severity = 'E');
  assert_true('Explicit program name', l_row.program_name = 'REG_TEST');
  assert_true('Explicit SQLERRM', l_row.applog_sqlerrm = 'Test error');

  util_admin.log_message(l_tag || '_lower', NULL, 'REG_TEST', 'file', 'Warning');
  capture_output;
  assert_true('Mode uses uppercase first character', l_lines = 0 AND row_count('_lower') = 1);
  read_row('_lower');
  assert_true('Severity uses first character', l_row.severity = 'W');

  util_admin.log_message(l_tag || '_badmode', NULL, NULL, '?', 'I');
  capture_output;
  assert_true('Invalid mode diagnostic', INSTR(l_output,'Invalid Log Mode') > 0);
  assert_true('Invalid mode defaults to screen', INSTR(l_output,'[Log mode is S]') > 0 AND row_count('_badmode') = 0);

  util_admin.log_message(l_tag || '_badseverity', NULL, NULL, 'F', '?');
  capture_output;
  assert_true('Invalid severity diagnostic in file mode', INSTR(l_output,'Invalid Severity') > 0);
  assert_true('Invalid severity still inserts one row', row_count('_badseverity') = 1);
  read_row('_badseverity');
  assert_true('Invalid severity defaults to I', l_row.severity = 'I');

  util_admin.log_message(l_tag || '_badsev_off', NULL, NULL, 'X', '?');
  capture_output;
  assert_true('Invalid severity diagnostic in disabled mode', INSTR(l_output,'Invalid Severity') > 0);
  assert_true('Disabled mode still stores nothing', row_count('_badsev_off') = 0);

  SELECT COUNT(*) INTO l_count FROM applog WHERE SUBSTR(message,1,LENGTH(l_tag)) = l_tag;
  assert_true('Exactly four temporary log rows', l_count = 4);
  ROLLBACK TO admin_regression;
  SELECT COUNT(*) INTO l_count FROM applog WHERE SUBSTR(message,1,LENGTH(l_tag)) = l_tag;
  assert_true('Temporary log rows rolled back', l_count = 0);

  dbms_output.put_line('UTIL_ADMIN regression tests');
  FOR i IN 1 .. l_results.COUNT LOOP
    dbms_output.put_line(l_results(i));
  END LOOP;
  dbms_output.put_line('UTIL_ADMIN tests: ' || l_pass || ' passed, ' || l_fail || ' failed');
  IF l_fail > 0 THEN
    raise_application_error(-20099,'UTIL_ADMIN regression tests failed.');
  END IF;
  dbms_output.put_line('Temporary log data rolled back.');
END;
/
ROLLBACK;
