-- Focused regression test for UTIL_NUMERIC.FACTORIALR.
-- Run after compiling the revised specification and body in APPSDEMO.
-- Invalid-input tests are expected to display diagnostic messages.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_passed PLS_INTEGER := 0;
  l_result NUMBER;
  PROCEDURE check_result(p_name IN VARCHAR2, p_actual IN NUMBER, p_expected IN NUMBER) IS
  BEGIN
    IF (p_actual IS NULL AND p_expected IS NULL) OR
       (p_actual IS NOT NULL AND p_expected IS NOT NULL AND p_actual = p_expected) THEN
      l_passed := l_passed + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      raise_application_error(-20010, 'FAIL: ' || p_name ||
        ' expected ' || NVL(TO_CHAR(p_expected),'NULL') ||
        ', received ' || NVL(TO_CHAR(p_actual),'NULL'));
    END IF;
  END;
BEGIN
  check_result('0! = 1', util_numeric.factorialr(0), 1);
  check_result('1! = 1', util_numeric.factorialr(1), 1);
  check_result('2! = 2', util_numeric.factorialr(2), 2);
  check_result('5! = 120', util_numeric.factorialr(5), 120);
  check_result('10! = 3628800', util_numeric.factorialr(10), 3628800);
  check_result('Matches iterative factorial for 20', util_numeric.factorialr(20), util_numeric.factorial(20));
  check_result('Negative input rejected', util_numeric.factorialr(-1), NULL);
  check_result('NULL input rejected', util_numeric.factorialr(NULL), NULL);
  check_result('Fractional input rejected', util_numeric.factorialr(2.5), NULL);
  l_result := util_numeric.factorialr(83);
  -- Compare magnitude with tolerance: NUMBER may round large factorials.
  IF l_result IS NULL OR ABS(l_result / 3.945523969720658651e124 - 1) > 1e-17 THEN
    raise_application_error(-20010, 'FAIL: 83! magnitude');
  END IF;
  l_passed := l_passed + 1;
  dbms_output.put_line('PASS: 83! magnitude');
  check_result('84! exceeds NUMBER range', util_numeric.factorialr(84), NULL);
  check_result('Very large input rejected', util_numeric.factorialr(1000000), NULL);
  dbms_output.put_line('All ' || l_passed || ' tests passed.');
END;
/
EXIT SUCCESS ROLLBACK
