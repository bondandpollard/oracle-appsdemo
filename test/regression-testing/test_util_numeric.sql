/*
** (c) Bond and Pollard Ltd 2026
** Regression tests for UTIL_NUMERIC.
** Run in a fresh APPSDEMO test session after compiling the packages.
** Includes the 12 FACTORIALR and 22 HEXTODEC regression assertions.
** Expected invalid-input cases produce diagnostic messages.
** No application data is changed. Do not run with pending work.
** No EXIT on success, so this script can be called from test_all.sql.
*/
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  v_pass PLS_INTEGER := 0;
  v_fail PLS_INTEGER := 0;
  v_result NUMBER;
  v_null_array plsql_types.t_number_array;
  v_empty plsql_types.t_number_array := plsql_types.t_number_array();
  v_unsorted plsql_types.t_number_array := plsql_types.t_number_array(3,1,3,2);

  PROCEDURE assert_true(p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2 DEFAULT NULL) IS
  BEGIN
    IF p_ok THEN
      v_pass := v_pass + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      v_fail := v_fail + 1;
      dbms_output.put_line('FAIL: ' || p_name || ' ' || p_detail);
    END IF;
  END;

  PROCEDURE check_number(p_name VARCHAR2, p_actual NUMBER, p_expected NUMBER,
                         p_tolerance NUMBER DEFAULT 0) IS
  BEGIN
    assert_true(p_name,
          (p_actual IS NULL AND p_expected IS NULL) OR
          (p_actual IS NOT NULL AND p_expected IS NOT NULL AND
           ABS(p_actual-p_expected) <= p_tolerance),
          'expected ' || NVL(TO_CHAR(p_expected),'NULL') ||
          ', received ' || NVL(TO_CHAR(p_actual),'NULL'));
  END;

  PROCEDURE check_string(p_name VARCHAR2, p_actual VARCHAR2, p_expected VARCHAR2) IS
  BEGIN
    assert_true(p_name, (p_actual IS NULL AND p_expected IS NULL) OR
                  (p_actual IS NOT NULL AND p_expected IS NOT NULL AND
                   p_actual = p_expected),
          'expected [' || NVL(p_expected,'NULL') || '], received [' ||
          NVL(p_actual,'NULL') || ']');
  END;

  PROCEDURE check_array(p_name VARCHAR2, p_actual plsql_types.t_number_array,
                        p_expected plsql_types.t_number_array) IS
  BEGIN
    IF p_actual IS NULL THEN
      assert_true(p_name, p_expected IS NULL, 'actual array is NULL');
      RETURN;
    ELSIF p_expected IS NULL THEN
      assert_true(p_name, FALSE, 'expected NULL array');
      RETURN;
    ELSIF p_actual.COUNT <> p_expected.COUNT THEN
      assert_true(p_name, FALSE, 'expected count ' || p_expected.COUNT ||
            ', received ' || p_actual.COUNT);
      RETURN;
    END IF;
    FOR i IN 1 .. p_expected.COUNT LOOP
      IF (p_actual(i) IS NULL AND p_expected(i) IS NOT NULL) OR
         (p_actual(i) IS NOT NULL AND p_expected(i) IS NULL) OR
         (p_actual(i) <> p_expected(i)) THEN
        assert_true(p_name, FALSE, 'different element at index ' || i);
        RETURN;
      END IF;
    END LOOP;
    assert_true(p_name, TRUE);
  END;
