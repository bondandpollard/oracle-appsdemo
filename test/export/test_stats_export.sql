-- Run as APPSDEMO in a clean SQL Developer session (F5) or SQL*Plus.
-- Creates two test CSV files in DATA_OUT, with no project inserts.
SET SERVEROUTPUT ON
DECLARE
  v_stats plsql_types.t_stats_result;
  v_original_nls VARCHAR2(10);
  v_file utl_file.file_type;
  v_filename VARCHAR2(255);
  v_line VARCHAR2(32767);
  v_suffix VARCHAR2(5);
  v_keys PLS_INTEGER;
  v_sum_found BOOLEAN;
  v_after_header BOOLEAN;
  PROCEDURE set_numeric(p_chars VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'ALTER SESSION SET NLS_NUMERIC_CHARACTERS = ''' || p_chars || '''';
  END;
BEGIN
  SELECT value INTO v_original_nls FROM nls_session_parameters
  WHERE parameter = 'NLS_NUMERIC_CHARACTERS';
  v_stats := stats.get_stats_array(plsql_types.t_number_array(-1234.5,1504,2000.5));
  IF v_stats.stats.sum_values IS NULL OR v_stats.stats.sum_values <> 2270 THEN
    raise_application_error(-20001,'Test statistics calculation failed');
  END IF;
  FOR i IN 1 .. 2 LOOP
    IF i = 1 THEN
      set_numeric('.,');
      v_suffix := 'dot';
    ELSE
      set_numeric(',.');
      v_suffix := 'comma';
    END IF;
    v_filename := export.stats_export(v_stats,'CSV test '||v_suffix,0.5);
    IF v_filename IS NULL THEN
      raise_application_error(-20002,'Export failed');
    END IF;
    v_file := utl_file.fopen(export.gc_export_directory,v_filename,'R',32767);
    v_keys := 0;
    v_sum_found := FALSE;
    v_after_header := FALSE;
    LOOP
      BEGIN
        utl_file.get_line(v_file,v_line);
      EXCEPTION WHEN NO_DATA_FOUND THEN EXIT;
      END;
      IF v_line = '"KEY","FREQUENCY"' THEN
        v_after_header := TRUE;
      ELSIF v_after_header AND v_line <> '"STATISTICS"' THEN
        -- Each row must contain precisely two fields and an ungrouped number.
        IF REGEXP_COUNT(v_line,',') <> 1 OR
           NOT REGEXP_LIKE(v_line,',-?[0-9]+(\.[0-9]+)?$') THEN
          raise_application_error(-20003,'Invalid CSV row: '||v_line);
        END IF;
        IF v_line IN ('-1234.5000000000,1','1504.0000000000,1','2000.5000000000,1') THEN
          v_keys := v_keys + 1;
        END IF;
        IF v_line = '"Sum",2270.0000000000' THEN
          v_sum_found := TRUE;
        END IF;
      END IF;
    END LOOP;
    utl_file.fclose(v_file);
    IF v_keys <> 3 OR NOT v_sum_found THEN
      raise_application_error(-20004,'Expected keys or sum missing in '||v_filename);
    END IF;
    dbms_output.put_line('PASS: '||v_suffix||' decimal session: '||v_filename);
  END LOOP;
  set_numeric(v_original_nls);
  dbms_output.put_line('EXPORT tests: 2 passed, 0 failed');
EXCEPTION
  WHEN OTHERS THEN
    IF utl_file.is_open(v_file) THEN
      utl_file.fclose(v_file);
    END IF;
    IF v_original_nls IS NOT NULL THEN
      set_numeric(v_original_nls);
    END IF;
    RAISE;
END;
/
ROLLBACK;
