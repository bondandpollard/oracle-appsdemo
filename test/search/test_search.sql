-- SEARCH acceptance tests. Run as APPSDEMO on a test installation (SQL Developer F5 or SQL*Plus).
-- Expected invalid-input cases deliberately emit diagnostic messages.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
  a plsql_types.t_number_array := plsql_types.t_number_array(1,1,2,2,2,3,4,4,4,4,5,6,8);
  s VARCHAR2(100) := '1,1,2,2,2,3,4,4,4,4,5,6,8';
  empty_a plsql_types.t_number_array := plsql_types.t_number_array();
  null_a plsql_types.t_number_array;
  null_el plsql_types.t_number_array := plsql_types.t_number_array(1,NULL,4);
  u plsql_types.t_number_array := plsql_types.t_number_array(3,1,3,2);
  single_a plsql_types.t_number_array := plsql_types.t_number_array(4);
  same_a plsql_types.t_number_array := plsql_types.t_number_array(4,4,4);
  fractional_a plsql_types.t_number_array := plsql_types.t_number_array(-2,-1.5,0,1.5);
  dedup plsql_types.t_number_array;
  v_stats plsql_types.t_stats_result;
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;
  PROCEDURE check_number(p_name VARCHAR2, p_actual NUMBER, p_expected NUMBER) IS
  BEGIN
    IF (p_actual IS NULL AND p_expected IS NULL) OR p_actual = p_expected THEN
      v_pass := v_pass + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      v_fail := v_fail + 1;
      dbms_output.put_line('FAIL: ' || p_name || ' expected ' || NVL(TO_CHAR(p_expected),'NULL') || ' got ' || NVL(TO_CHAR(p_actual),'NULL'));
    END IF;
  END;
  FUNCTION bool_number(p_value BOOLEAN) RETURN NUMBER IS
  BEGIN
    IF p_value IS NULL THEN RETURN NULL; ELSIF p_value THEN RETURN 1; ELSE RETURN 0; END IF;
  END;