BEGIN
  dbms_output.put_line('UTIL_NUMERIC regression tests');

  -- FACTORIALR: retain all previously passed assertions.
  check_number('0! = 1', util_numeric.factorialr(0), 1);
  check_number('1! = 1', util_numeric.factorialr(1), 1);
  check_number('2! = 2', util_numeric.factorialr(2), 2);
  check_number('5! = 120', util_numeric.factorialr(5), 120);
  check_number('10! = 3628800', util_numeric.factorialr(10), 3628800);
  check_number('Matches iterative factorial for 20', util_numeric.factorialr(20), util_numeric.factorial(20));
  check_number('Negative input rejected', util_numeric.factorialr(-1), NULL);
  check_number('NULL input rejected', util_numeric.factorialr(NULL), NULL);
  check_number('Fractional input rejected', util_numeric.factorialr(2.5), NULL);
  v_result := util_numeric.factorialr(83);
  check_number('83! magnitude', v_result / 3.945523969720658651e124, 1, 1e-17);
  check_number('84! exceeds NUMBER range', util_numeric.factorialr(84), NULL);
  check_number('Very large input rejected', util_numeric.factorialr(1000000), NULL);

  -- HEXTODEC: retain all previously passed assertions.
  check_number('Zero', util_numeric.hextodec('0'), 0);
  check_number('Positive digit', util_numeric.hextodec('F'), 15);
  check_number('Uppercase hexadecimal', util_numeric.hextodec('2A'), 42);
  check_number('Lowercase hexadecimal', util_numeric.hextodec('ff'), 255);
  check_number('Mixed case hexadecimal', util_numeric.hextodec('aBc'), 2748);
  check_number('Negative hexadecimal', util_numeric.hextodec('-2A'), -42);
  check_number('Negative lowercase hexadecimal', util_numeric.hextodec('-ff'), -255);
  check_number('Leading zeros', util_numeric.hextodec('000F'), 15);
  check_number('Negative zero', util_numeric.hextodec('-0'), 0);
  check_number('Round trip positive', util_numeric.hextodec(util_numeric.dectohex(65535)), 65535);
  check_number('Round trip negative', util_numeric.hextodec(util_numeric.dectohex(-65535)), -65535);
  check_number('NULL input', util_numeric.hextodec(NULL), NULL);
  check_number('Embedded minus', util_numeric.hextodec('A-B'), NULL);
  check_number('Trailing minus', util_numeric.hextodec('AB-'), NULL);
  check_number('Repeated leading minus', util_numeric.hextodec('--A'), NULL);
  check_number('Minus alone', util_numeric.hextodec('-'), NULL);
  check_number('Invalid digit', util_numeric.hextodec('1G'), NULL);
  check_number('Invalid prefix', util_numeric.hextodec('0xFF'), NULL);
  check_number('Leading plus', util_numeric.hextodec('+A'), NULL);
  check_number('Embedded space', util_numeric.hextodec('A B'), NULL);
  check_number('Leading space', util_numeric.hextodec(' A'), NULL);
  check_number('Trailing space', util_numeric.hextodec('A '), NULL);

  -- Decimal/base conversion: compare with known representations, not just round trips.
  check_string('decimal zero to hex', util_numeric.dectohex(0), '0');
  check_string('decimal 1000 to hex', util_numeric.dectohex(1000), '3E8');
  check_string('negative decimal to hex', util_numeric.dectohex(-42), '-2A');
  check_string('NULL decimal to hex', util_numeric.dectohex(NULL), NULL);
  check_string('binary 42', util_numeric.dectobase(42,2), '101010');
  check_string('octal 42', util_numeric.dectobase(42,8), '52');
  check_string('base 16 negative', util_numeric.dectobase(-42,16), '-2A');
  check_string('base conversion zero', util_numeric.dectobase(0,2), '0');
  check_string('base conversion NULL', util_numeric.dectobase(NULL,2), NULL);
  check_string('invalid base 17', util_numeric.dectobase(42,17), NULL);
  check_string('invalid encoding base 1', util_numeric.dectobase(42,1), NULL);
  check_number('binary to decimal', util_numeric.basetodec('101010',2), 42);
  check_number('octal to decimal', util_numeric.basetodec('52',8), 42);
  check_number('negative base 16', util_numeric.basetodec('-2a',16), -42);
  check_number('base conversion zero decoded', util_numeric.basetodec('0',2), 0);
  check_number('base conversion NULL decoded', util_numeric.basetodec(NULL,2), NULL);
  check_number('invalid binary digit', util_numeric.basetodec('102',2), NULL);
  check_number('invalid octal digit', util_numeric.basetodec('17508',8), NULL);
  check_number('invalid decoding base 17', util_numeric.basetodec('10',17), NULL);
  FOR b IN 2 .. 16 LOOP
    check_number('positive round trip base ' || b,
                 util_numeric.basetodec(util_numeric.dectobase(1000,b),b), 1000);
    check_number('negative round trip base ' || b,
                 util_numeric.basetodec(util_numeric.dectobase(-1000,b),b), -1000);
  END LOOP;

  -- Alphabetic codes: examples from the package specification.
  check_string('alphabetic 1', util_numeric.num_to_alphanumeric(1), 'A');
  check_string('alphabetic 26', util_numeric.num_to_alphanumeric(26), 'Z');
  check_string('alphabetic 27', util_numeric.num_to_alphanumeric(27), 'AA');
  check_string('alphabetic 53', util_numeric.num_to_alphanumeric(53), 'BA');
  check_string('alphabetic zero rejected', util_numeric.num_to_alphanumeric(0), NULL);
  check_string('decimal to alpha 702', util_numeric.dectoalpha(702,26), 'ZZ');
  check_string('decimal to alpha 703', util_numeric.dectoalpha(703,26), 'AAA');
  check_string('decimal to alpha range 5', util_numeric.dectoalpha(6,5), 'AA');
  check_string('decimal to alpha zero rejected', util_numeric.dectoalpha(0,26), NULL);
  check_number('alpha to decimal AA', util_numeric.alphatodec('AA',26), 27);
  check_number('alpha to decimal ZZ', util_numeric.alphatodec('ZZ',26), 702);
  check_number('alpha to decimal range 5', util_numeric.alphatodec('AA',5), 6);
  check_number('alpha outside range rejected', util_numeric.alphatodec('F',5), NULL);

  -- Iterative factorial, pi and parity.
  check_number('iterative zero factorial', util_numeric.factorial(0), 1);
  check_number('iterative factorial 5', util_numeric.factorial(5), 120);
  check_number('iterative factorial 10', util_numeric.factorial(10), 3628800);
  -- The pi approximation uses an alternating series and a finite stopping threshold.
  check_number('pi approximation', util_numeric.pi, 3.14159265358979323846, 0.000005);
  assert_true('odd positive', util_numeric.is_odd(3));
  assert_true('odd negative', util_numeric.is_odd(-3));
  assert_true('even is not odd', NOT util_numeric.is_odd(4));
  assert_true('even zero', util_numeric.is_even(0));
  assert_true('even negative', util_numeric.is_even(-4));
  assert_true('odd is not even', NOT util_numeric.is_even(3));
  assert_true('NULL parity is NULL', util_numeric.is_odd(NULL) IS NULL AND util_numeric.is_even(NULL) IS NULL);

  -- Numeric collection conversions, sorting, validation and duplicate removal.
  check_array('list to array', util_numeric.list_to_array('3,1,2'),
              plsql_types.t_number_array(3,1,2));
  check_array('list preserves NULL element', util_numeric.list_to_array('1,,3'),
              plsql_types.t_number_array(1,NULL,3));
  check_array('bad numeric list', util_numeric.list_to_array('1,bad,3'), v_null_array);
  check_array('NULL numeric list', util_numeric.list_to_array(NULL), v_null_array);
  check_string('array to list', util_numeric.array_to_list(v_unsorted), '3,1,3,2');
  check_string('array to list preserves NULL position',
               util_numeric.array_to_list(plsql_types.t_number_array(1,NULL,3)), '1,,3');
  check_string('empty array to list', util_numeric.array_to_list(v_empty), NULL);
  check_string('NULL array to list', util_numeric.array_to_list(v_null_array), NULL);
  check_array('sort ascending', util_numeric.sort_array(v_unsorted),
              plsql_types.t_number_array(1,2,3,3));
  check_array('sort descending', util_numeric.sort_array(v_unsorted,'D'),
              plsql_types.t_number_array(3,3,2,1));
  check_string('sort list ascending', util_numeric.sort_numbers('3,1,3,2'), '1,2,3,3');
  check_string('sort list descending', util_numeric.sort_numbers('3,1,3,2','D'), '3,3,2,1');
  check_array('remove duplicates sorted array', util_numeric.remove_duplicates_array(v_unsorted),
              plsql_types.t_number_array(1,2,3));
  check_array('remove duplicates unsorted array', util_numeric.remove_duplicates_nosort_array(v_unsorted),
              plsql_types.t_number_array(3,1,2));
  check_string('remove duplicates sorted list', util_numeric.remove_duplicates_list('3,1,3,2'), '1,2,3');
  check_string('remove duplicates unsorted list', util_numeric.remove_duplicates_nosort_list('3,1,3,2'), '3,1,2');
  check_array('remove duplicates ignores NULL',
              util_numeric.remove_duplicates_nosort_array(plsql_types.t_number_array(3,NULL,3,1)),
              plsql_types.t_number_array(3,1));
  check_array('reverse array even', util_numeric.reverse_array(v_unsorted),
              plsql_types.t_number_array(2,3,1,3));
  check_array('reverse array odd', util_numeric.reverse_array(plsql_types.t_number_array(1,2,3)),
              plsql_types.t_number_array(3,2,1));
  check_string('reverse list', util_numeric.reverse_list('1,2,3,4'), '4,3,2,1');
  assert_true('contains NULL', util_numeric.array_contains_null(plsql_types.t_number_array(1,NULL)));
  assert_true('no NULL', NOT util_numeric.array_contains_null(v_unsorted));
  assert_true('NULL collection invalid', util_numeric.array_contains_null(v_null_array));
  assert_true('empty contains no NULL', NOT util_numeric.array_contains_null(v_empty));
  assert_true('sorted ascending with duplicates', util_numeric.is_sorted_array(plsql_types.t_number_array(1,1,2)));
  assert_true('sorted descending', util_numeric.is_sorted_array(plsql_types.t_number_array(3,2,1),'D'));
  assert_true('unsorted rejected', NOT util_numeric.is_sorted_array(v_unsorted));
  assert_true('NULL element invalid', NOT util_numeric.is_sorted_array(plsql_types.t_number_array(1,NULL)));
  assert_true('NULL collection not sorted', NOT util_numeric.is_sorted_array(v_null_array));
  assert_true('empty collection sorted', util_numeric.is_sorted_array(v_empty));
  assert_true('ascending list sorted', util_numeric.is_sorted_list('1,1,2','A'));
  assert_true('descending list sorted', util_numeric.is_sorted_list('3,2,1','D'));
  assert_true('unsorted list rejected', NOT util_numeric.is_sorted_list('3,1,2','A'));

  -- Fibonacci: zero, normal values and documented maximum.
  check_array('Fibonacci zero', util_numeric.fibonacci(0), v_empty);
  check_array('Fibonacci one', util_numeric.fibonacci(1), plsql_types.t_number_array(0));
  check_array('Fibonacci ten', util_numeric.fibonacci(10),
              plsql_types.t_number_array(0,1,1,2,3,5,8,13,21,34));
  check_array('Fibonacci negative rejected', util_numeric.fibonacci(-1), v_null_array);
  check_array('Fibonacci above maximum rejected', util_numeric.fibonacci(46), v_null_array);
  check_array('Fibonacci 45 terms', util_numeric.fibonacci(45),
              plsql_types.t_number_array(0,1,1,2,3,5,8,13,21,34,55,89,144,233,377,
                610,987,1597,2584,4181,6765,10946,17711,28657,46368,75025,121393,
                196418,317811,514229,832040,1346269,2178309,3524578,5702887,9227465,
                14930352,24157817,39088169,63245986,102334155,165580141,267914296,
                433494437,701408733));

  dbms_output.put_line('UTIL_NUMERIC tests: ' || v_pass || ' passed, ' || v_fail || ' failed');
  IF v_fail > 0 THEN
    raise_application_error(-20099, 'UTIL_NUMERIC regression tests failed.');
  END IF;
END;
/
ROLLBACK;
