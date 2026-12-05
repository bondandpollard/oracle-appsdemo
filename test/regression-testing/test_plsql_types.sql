-- PLSQL_TYPES regression tests. Run as APPSDEMO in a fresh test session.
-- No database fixtures or files are created.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
PROMPT PLSQL_TYPES regression tests
DECLARE
  l_pass PLS_INTEGER := 0;
  l_fail PLS_INTEGER := 0;
  l_numbers plsql_types.t_number_array := plsql_types.t_number_array();
  l_null_numbers plsql_types.t_number_array;
  l_row plsql_types.t_frequency_row;
  l_freq plsql_types.t_frequency_table := plsql_types.t_frequency_table();
  l_modes plsql_types.t_num_table := plsql_types.t_num_table();
  l_summary plsql_types.t_stats_summary;
  l_result plsql_types.t_stats_result;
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
  assert_true('Uninitialised number array is NULL', l_null_numbers IS NULL);
  assert_true('Initialised number array is empty', l_numbers.COUNT = 0);
  assert_true('Number array limit', l_numbers.LIMIT = 32767);
  l_numbers := plsql_types.t_number_array(-2.5, NULL, 7);
  assert_true('Number array count', l_numbers.COUNT = 3);
  assert_true('Number array bounds', l_numbers.FIRST = 1 AND l_numbers.LAST = 3);
  assert_true('Number array values', l_numbers(1) = -2.5 AND l_numbers(2) IS NULL AND l_numbers(3) = 7);
  l_numbers.EXTEND;
  l_numbers(4) := 8;
  assert_true('Number array extend', l_numbers.COUNT = 4 AND l_numbers(4) = 8);
  l_numbers.TRIM;
  assert_true('Number array trim', l_numbers.COUNT = 3);

  l_row.key := 2.5;
  l_row.frequency := 3;
  assert_true('Frequency row key', l_row.key = 2.5);
  assert_true('Frequency row count', l_row.frequency = 3);
  assert_true('Empty frequency table', l_freq.COUNT = 0);
  l_freq.EXTEND(2);
  l_freq(1) := l_row;
  l_freq(2).key := 4.5;
  l_freq(2).frequency := 3;
  assert_true('Frequency table count', l_freq.COUNT = 2);
  assert_true('Frequency table first record', l_freq(1).key = 2.5 AND l_freq(1).frequency = 3);
  assert_true('Frequency table second record', l_freq(2).key = 4.5 AND l_freq(2).frequency = 3);

  assert_true('Empty mode collection', l_modes.COUNT = 0);
  l_modes := plsql_types.t_num_table(2.5, 4.5);
  assert_true('Multiple mode values', l_modes.COUNT = 2 AND l_modes(1) = 2.5 AND l_modes(2) = 4.5);
  l_modes.EXTEND;
  l_modes(3) := NULL;
  assert_true('Number table permits NULL', l_modes.COUNT = 3 AND l_modes(3) IS NULL);
  l_modes.TRIM;
  assert_true('Number table trim', l_modes.COUNT = 2);

  -- Check the shared record interface, not the STATS algorithms.
  l_summary.sum_values := 21;
  l_summary.n_total := 6;
  l_summary.distinct_n := 2;
  l_summary.mean := 3.5;
  l_summary.median := 3.5;
  l_summary.mode_values := l_modes;
  l_summary.lowest := 2.5;
  l_summary.highest := 4.5;
  l_summary.range := 2;
  l_summary.variance_pop := 1;
  l_summary.variance_samp := 1.2;
  l_summary.stddev_pop := 1;
  l_summary.stddev_samp := SQRT(1.2);
  l_summary.iqr := 2;
  l_result.stats := l_summary;
  l_result.freq_tbl := l_freq;
  assert_true('Composite stats sum_values', l_result.stats.sum_values = 21);
  assert_true('Composite stats n_total', l_result.stats.n_total = 6);
  assert_true('Composite stats distinct_n', l_result.stats.distinct_n = 2);
  assert_true('Composite stats mean', l_result.stats.mean = 3.5);
  assert_true('Composite stats median', l_result.stats.median = 3.5);
  assert_true('Composite stats mode_values', l_result.stats.mode_values.COUNT = 2 AND l_result.stats.mode_values(1) = 2.5 AND l_result.stats.mode_values(2) = 4.5);
  assert_true('Composite stats lowest', l_result.stats.lowest = 2.5);
  assert_true('Composite stats highest', l_result.stats.highest = 4.5);
  assert_true('Composite stats range', l_result.stats.range = 2);
  assert_true('Composite stats variance_pop', l_result.stats.variance_pop = 1);
  assert_true('Composite stats variance_samp', l_result.stats.variance_samp = 1.2);
  assert_true('Composite stats stddev_pop', l_result.stats.stddev_pop = 1);
  assert_true('Composite stats stddev_samp', l_result.stats.stddev_samp = SQRT(1.2));
  assert_true('Composite stats iqr', l_result.stats.iqr = 2);
  assert_true('Composite frequency table', l_result.freq_tbl.COUNT = 2 AND
    l_result.freq_tbl(1).key = 2.5 AND l_result.freq_tbl(1).frequency = 3 AND
    l_result.freq_tbl(2).key = 4.5 AND l_result.freq_tbl(2).frequency = 3);
  dbms_output.put_line('PLSQL_TYPES tests: ' || l_pass || ' passed, ' || l_fail || ' failed');
  IF l_fail > 0 THEN
    raise_application_error(-20099, 'PLSQL_TYPES regression tests failed.');
  END IF;
END;
/
ROLLBACK;
