-- UTIL_STRING regression tests. Run as APPSDEMO on a test installation.
-- Use a fresh SQL*Plus session; final ROLLBACK also rolls back pending work.
-- Invalid-input diagnostics are expected. No EXIT on success (supports @@).
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_passed PLS_INTEGER := 0;
  l_failed PLS_INTEGER := 0;
  l_array util_string.t_string_array;
  PROCEDURE assert_true(p_name VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
  BEGIN
    IF p_ok THEN
      l_passed := l_passed + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      l_failed := l_failed + 1;
      dbms_output.put_line('FAIL: ' || p_name || ' ' || p_detail);
    END IF;
  END;
  PROCEDURE check_number(p_name VARCHAR2, p_actual NUMBER, p_expected NUMBER) IS
  BEGIN
    assert_true(p_name, (p_actual IS NULL AND p_expected IS NULL) OR
      (p_actual IS NOT NULL AND p_expected IS NOT NULL AND p_actual = p_expected),
      'expected ' || NVL(TO_CHAR(p_expected),'NULL') || ', received ' || NVL(TO_CHAR(p_actual),'NULL'));
  END;
  PROCEDURE check_text(p_name VARCHAR2, p_actual VARCHAR2, p_expected VARCHAR2) IS
  BEGIN
    assert_true(p_name, (p_actual IS NULL AND p_expected IS NULL) OR
      (p_actual IS NOT NULL AND p_expected IS NOT NULL AND p_actual = p_expected
       AND LENGTH(p_actual) = LENGTH(p_expected)),
      'expected [' || NVL(p_expected,'NULL') || '], received [' || NVL(p_actual,'NULL') || ']');
  END;
BEGIN
  dbms_output.put_line('UTIL_STRING regression tests');
  -- Original COUNT_FIELDS regression cases (25 assertions).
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
  -- Additional delimiter and field extraction checks.
  check_number('Second delimiter', util_string.delimiter_position('A,B,C',1,2), 4);
  check_number('Next delimiter from position 2', util_string.delimiter_position('A,B,C',2,1), 4);
  check_number('Ignore comma inside quotes', util_string.delimiter_position('"A,B",C',1,1), 6);
  check_number('First delimiter at position 1', util_string.delimiter_position(',B',1,1), 1);
  check_text('First field', util_string.get_field('A,B,C',1), 'A');
  check_text('Last field', util_string.get_field('A,B,C',3), 'C');
  check_text('Leading empty field value', util_string.get_field(',B,C',1), NULL);
  check_text('Trailing empty field value', util_string.get_field('A,B,',3), NULL);
  check_text('Spaces trimmed', util_string.get_field('A , B , C',2), 'B');
  check_text('Semicolon field with quotes', util_string.get_field('A;"B;C";D',2,';'), 'B;C');
  check_text('Tab separated field', util_string.get_field('A'||CHR(9)||'B',2,CHR(9)), 'B');
  check_number('NOSPACE first delimiter', util_string.delimiter_position_nospace('A,B,C',1), 2);
  check_number('NOSPACE quoted delimiter ignored', util_string.delimiter_position_nospace('"A,B",C',1), 6);
  check_number('NOSPACE no delimiter', util_string.delimiter_position_nospace('ABC',1), 0);
  check_number('NOSPACE invalid delimiter', util_string.delimiter_position_nospace('A,B',1,'||'), NULL);
  check_text('NOSPACE first field', util_string.get_field_nospace('A,B,C',1), 'A');
  check_text('NOSPACE quoted field', util_string.get_field_nospace('A,"B,C",D',2), 'B,C');
  check_text('NOSPACE missing field', util_string.get_field_nospace('A,B',3), 'ERROR: Field not found');
  -- Delimiter detection counts characters even inside quoted fields.
  check_text('Detect comma', util_string.get_delimiter('A,B,C'), ',');
  check_text('Detect semicolon', util_string.get_delimiter('A;B;C'), ';');
  check_text('Detect tab', util_string.get_delimiter('A'||CHR(9)||'B'), CHR(9));
  check_text('Delimiter tie returns tab', util_string.get_delimiter('A,B;C'), CHR(9));
  check_text('No delimiter returns tab', util_string.get_delimiter('ABC'), CHR(9));
  check_text('Quoted commas counted', util_string.get_delimiter('"A,B,C";D'), ',');
  -- Array conversions.
  check_text('Array to list', util_string.array_to_list_str(util_string.t_string_array('A','B','C')), 'A,B,C');
  check_text('Array omits NULL elements', util_string.array_to_list_str(util_string.t_string_array('A',NULL,'C')), 'A,C');
  check_text('All NULL array to list', util_string.array_to_list_str(util_string.t_string_array(NULL,NULL)), NULL);
  l_array := util_string.list_to_array_str('"A,B",C');
  check_number('Quoted list field count', l_array.COUNT, 2);
  check_text('Quoted list first field', l_array(1), 'A,B');
  check_text('Quoted list second field', l_array(2), 'C');
  -- Preserve the documented legacy REPLACE behaviour.
  check_text('Replace internal substring', util_string.replace('abc','b','X'), 'aXc');
  check_text('Replace containing original substring', util_string.replace('ab','a','an'), 'anb');
  check_text('Replace terminal match adds space', util_string.replace('abc','c','X'), 'abX ');
  check_text('Replace absent substring', util_string.replace('abc','z','X'), 'abc');
  -- Escaped formatting characters.
  check_text('Convert newline', util_string.textconvert('A\nB'), 'A'||CHR(10)||'B');
  check_text('Convert tab', util_string.textconvert('A\tB'), 'A'||CHR(9)||'B');
  check_text('Convert carriage return', util_string.textconvert('A\rB'), 'A'||CHR(13)||'B');
  check_text('Convert multiple escapes', util_string.textconvert('A\r\nB\tC'), 'A'||CHR(13)||CHR(10)||'B'||CHR(9)||'C');
  check_text('Unchanged text', util_string.textconvert('ABC'), 'ABC');
  check_text('More than 500 escapes', util_string.textconvert(RPAD('\n',1002,'\n')), 'ERROR TEXTCONVERT');
  -- Character and list sorting.
  check_text('Sort characters ascending', util_string.sort_string('CBABA'), 'AABBC');
  check_text('Sort characters descending', util_string.sort_string('CBABA','D'), 'CBBAA');
  check_text('Sort list ascending', util_string.sort_list('C,B,A,B'), 'A,B,B,C');
  check_text('Sort list descending', util_string.sort_list('C,B,A,B','D'), 'C,B,B,A');
  -- Name capitalisation.
  check_text('Ordinary name', util_string.name_initcap('john smith'), 'John Smith');
  check_text('Preserve Mc prefix', util_string.name_initcap('McDonald'), 'McDonald');
  check_text('Preserve Mac prefix', util_string.name_initcap('MacDonald'), 'MacDonald');
  check_text('Preserve de prefix', util_string.name_initcap('deVries'), 'deVries');
  check_text('Preserve van prefix', util_string.name_initcap('van Gogh'), 'van Gogh');
  check_text('NULL name', util_string.name_initcap(NULL), NULL);
  dbms_output.put_line('UTIL_STRING tests: ' || l_passed || ' passed, ' || l_failed || ' failed');
  IF l_failed > 0 THEN
    raise_application_error(-20099, 'UTIL_STRING regression tests failed.');
  END IF;
END;
/
ROLLBACK;
