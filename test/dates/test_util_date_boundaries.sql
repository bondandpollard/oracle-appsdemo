/*
** Focused UTIL_DATE regression tests (5 December 2026).
** Run in a fresh APPSDEMO SQL*Plus session after compiling both package files.
** Set NLS_CALENDAR to GREGORIAN. Run once with NLS_TERRITORY = 'UNITED KINGDOM'
** and once with NLS_TERRITORY = 'AMERICA'. Test data are rolled back.
** Country ZZ must be unused; the script fails safely if it already exists.
*/
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  c_country CONSTANT country.country_id%TYPE := 'ZZ';
  c_nov CONSTANT DATE := DATE '2026-11-01';
  c_dec CONSTANT DATE := DATE '2026-12-01';
  v_exists NUMBER;
  v_passed PLS_INTEGER := 0;
  PROCEDURE check_result(p_label IN VARCHAR2, p_ok IN BOOLEAN) IS
  BEGIN
    IF p_ok IS NULL OR NOT p_ok THEN
      raise_application_error(-20050, 'FAIL: ' || p_label);
    END IF;
    v_passed := v_passed + 1;
    dbms_output.put_line('PASS: ' || p_label);
  END;
BEGIN
  SAVEPOINT util_date_test_start;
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
  ROLLBACK TO util_date_test_start;
  dbms_output.put_line('All ' || v_passed || ' tests passed; temporary data rolled back.');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK TO util_date_test_start;
    RAISE;
END;
/