BEGIN
  check_number('binary_search array', search.binary_search_array(8, a), 13);
  check_number('binary_search list', search.binary_search(8, s), 13);
  check_number('binary_rank array', search.binary_rank_array(4, a), 6);
  check_number('binary_rank list', search.binary_rank(4, s), 6);
  check_number('binary_search_leftmost array', search.binary_search_leftmost_array(4, a), 7);
  check_number('binary_search_leftmost list', search.binary_search_leftmost(4, s), 7);
  check_number('binary_search_rightmost array', search.binary_search_rightmost_array(4, a), 10);
  check_number('binary_search_rightmost list', search.binary_search_rightmost(4, s), 10);
  check_number('binary_search_predecessor array', search.binary_search_predecessor_array(4, a), 6);
  check_number('binary_search_predecessor list', search.binary_search_predecessor(4, s), 6);
  check_number('binary_search_successor array', search.binary_search_successor_array(4, a), 11);
  check_number('binary_search_successor list', search.binary_search_successor(4, s), 11);
  check_number('binary_search_nearest array', search.binary_search_nearest_array(4, a), 11);
  check_number('binary_search_nearest list', search.binary_search_nearest(4, s), 11);
  check_number('legacy sorts before searching', search.binary_chop_search(2, '3,1,2'), 2);
  check_number('linear array first match', search.search_unsorted_array(3, u), 1);
  check_number('linear list first match', search.search_unsorted(3, '3,1,3,2'), 1);
  check_number('range array duplicates', search.binary_search_range_array(4, 4, a), 4);
  check_number('range list duplicates', search.binary_search_range(4, 4, s), 4);
  check_number('binary_search_leftmost 99 TRUE', search.binary_search_leftmost_array(99, a, TRUE), 0);
  check_number('binary_search_leftmost 99 FALSE', search.binary_search_leftmost_array(99, a, FALSE), 14);
  check_number('binary_search_leftmost -1 FALSE', search.binary_search_leftmost_array(-1, a, FALSE), 1);
  check_number('binary_search_leftmost 7 FALSE', search.binary_search_leftmost_array(7, a, FALSE), 13);
  check_number('binary_search_leftmost 7 TRUE', search.binary_search_leftmost_array(7, a, TRUE), 0);
  check_number('binary_search_leftmost 8 TRUE', search.binary_search_leftmost_array(8, a, TRUE), 13);
  check_number('binary_search_leftmost empty exact', search.binary_search_leftmost_array(4, empty_a, TRUE), 0);
  check_number('binary_search_leftmost empty non-exact', search.binary_search_leftmost_array(4, empty_a, FALSE), 1);
  check_number('binary_search_leftmost null exact flag', search.binary_search_leftmost_array(4, a, NULL), NULL);
  check_number('binary_search_rightmost 99 TRUE', search.binary_search_rightmost_array(99, a, TRUE), 0);
  check_number('binary_search_rightmost 99 FALSE', search.binary_search_rightmost_array(99, a, FALSE), 14);
  check_number('binary_search_rightmost -1 FALSE', search.binary_search_rightmost_array(-1, a, FALSE), 1);
  check_number('binary_search_rightmost 7 FALSE', search.binary_search_rightmost_array(7, a, FALSE), 13);
  check_number('binary_search_rightmost 7 TRUE', search.binary_search_rightmost_array(7, a, TRUE), 0);
  check_number('binary_search_rightmost 8 TRUE', search.binary_search_rightmost_array(8, a, TRUE), 13);
  check_number('binary_search_rightmost empty exact', search.binary_search_rightmost_array(4, empty_a, TRUE), 0);
  check_number('binary_search_rightmost empty non-exact', search.binary_search_rightmost_array(4, empty_a, FALSE), 1);
  check_number('binary_search_rightmost null exact flag', search.binary_search_rightmost_array(4, a, NULL), NULL);
  check_number('binary_search empty', search.binary_search_array(4, empty_a), 0);
  check_number('binary_search null target', search.binary_search_array(NULL, a), NULL);
  check_number('binary_search null array', search.binary_search_array(4, null_a), NULL);
  check_number('binary_search null element', search.binary_search_array(4, null_el), NULL);
  check_number('binary_search unsorted', search.binary_search_array(4, u), NULL);
  check_number('binary_search bad list', search.binary_search(4, 'bad'), NULL);
  check_number('binary_rank empty', search.binary_rank_array(4, empty_a), 0);
  check_number('binary_rank null target', search.binary_rank_array(NULL, a), NULL);
  check_number('binary_rank null array', search.binary_rank_array(4, null_a), NULL);
  check_number('binary_rank null element', search.binary_rank_array(4, null_el), NULL);
  check_number('binary_rank unsorted', search.binary_rank_array(4, u), NULL);
  check_number('binary_rank bad list', search.binary_rank(4, 'bad'), NULL);
  check_number('binary_search_leftmost empty', search.binary_search_leftmost_array(4, empty_a), 0);
  check_number('binary_search_leftmost null target', search.binary_search_leftmost_array(NULL, a), NULL);
  check_number('binary_search_leftmost null array', search.binary_search_leftmost_array(4, null_a), NULL);
  check_number('binary_search_leftmost null element', search.binary_search_leftmost_array(4, null_el), NULL);
  check_number('binary_search_leftmost unsorted', search.binary_search_leftmost_array(4, u), NULL);
  check_number('binary_search_leftmost bad list', search.binary_search_leftmost(4, 'bad'), NULL);
  check_number('binary_search_rightmost empty', search.binary_search_rightmost_array(4, empty_a), 0);
  check_number('binary_search_rightmost null target', search.binary_search_rightmost_array(NULL, a), NULL);
  check_number('binary_search_rightmost null array', search.binary_search_rightmost_array(4, null_a), NULL);
  check_number('binary_search_rightmost null element', search.binary_search_rightmost_array(4, null_el), NULL);
  check_number('binary_search_rightmost unsorted', search.binary_search_rightmost_array(4, u), NULL);
  check_number('binary_search_rightmost bad list', search.binary_search_rightmost(4, 'bad'), NULL);
  check_number('binary_search_predecessor empty', search.binary_search_predecessor_array(4, empty_a), 0);
  check_number('binary_search_predecessor null target', search.binary_search_predecessor_array(NULL, a), NULL);
  check_number('binary_search_predecessor null array', search.binary_search_predecessor_array(4, null_a), NULL);
  check_number('binary_search_predecessor null element', search.binary_search_predecessor_array(4, null_el), NULL);
  check_number('binary_search_predecessor unsorted', search.binary_search_predecessor_array(4, u), NULL);
  check_number('binary_search_predecessor bad list', search.binary_search_predecessor(4, 'bad'), NULL);
  check_number('binary_search_successor empty', search.binary_search_successor_array(4, empty_a), 0);
  check_number('binary_search_successor null target', search.binary_search_successor_array(NULL, a), NULL);
  check_number('binary_search_successor null array', search.binary_search_successor_array(4, null_a), NULL);
  check_number('binary_search_successor null element', search.binary_search_successor_array(4, null_el), NULL);
  check_number('binary_search_successor unsorted', search.binary_search_successor_array(4, u), NULL);
  check_number('binary_search_successor bad list', search.binary_search_successor(4, 'bad'), NULL);
  check_number('binary_search_nearest empty', search.binary_search_nearest_array(4, empty_a), 0);
  check_number('binary_search_nearest null target', search.binary_search_nearest_array(NULL, a), NULL);
  check_number('binary_search_nearest null array', search.binary_search_nearest_array(4, null_a), NULL);
  check_number('binary_search_nearest null element', search.binary_search_nearest_array(4, null_el), NULL);
  check_number('binary_search_nearest unsorted', search.binary_search_nearest_array(4, u), NULL);
  check_number('binary_search_nearest bad list', search.binary_search_nearest(4, 'bad'), NULL);
  check_number('successor above maximum', search.binary_search_successor_array(99, a), 0);
  check_number('successor at maximum', search.binary_search_successor_array(8, a), 0);
  check_number('successor below minimum', search.binary_search_successor_array(-1, a), 1);
  check_number('predecessor above maximum', search.binary_search_predecessor_array(99, a), 13);
  check_number('predecessor minimum', search.binary_search_predecessor_array(1, a), 0);
  check_number('nearest above maximum', search.binary_search_nearest_array(99, a), 13);
  check_number('nearest at maximum', search.binary_search_nearest_array(8, a), 12);
  check_number('nearest below minimum', search.binary_search_nearest_array(-1, a), 1);
  check_number('nearest at minimum', search.binary_search_nearest_array(1, a), 3);
  check_number('nearest tie chooses higher', search.binary_search_nearest_array(7, a), 13);
  check_number('nearest all equal', search.binary_search_nearest_array(4, same_a), 0);
  check_number('nearest single unequal', search.binary_search_nearest_array(3, single_a), 1);
  check_number('nearest single equal', search.binary_search_nearest_array(4, single_a), 0);
  check_number('rank above maximum', search.binary_rank_array(99, a), 13);
  check_number('rightmost single append', search.binary_search_rightmost_array(5, single_a, FALSE), 2);
  check_number('rightmost all equal', search.binary_search_rightmost_array(4, same_a), 3);
  check_number('leftmost all equal', search.binary_search_leftmost_array(4, same_a), 1);
  check_number('negative fractional', search.binary_search_leftmost_array(-1.5, fractional_a), 2);
  check_number('range missing upper', search.binary_search_range_array(4, 4.5, a), 4);
  check_number('range above maximum', search.binary_search_range_array(9, 99, a), 0);
  check_number('range below minimum', search.binary_search_range_array(-5, -1, a), 0);
  check_number('range reversed', search.binary_search_range_array(5, 2, a), 0);
  check_number('range covers all', search.binary_search_range_array(-1, 99, a), 13);
  check_number('range gap', search.binary_search_range_array(6.5, 7.5, a), 0);
  check_number('range empty', search.binary_search_range_array(1, 9, empty_a), 0);
  check_number('range null lower', search.binary_search_range_array(NULL, 9, a), NULL);
  check_number('range null upper', search.binary_search_range_array(1, NULL, a), NULL);
  check_number('range invalid array', search.binary_search_range_array(1, 9, u), NULL);
  check_number('range null list', search.binary_search_range(1, 9, NULL), NULL);
  check_number('linear empty', search.search_unsorted_array(4, empty_a), 0);
  check_number('linear ignores null elements', search.search_unsorted_array(4, null_el), 3);
  check_number('linear null target', search.search_unsorted_array(NULL, a), NULL);
  check_number('linear null array', search.search_unsorted_array(4, null_a), NULL);
  check_number('legacy null target', search.binary_chop_search(NULL, '3,1,2'), NULL);
  check_number('legacy missing', search.binary_chop_search(99, '3,1,2'), 0);
  check_number('empty contains NULL', bool_number(util_numeric.array_contains_null(empty_a)), 0);
  check_number('empty is sorted', bool_number(util_numeric.is_sorted_array(empty_a)), 1);
  check_number('NULL collection invalid', bool_number(util_numeric.array_contains_null(null_a)), 1);
  check_number('NULL collection not sorted', bool_number(util_numeric.is_sorted_array(null_a)), 0);
  check_number('NULL element detected', bool_number(util_numeric.array_contains_null(null_el)), 1);
  check_number('ascending input', bool_number(util_numeric.is_sorted_array(a)), 1);
  check_number('unsorted input', bool_number(util_numeric.is_sorted_array(u)), 0);
  -- Existing dependent UTIL_NUMERIC function must retain original order.
  dedup := util_numeric.remove_duplicates_nosort_array(u);
  IF dedup IS NULL THEN
    check_number('de-duplicate result', NULL, 3);
  ELSE
    check_number('de-duplicate size', dedup.COUNT, 3);
    IF dedup.COUNT = 3 THEN
      check_number('de-duplicate first', dedup(1), 3);
      check_number('de-duplicate second', dedup(2), 1);
      check_number('de-duplicate third', dedup(3), 2);
    END IF;
  END IF;
  -- STATS also depends on UTIL_NUMERIC.ARRAY_CONTAINS_NULL.
  v_stats := stats.get_stats_array(a);
  check_number('statistics count', v_stats.stats.n_total, 13);
  check_number('statistics sum', v_stats.stats.sum_values, 46);
  check_number('statistics distinct count', v_stats.stats.distinct_n, 7);
  check_number('statistics median', v_stats.stats.median, 4);
  v_stats := stats.get_stats_array(empty_a);
  check_number('statistics empty input rejected', v_stats.stats.sum_values, NULL);
  dbms_output.put_line('SEARCH tests: ' || v_pass || ' passed, ' || v_fail || ' failed');
  IF v_fail > 0 THEN
    raise_application_error(-20099, 'SEARCH acceptance tests failed.');
  END IF;
END;
/
ROLLBACK;
