-- STATS regression tests. Run as APPSDEMO on a test installation (F5).
-- Use a clean session: the final ROLLBACK also rolls back any pending work.
-- Invalid-input cases deliberately produce diagnostic messages.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
  v_result plsql_types.t_stats_result;
  v_freq plsql_types.t_frequency_table;
  v_modes plsql_types.t_num_table;
  v_empty plsql_types.t_number_array := plsql_types.t_number_array();
  v_null_array plsql_types.t_number_array;
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;

  PROCEDURE check_number(p_name VARCHAR2, p_actual NUMBER, p_expected NUMBER) IS
  BEGIN
    IF (p_actual IS NULL AND p_expected IS NULL) OR
       (p_actual IS NOT NULL AND p_expected IS NOT NULL AND
        ABS(p_actual - p_expected) <= 1e-10) THEN
      v_pass := v_pass + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      v_fail := v_fail + 1;
      dbms_output.put_line('FAIL: ' || p_name || ' expected ' ||
        NVL(TO_CHAR(p_expected),'NULL') || ' got ' || NVL(TO_CHAR(p_actual),'NULL'));
    END IF;
  END;
BEGIN
  -- Published Blog 11 example.
  v_result := stats.get_stats_list('1,3,1,2,1,5,9,1,7,3,2');
  check_number('blog sum', v_result.stats.sum_values, 35);
  check_number('blog count', v_result.stats.n_total, 11);
  check_number('blog distinct count', v_result.stats.distinct_n, 6);
  check_number('blog mean', v_result.stats.mean, 35/11);
  check_number('blog median', v_result.stats.median, 2);
  check_number('blog mode count', v_result.stats.mode_values.COUNT, 1);
  check_number('blog mode', v_result.stats.mode_values(1), 1);
  check_number('blog minimum', v_result.stats.lowest, 1);
  check_number('blog maximum', v_result.stats.highest, 9);
  check_number('blog range', v_result.stats.range, 8);
  check_number('blog population variance', v_result.stats.variance_pop, 810/121);
  check_number('blog sample variance', v_result.stats.variance_samp, 81/11);
  check_number('blog population stddev', v_result.stats.stddev_pop, SQRT(810/121));
  check_number('blog sample stddev', v_result.stats.stddev_samp, SQRT(81/11));
  check_number('blog IQR', v_result.stats.iqr, 3);
  check_number('blog discrete percentile', stats.percentile_disc(v_result.freq_tbl, .66), 3);
  check_number('blog continuous percentile', stats.percentile_cont(v_result.freq_tbl, .66), 3);

  -- Actual regression for the missing RETURN in GET_STATS_LIST.
  v_result := stats.get_stats_list(NULL);
  check_number('NULL list returns failure record', v_result.stats.sum_values, NULL);
  v_result := stats.get_stats_list('');
  check_number('empty string returns failure record', v_result.stats.sum_values, NULL);
  v_result := stats.get_stats_list('1,bad,2');
  check_number('non-numeric list rejected', v_result.stats.sum_values, NULL);
  v_result := stats.get_stats_array(v_null_array);
  check_number('uninitialised array rejected', v_result.stats.sum_values, NULL);
  v_result := stats.get_stats_array(v_empty);
  check_number('empty array rejected', v_result.stats.sum_values, NULL);
  v_result := stats.get_stats_array(plsql_types.t_number_array(1,NULL,2));
  check_number('NULL observation rejected', v_result.stats.sum_values, NULL);
  v_result := stats.get_stats_project(NULL);
  check_number('NULL project rejected', v_result.stats.sum_values, NULL);

  -- Negative and fractional observations; unsorted input; tied modes.
  v_result := stats.get_stats_array(plsql_types.t_number_array(3.5,-2.5,0.5,3.5,-2.5));
  v_freq := v_result.freq_tbl;
  check_number('fractional sum', v_result.stats.sum_values, 2.5);
  check_number('fractional count', v_result.stats.n_total, 5);
  check_number('fractional distinct count', v_result.stats.distinct_n, 3);
  check_number('fractional mean', v_result.stats.mean, .5);
  check_number('fractional median', v_result.stats.median, .5);
  check_number('fractional mode count', v_result.stats.mode_values.COUNT, 2);
  check_number('fractional first mode', v_result.stats.mode_values(1), -2.5);
  check_number('fractional second mode', v_result.stats.mode_values(2), 3.5);
  check_number('fractional population variance', v_result.stats.variance_pop, 7.2);
  check_number('fractional sample variance', v_result.stats.variance_samp, 9);
  check_number('fractional IQR', v_result.stats.iqr, 6);
  check_number('discrete percentile 0', stats.percentile_disc(v_freq, 0), -2.5);
  check_number('discrete percentile 1', stats.percentile_disc(v_freq, 1), 3.5);
  check_number('continuous percentile 0', stats.percentile_cont(v_freq, 0), -2.5);
  check_number('continuous percentile 1', stats.percentile_cont(v_freq, 1), 3.5);
  check_number('discrete fractional observed value', stats.percentile_disc(v_freq, .2), -2.5);
  check_number('continuous interpolation', stats.percentile_cont(v_freq, .375), -1);
  check_number('discrete percentile below 0', stats.percentile_disc(v_freq, -.01), NULL);
  check_number('discrete percentile above 1', stats.percentile_disc(v_freq, 1.01), NULL);
  check_number('discrete percentile NULL', stats.percentile_disc(v_freq, NULL), NULL);
  check_number('continuous percentile below 0', stats.percentile_cont(v_freq, -.01), NULL);
  check_number('continuous percentile above 1', stats.percentile_cont(v_freq, 1.01), NULL);
  check_number('continuous percentile NULL', stats.percentile_cont(v_freq, NULL), NULL);
  check_number('first rank', stats.value_at_rank(v_freq, 1), -2.5);
  check_number('last rank', stats.value_at_rank(v_freq, 5), 3.5);
  check_number('rank above N existing fallback', stats.value_at_rank(v_freq, 6), 3.5);

  -- Single observation and even-sized collection.
  v_result := stats.get_stats(plsql_types.t_number_array(2.5));
  check_number('single observation median', v_result.stats.median, 2.5);
  check_number('single observation population variance', v_result.stats.variance_pop, 0);
  check_number('single observation sample variance', v_result.stats.variance_samp, NULL);
  check_number('single observation sample stddev', v_result.stats.stddev_samp, NULL);
  check_number('single observation continuous percentile', stats.percentile_cont(v_result.freq_tbl, .75), 2.5);
  check_number('single observation discrete percentile', stats.percentile_disc(v_result.freq_tbl, .75), 2.5);
  v_result := stats.get_stats_array(plsql_types.t_number_array(4,1,3,2));
  check_number('even count median', v_result.stats.median, 2.5);
  check_number('median array', stats.median_array(plsql_types.t_number_array(1,2,3,4)), 2.5);
  check_number('median list sorts', stats.median('4,1,3,2'), 2.5);

  dbms_output.put_line('STATS tests: ' || v_pass || ' passed, ' || v_fail || ' failed');
  IF v_fail > 0 THEN
    raise_application_error(-20099, 'STATS regression tests failed.');
  END IF;
END;
/
ROLLBACK;
