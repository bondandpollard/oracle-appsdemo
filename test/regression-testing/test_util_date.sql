/*
** UTIL_DATE package regression tests (5 December 2026).
** Run in a fresh APPSDEMO SQL*Plus session after compiling both package files.
** Set NLS_CALENDAR to GREGORIAN. Run once with NLS_TERRITORY = 'UNITED KINGDOM'
** and once with NLS_TERRITORY = 'AMERICA'. Test data are rolled back.
** Country ZZ must be unused; the script fails safely if it already exists.
*/
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  c_country CONSTANT country.country_id%TYPE := 'ZZ';
  c_nov CONSTANT DATE := DATE '2026-11-01';
  c_dec CONSTANT DATE := DATE '2026-12-01';
  v_exists NUMBER;
  v_passed PLS_INTEGER := 0;
  v_failed PLS_INTEGER := 0;
  v_calendar VARCHAR2(100);
  PROCEDURE check_result(p_label IN VARCHAR2, p_ok IN BOOLEAN) IS
  BEGIN
    IF p_ok IS NULL OR NOT p_ok THEN
      v_failed := v_failed + 1;
      dbms_output.put_line('FAIL: ' || p_label);
    ELSE
      v_passed := v_passed + 1;
      dbms_output.put_line('PASS: ' || p_label);
    END IF;
  END;
