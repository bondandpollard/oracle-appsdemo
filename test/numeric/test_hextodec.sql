-- Focused regression test for UTIL_NUMERIC.HEXTODEC.
-- Run after compiling the revised specification and body in APPSDEMO.
-- Invalid-input tests are expected to display diagnostic messages.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_passed PLS_INTEGER := 0;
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
  check_result('Zero', util_numeric.hextodec('0'), 0);
  check_result('Positive digit', util_numeric.hextodec('F'), 15);
  check_result('Uppercase hexadecimal', util_numeric.hextodec('2A'), 42);
  check_result('Lowercase hexadecimal', util_numeric.hextodec('ff'), 255);
  check_result('Mixed case hexadecimal', util_numeric.hextodec('aBc'), 2748);
  check_result('Negative hexadecimal', util_numeric.hextodec('-2A'), -42);
  check_result('Negative lowercase hexadecimal', util_numeric.hextodec('-ff'), -255);
  check_result('Leading zeros', util_numeric.hextodec('000F'), 15);
  check_result('Negative zero', util_numeric.hextodec('-0'), 0);
  check_result('Round trip positive', util_numeric.hextodec(util_numeric.dectohex(65535)), 65535);
  check_result('Round trip negative', util_numeric.hextodec(util_numeric.dectohex(-65535)), -65535);
  check_result('NULL input', util_numeric.hextodec(NULL), NULL);
  check_result('Embedded minus', util_numeric.hextodec('A-B'), NULL);
  check_result('Trailing minus', util_numeric.hextodec('AB-'), NULL);
  check_result('Repeated leading minus', util_numeric.hextodec('--A'), NULL);
  check_result('Minus alone', util_numeric.hextodec('-'), NULL);
  check_result('Invalid digit', util_numeric.hextodec('1G'), NULL);
  check_result('Invalid prefix', util_numeric.hextodec('0xFF'), NULL);
  check_result('Leading plus', util_numeric.hextodec('+A'), NULL);
  check_result('Embedded space', util_numeric.hextodec('A B'), NULL);
  check_result('Leading space', util_numeric.hextodec(' A'), NULL);
  check_result('Trailing space', util_numeric.hextodec('A '), NULL);
  dbms_output.put_line('All ' || l_passed || ' tests passed.');
END;
/
EXIT SUCCESS ROLLBACK
