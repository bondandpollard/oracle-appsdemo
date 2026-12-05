-- Regression tests for the COUNT_FIELDS delimiter validation and termination fix.
-- Run in a fresh APPSDEMO session after compiling UTIL_STRING.
-- Invalid-delimiter diagnostics are expected.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_passed PLS_INTEGER := 0;
  l_array util_string.t_string_array;
  PROCEDURE check_number(p_name IN VARCHAR2, p_actual IN NUMBER, p_expected IN NUMBER) IS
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
  PROCEDURE check_text(p_name IN VARCHAR2, p_actual IN VARCHAR2, p_expected IN VARCHAR2) IS
  BEGIN
    IF (p_actual IS NULL AND p_expected IS NULL) OR
       (p_actual IS NOT NULL AND p_expected IS NOT NULL AND p_actual = p_expected) THEN
      l_passed := l_passed + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      raise_application_error(-20010, 'FAIL: ' || p_name ||
        ' expected ' || NVL(p_expected,'NULL') || ', received ' || NVL(p_actual,'NULL'));
    END IF;
  END;
BEGIN
  check_number('NULL input', util_string.count_fields(NULL), 0);
  check_number('One field', util_string.count_fields('ABC'), 1);
  check_number('Three fields', util_string.count_fields('A,B,C'), 3);
  check_number('Leading empty field', util_string.count_fields(',B,C'), 3);
  check_number('Middle empty field', util_string.count_fields('A,,C'), 3);
  check_number('Trailing empty field', util_string.count_fields('A,B,'), 3);
  check_number('Delimiter only', util_string.count_fields(','), 2);
  check_number('All empty fields', util_string.count_fields(',,'), 3);
  check_number('Quoted comma', util_string.count_fields('A,"B,C",D'), 3);
  check_number('Quoted first field', util_string.count_fields('"A,B",C'), 2);
  check_number('Quoted last field', util_string.count_fields('A,"B,C"'), 2);
  check_number('Spaces around delimiter', util_string.count_fields('A , B , C'), 3);
  check_number('Semicolon delimiter', util_string.count_fields('A;"B;C";D',';'), 3);
  check_number('Tab delimiter', util_string.count_fields('A'||CHR(9)||'B',CHR(9)), 2);
  check_number('Multi-character delimiter rejected', util_string.count_fields('A||B','||'), NULL);
  check_number('NULL delimiter rejected', util_string.count_fields('A,B',NULL), NULL);
  check_number('Invalid delimiter with NULL input', util_string.count_fields(NULL,'::'), NULL);
  check_number('Delimiter search error return', util_string.delimiter_position('A,B',1,1,'||'), NULL);
  check_number('Delimiter not found', util_string.delimiter_position('ABC',1,1), 0);
  check_text('GET_FIELD quoted comma', util_string.get_field('A,"B,C",D',2), 'B,C');
  check_text('GET_FIELD missing field', util_string.get_field('A,B',3), NULL);
  l_array := util_string.list_to_array_str('A,,C');
  check_number('LIST_TO_ARRAY_STR field count', l_array.COUNT, 3);
  check_text('LIST_TO_ARRAY_STR first field', l_array(1), 'A');
  check_text('LIST_TO_ARRAY_STR preserves NULL', l_array(2), NULL);
  check_text('LIST_TO_ARRAY_STR third field', l_array(3), 'C');
  dbms_output.put_line('All ' || l_passed || ' tests passed.');
END;
/
EXIT SUCCESS ROLLBACK