BEGIN
  SAVEPOINT util_date_test_start;
  SELECT value INTO v_calendar FROM nls_session_parameters WHERE parameter = 'NLS_CALENDAR';
  IF v_calendar <> 'GREGORIAN' THEN
    raise_application_error(-20052, 'Set NLS_CALENDAR to GREGORIAN before testing.');
  END IF;
  dbms_output.put_line('UTIL_DATE regression tests');
  SELECT COUNT(*) INTO v_exists FROM country WHERE country_id = c_country;
  IF v_exists <> 0 THEN
    raise_application_error(-20051, 'Test country ZZ already exists; no data changed.');
  END IF;
  INSERT INTO country (country_id, country_name) VALUES (c_country, 'UTIL_DATE temporary test');
  FOR i IN 0 .. 29 LOOP
    INSERT INTO country_holiday (country_id, year_no, holiday_date)
    VALUES (c_country, 2026, c_nov + i);
  END LOOP;
  -- Two timestamps on the same holiday and one Saturday holiday.
  INSERT INTO country_holiday (country_id, year_no, holiday_date)
  VALUES (c_country, 2026, c_dec);
  INSERT INTO country_holiday (country_id, year_no, holiday_date)
  VALUES (c_country, 2026, c_dec + 0.5);
  INSERT INTO country_holiday (country_id, year_no, holiday_date)
  VALUES (c_country, 2026, c_dec + 4 + 0.5);

  check_result('No first workday in November', util_date.first_workday_month(c_nov + 14, c_country) IS NULL);
  check_result('No last workday in November', util_date.last_workday_month(c_nov + 14, c_country) IS NULL);
  check_result('Zero working days (loop)', util_date.working_days_between(c_nov, c_nov + 29, c_country) = 0);
  check_result('Zero working days (arithmetic)', util_date.working_days(c_nov, c_nov + 29, c_country) = 0);
  check_result('First workday after a holiday', util_date.first_workday_month(c_dec + 14.5, c_country) = c_dec + 1);
  check_result('Last workday in December', util_date.last_workday_month(c_dec + 14.5, c_country) = c_dec + 30);
  check_result('First calendar day at midnight', util_date.first_day(c_dec + 14.5) = c_dec);
  check_result('First Tuesday in November', util_date.month_day_first(c_nov + 14.5, 2) = c_nov + 2);
  check_result('Last Tuesday in November', util_date.month_day_last(c_nov + 14.5, 2) = c_nov + 23);
  check_result('Saturday non-working', util_date.is_a_weekend(c_dec + 4.5));
  check_result('Sunday non-working', util_date.is_a_weekend(c_dec + 5.5));
  check_result('Monday not weekend', NOT util_date.is_a_weekend(c_dec + 6.5));
  check_result('Saturday may be working', NOT util_date.is_a_weekend(c_dec + 4.5, TRUE, FALSE));
  check_result('Holiday ignores time in input', util_date.is_a_holiday(c_dec + 0.75, c_country));
  check_result('Holiday stored with time is recognised', util_date.is_a_holiday(c_dec + 4, c_country));
  check_result('Holiday still non-working if Saturday enabled', NOT util_date.is_a_working_day(c_dec + 4, c_country, TRUE, FALSE));
  check_result('Count Tuesdays with time components', util_date.count_day_of_week(c_nov + 0.75, c_nov + 29.25, 2) = 4);
  check_result('Inclusive day count when time differs', util_date.count_day_of_week(c_dec + 0.75, c_dec + 0.25, 2) = 1);
  check_result('Date range with times (loop)', util_date.working_days_between(c_dec + 0.75, c_dec + 6.25, c_country) = 4);
  check_result('Date range with times (arithmetic)', util_date.working_days(c_dec + 0.75, c_dec + 6.25, c_country) = 4);
  check_result('Saturday holiday not deducted twice', util_date.working_days(c_dec, c_dec + 6, c_country, TRUE, FALSE) = 4);
  check_result('Sunday working flag', util_date.working_days(c_dec, c_dec + 6, c_country, FALSE, TRUE) = 5);
  check_result('Same calendar day (loop)', util_date.working_days_between(c_dec + 1.75, c_dec + 1.25, c_country) = 1);
  check_result('Same calendar day (arithmetic)', util_date.working_days(c_dec + 1.75, c_dec + 1.25, c_country) = 1);
  check_result('Reversed date range (loop)', util_date.working_days_between(c_dec + 2, c_dec, c_country) = 0);
  check_result('Reversed date range (arithmetic)', util_date.working_days(c_dec + 2, c_dec, c_country) = 0);
  check_result('Easter 2026', util_date.easter_sunday(2026) = DATE '2026-04-05');
  check_result('Good Friday 2026', util_date.good_friday(2026) = DATE '2026-04-03');
  check_result('Fractional year rejected', util_date.easter_sunday(2026.5) IS NULL);
  check_result('NULL year rejected', util_date.easter_sunday(NULL) IS NULL);
  check_result('Year below range rejected', util_date.easter_sunday(0) IS NULL);
  check_result('Year above range rejected', util_date.easter_sunday(3001) IS NULL);
  check_result('Related festival rejects fractional year', util_date.good_friday(2026.5) IS NULL);

  -- Additional package-wide regression assertions.
  check_result('Day name follows session language', util_date.dayname(DATE '2026-12-07') = TO_CHAR(DATE '2026-12-07','DAY'));
  check_result('NULL day name', util_date.dayname(NULL) IS NULL);
  check_result('Sunday may be working', NOT util_date.is_a_weekend(c_dec + 5, FALSE, TRUE));
  check_result('Neither weekend day excluded', NOT util_date.is_a_weekend(c_dec + 4, TRUE, TRUE));
  check_result('Ordinary day is not a holiday', NOT util_date.is_a_holiday(c_dec + 1, c_country));
  check_result('Ordinary weekday is working', util_date.is_a_working_day(c_dec + 1, c_country));
  check_result('Ordinary Sunday not working', NOT util_date.is_a_working_day(c_dec + 5, c_country));
  check_result('Sunday enabled as workday', util_date.is_a_working_day(c_dec + 5, c_country, FALSE, TRUE));
  check_result('First day of leap February', util_date.first_day(DATE '2024-02-29' + 0.5) = DATE '2024-02-01');
  check_result('NULL first day', util_date.first_day(NULL) IS NULL);
  check_result('First Thursday of leap February', util_date.month_day_first(DATE '2024-02-15', 4) = DATE '2024-02-01');
  check_result('Last Thursday of leap February', util_date.month_day_last(DATE '2024-02-15', 4) = DATE '2024-02-29');
  check_result('First weekday below range rejected', util_date.month_day_first(c_dec, 0) IS NULL);
  check_result('Last weekday above range rejected', util_date.month_day_last(c_dec, 8) IS NULL);
  check_result('Cross-year workdays (loop)', util_date.working_days_between(DATE '2026-12-31', DATE '2027-01-04', c_country) = 3);
  check_result('Cross-year workdays (arithmetic)', util_date.working_days(DATE '2026-12-31', DATE '2027-01-04', c_country) = 3);
  check_result('All weekdays enabled (loop)', util_date.working_days_between(c_dec, c_dec + 6, c_country, TRUE, TRUE) = 5);
  check_result('All weekdays enabled (arithmetic)', util_date.working_days(c_dec, c_dec + 6, c_country, TRUE, TRUE) = 5);
  check_result('No Mondays in Tuesday to Friday range', util_date.count_day_of_week(c_dec, c_dec + 3, 1) = 0);
  check_result('Reversed weekday count', util_date.count_day_of_week(c_dec + 3, c_dec, 2) = 0);
  check_result('Easter Sunday 2024', util_date.easter_sunday(2024) = DATE '2024-03-31');
  check_result('Easter Sunday 2025', util_date.easter_sunday(2025) = DATE '2025-04-20');
  check_result('Easter Sunday 2027', util_date.easter_sunday(2027) = DATE '2027-03-28');
  check_result('Easter Monday 2026', util_date.easter_monday(2026) = DATE '2026-04-06');
  check_result('Easter Friday 2026', util_date.easter_friday(2026) = DATE '2026-04-10');
  check_result('Easter Saturday 2026', util_date.easter_saturday(2026) = DATE '2026-04-11');
  check_result('Shrove Tuesday 2026', util_date.shrove_tuesday(2026) = DATE '2026-02-17');
  check_result('Ash Wednesday 2026', util_date.ash_wednesday(2026) = DATE '2026-02-18');
  check_result('Palm Sunday 2026', util_date.palm_sunday(2026) = DATE '2026-03-29');
  check_result('Whitsun 2026', util_date.whitsun(2026) = DATE '2026-05-24');
  check_result('Whit Monday 2026', util_date.whit_monday(2026) = DATE '2026-05-25');
  check_result('Ascension Day 2026', util_date.ascension_day(2026) = DATE '2026-05-14');
  check_result('Corpus Christi 2026', util_date.corpus_christi(2026) = DATE '2026-06-04');
  check_result('Mardi Gras 2026', util_date.mardi_gras(2026) = DATE '2026-02-17');
  check_result('Carnival Monday 2026', util_date.carnival_monday(2026) = DATE '2026-02-16');
  ROLLBACK TO util_date_test_start;
  dbms_output.put_line('UTIL_DATE tests: ' || v_passed || ' passed, ' || v_failed || ' failed');
  dbms_output.put_line('Temporary data rolled back.');
  IF v_failed > 0 THEN
    raise_application_error(-20050, 'UTIL_DATE regression tests failed.');
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK TO util_date_test_start;
    RAISE;
END;
/
