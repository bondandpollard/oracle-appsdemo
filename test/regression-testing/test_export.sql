-- EXPORT regression tests. Run as APPSDEMO in a fresh, isolated test session.
-- Stop ALL concurrent imports/exports; DATA_OUT must be writable.
-- EXPORT generates second-resolution filenames and opens them in write mode.
-- Preflight candidate filenames, and never remove a file found during preflight.
-- Requires an existing EMP row; reserved fixture IDs must be unused.
-- Existing DEMO/ORD data is included in the full-table exports.
-- Run with NLS_CALENDAR=GREGORIAN. Expected missing-project diagnostics are normal.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  c_dir CONSTANT VARCHAR2(255) := 'DATA_OUT';
  c_cust CONSTANT NUMBER := 999999;
  c_prod CONSTANT NUMBER := -999999;
  c_ord CONSTANT NUMBER := -99999;
  l_guid VARCHAR2(32) := RAWTOHEX(SYS_GUID());
  l_ref VARCHAR2(10) := 'R' || SUBSTR(l_guid,1,9);
  l_tag VARCHAR2(15) := 'R' || SUBSTR(l_guid,1,14);
  l_empty_tag VARCHAR2(15) := 'N' || SUBSTR(l_guid,1,14);
  l_memo VARCHAR2(100) := 'Regression ' || l_guid;
  l_project_desc VARCHAR2(100) := 'Regression ' || l_guid;
  l_project stats_project.stats_project_id%TYPE;
  l_empty_project stats_project.stats_project_id%TYPE;
  l_rep emp.empno%TYPE;
  l_ename emp.ename%TYPE;
  l_result plsql_types.t_stats_result;
  l_empty_result plsql_types.t_stats_result;
  l_filename VARCHAR2(255);
  l_pass PLS_INTEGER := 0;
  l_fail PLS_INTEGER := 0;
  l_count NUMBER;
  l_expected NUMBER;
  l_handle UTL_FILE.FILE_TYPE;
  l_open BOOLEAN := FALSE;
  TYPE t_lines IS TABLE OF VARCHAR2(32767) INDEX BY PLS_INTEGER;
  l_lines t_lines;
  TYPE t_names IS TABLE OF BOOLEAN INDEX BY VARCHAR2(255);
  l_reserved t_names;

  PROCEDURE assert_true(p_name VARCHAR2, p_ok BOOLEAN) IS
  BEGIN
    IF p_ok THEN
      l_pass := l_pass + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      l_fail := l_fail + 1;
      dbms_output.put_line('FAIL: ' || p_name);
    END IF;
  END;

  FUNCTION file_exists(p_name VARCHAR2) RETURN BOOLEAN IS
    l_exists BOOLEAN;
    l_size NUMBER;
    l_block BINARY_INTEGER;
  BEGIN
    utl_file.fgetattr(c_dir,p_name,l_exists,l_size,l_block);
    RETURN l_exists;
  END;

  -- Guard against overwriting timestamp-based files in an idle test directory.
  -- The package itself does not provide an atomic no-overwrite option.
  PROCEDURE reserve_names(p_prefix VARCHAR2) IS
    l_start DATE := SYSDATE;
    l_name VARCHAR2(255);
    l_candidates t_names;
  BEGIN
    FOR i IN -2..30 LOOP
      l_name := p_prefix || TO_CHAR(l_start+i/86400,'YYYYMMDD_HH24MISS') || '.csv';
      IF file_exists(l_name) OR l_reserved.EXISTS(l_name) THEN
        raise_application_error(-20010,'Output filename collision: ' || l_name);
      END IF;
      l_candidates(l_name) := TRUE;
    END LOOP;
    IF SYSDATE < l_start-2/86400 OR SYSDATE > l_start+25/86400 THEN
      raise_application_error(-20010,'Filename preflight exceeded its time window; retry.');
    END IF;
    l_name := l_candidates.FIRST;
    WHILE l_name IS NOT NULL LOOP
      l_reserved(l_name) := TRUE;
      l_name := l_candidates.NEXT(l_name);
    END LOOP;
  END;

  PROCEDURE read_output(p_name VARCHAR2, p_prefix VARCHAR2) IS
    l_line VARCHAR2(32767);
  BEGIN
    assert_true(p_prefix || ' returns filename', p_name IS NOT NULL);
    IF p_name IS NULL THEN
      raise_application_error(-20010,'Export returned NULL: ' || p_prefix);
    END IF;
    IF NOT l_reserved.EXISTS(p_name) OR SUBSTR(p_name,1,LENGTH(p_prefix)) <> p_prefix THEN
      raise_application_error(-20010,'Unexpected output filename; inspect manually: ' || p_name);
    END IF;
    assert_true(p_prefix || ' filename and timestamp',
      REGEXP_LIKE(p_name,'^[[:alnum:]_ ]+_[0-9]{8}_[0-9]{6}\.csv$'));
    assert_true(p_prefix || ' file exists',file_exists(p_name));
    l_lines.DELETE;
    l_handle := utl_file.fopen(c_dir,p_name,'R',32767);
    l_open := TRUE;
    LOOP
      BEGIN
        utl_file.get_line(l_handle,l_line);
      EXCEPTION WHEN NO_DATA_FOUND THEN EXIT;
      END;
      l_lines(l_lines.COUNT+1) := l_line;
    END LOOP;
    utl_file.fclose(l_handle);
    l_open := FALSE;
  END;

  FUNCTION has_line(p_line VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    FOR i IN 1..l_lines.COUNT LOOP
      IF l_lines(i) = p_line THEN RETURN TRUE; END IF;
    END LOOP;
    RETURN FALSE;
  END;

  PROCEDURE assert_header(p_name VARCHAR2,p_expected VARCHAR2) IS
  BEGIN
    IF l_lines.EXISTS(1) THEN
      assert_true(p_name,l_lines(1)=p_expected);
    ELSE
      assert_true(p_name,FALSE);
    END IF;
  END;

  PROCEDURE cleanup_files IS
    l_name VARCHAR2(255);
    l_error BOOLEAN := FALSE;
  BEGIN
    IF l_open THEN
      BEGIN
        utl_file.fclose(l_handle);
      EXCEPTION WHEN OTHERS THEN
        dbms_output.put_line('Cleanup close failed: ' || SQLERRM);
      END;
      l_open := FALSE;
    END IF;
    l_name := l_reserved.FIRST;
    WHILE l_name IS NOT NULL LOOP
      BEGIN
        IF file_exists(l_name) THEN utl_file.fremove(c_dir,l_name); END IF;
        IF file_exists(l_name) THEN l_error := TRUE; END IF;
      EXCEPTION WHEN OTHERS THEN
        l_error := TRUE;
        dbms_output.put_line('Cleanup failed for ' || l_name || ': ' || SQLERRM);
      END;
      l_name := l_reserved.NEXT(l_name);
    END LOOP;
    IF l_error THEN raise_application_error(-20010,'Output cleanup failed; inspect DATA_OUT.'); END IF;
  END;
BEGIN
  dbms_output.put_line('EXPORT regression tests');
  dbms_output.put_line('Fixture identifier: ' || l_guid);
  SELECT COUNT(*) INTO l_count FROM nls_session_parameters
   WHERE parameter='NLS_CALENDAR' AND value='GREGORIAN';
  IF l_count<>1 THEN raise_application_error(-20010,'NLS_CALENDAR must be GREGORIAN.'); END IF;
  SELECT (SELECT COUNT(*) FROM customer WHERE custid=c_cust)
       + (SELECT COUNT(*) FROM product WHERE prodid=c_prod)
       + (SELECT COUNT(*) FROM ord WHERE ordid=c_ord OR ordref=l_ref)
       INTO l_count FROM dual;
  IF l_count<>0 THEN raise_application_error(-20010,'Fixture IDs already in use.'); END IF;
  SELECT MIN(empno) INTO l_rep FROM emp WHERE ename IS NOT NULL;
  IF l_rep IS NULL THEN raise_application_error(-20010,'An EMP row with a name is required.'); END IF;
  SELECT ename INTO l_ename FROM emp WHERE empno=l_rep;

  -- DEMO: verify the header, row count and a known fixture in the full export.
  INSERT INTO demo(entry_date,memorandum) VALUES(DATE '2026-01-02',l_memo);
  SELECT COUNT(*) INTO l_expected FROM demo;
  reserve_names('demo_');
  l_filename := export.demo;
  read_output(l_filename,'demo_');
  assert_header('DEMO header','"Entry Date","Memorandum"');
  assert_true('DEMO row count',l_lines.COUNT=l_expected+1);
  assert_true('DEMO fixture date and memorandum',has_line('02/01/2026,"'||l_memo||'"'));

  -- ORDERS: an independent fixture, including fractional monetary fields.
  INSERT INTO customer(custid,name,repid) VALUES(c_cust,'Regression Customer',l_rep);
  INSERT INTO product(prodid,descrip) VALUES(c_prod,'Regression Product');
  INSERT INTO ord(ordid,ordref,orderdate,shipdate,commplan,custid,total)
    VALUES(c_ord,l_ref,DATE '2026-01-02',DATE '2026-01-03','A',c_cust,25.50);
  INSERT INTO item(ordid,itemid,prodid,actualprice,qty,itemtot)
    VALUES(c_ord,1,c_prod,12.75,2,25.50);
  SELECT COUNT(*) INTO l_expected
    FROM ord o JOIN customer c ON c.custid=o.custid JOIN emp e ON e.empno=c.repid
    LEFT JOIN item i ON i.ordid=o.ordid LEFT JOIN product p ON p.prodid=i.prodid;
  reserve_names('orders_');
  l_filename := export.orders;
  read_output(l_filename,'orders_');
  assert_header('ORDERS header','"Order ID","Order Ref","Order Date","Ship Date","Comm Plan","Total","Customer ID","Customer Name","Sales Rep","Item","Product ID","Description","Price","Qty","Item Total"');
  assert_true('ORDERS row count',l_lines.COUNT=l_expected+1);
  assert_true('ORDERS fixture fields and dot-decimal monetary values',
    has_line('-99999,"'||l_ref||'",02/01/2026,03/01/2026,"A",25.50,999999,"Regression Customer","'||l_ename||'",1,-999999,Regression Product,12.75,2,25.50'));

  -- STATS_EXPORT: fixed independent expected values, not calculated from the output.
  l_result := stats.get_stats_array(plsql_types.t_number_array(1.25,1.25,3.5));
  reserve_names('stats_'||l_tag||'_');
  l_filename := export.stats_export(l_result,l_tag||'! report',0.5);
  read_output(l_filename,'stats_'||l_tag||'_');
  assert_header('STATS_EXPORT title','"Name: ","'||l_tag||'! report"');
  assert_true('Frequency header',has_line('"KEY","FREQUENCY"'));
  assert_true('First frequency',has_line('1.2500000000,2'));
  assert_true('Second frequency',has_line('3.5000000000,1'));
  assert_true('Statistics header',has_line('"STATISTICS"'));
  assert_true('Sum',has_line('"Sum",6.0000000000'));
  assert_true('Total count',has_line('"N Total",3'));
  assert_true('Distinct count',has_line('"Distinct N",2'));
  assert_true('Mean',has_line('"Mean",2.0000000000'));
  assert_true('Median',has_line('"Median",1.2500000000'));
  assert_true('Mode',has_line('"Mode 1",1.2500000000'));
  assert_true('Lowest',has_line('"Lowest",1.2500000000'));
  assert_true('Highest',has_line('"Highest",3.5000000000'));
  assert_true('Range',has_line('"Range",2.2500000000'));
  assert_true('Population variance',has_line('"Variance Population",1.1250000000'));
  assert_true('Sample variance',has_line('"Variance Sample",1.6875000000'));
  assert_true('Population standard deviation',has_line('"Standard Deviation Population",1.0606601718'));
  assert_true('Sample standard deviation',has_line('"Standard Deviation Sample",1.2990381057'));
  assert_true('Interquartile range',has_line('"Interquartile Range",1.1250000000'));
  assert_true('Discrete percentile',has_line('"Percentile Discrete (0.50)",1.2500000000'));
  assert_true('Continuous percentile',has_line('"Percentile Continuous (0.50)",1.2500000000'));
  assert_true('Report line count',l_lines.COUNT=21);

  reserve_names('stats_'||l_empty_tag||'_');
  l_filename := export.stats_export(l_empty_result,l_empty_tag);
  read_output(l_filename,'stats_'||l_empty_tag||'_');
  assert_true('Empty statistics report contains error',has_line('ERROR: No statistics found.'));
  assert_true('Empty statistics report has two lines',l_lines.COUNT=2);

  -- PROJECT_STATS and PROJECT_STATS_DATA use a temporary project and observations.
  INSERT INTO stats_project(description) VALUES(l_project_desc)
    RETURNING stats_project_id INTO l_project;
  INSERT INTO stats_data(stats_project_id,description,stats_value) VALUES(l_project,'Alpha',1.25);
  INSERT INTO stats_data(stats_project_id,description,stats_value) VALUES(l_project,'Beta',1.25);
  INSERT INTO stats_data(stats_project_id,description,stats_value) VALUES(l_project,'Gamma',3.5);
  reserve_names('stats_'||TO_CHAR(l_project)||'_');
  l_filename := export.project_stats(l_project,l_result,0.5);
  read_output(l_filename,'stats_'||TO_CHAR(l_project)||'_');
  assert_header('PROJECT_STATS title','"Project ID: ",'||TO_CHAR(l_project)||',"Name: ","'||l_project_desc||'"');
  assert_true('PROJECT_STATS sum',has_line('"Sum",6.0000000000'));
  assert_true('PROJECT_STATS frequency',has_line('1.2500000000,2'));
  assert_true('PROJECT_STATS line count',l_lines.COUNT=21);

  reserve_names('stats_data_'||TO_CHAR(l_project)||'_');
  l_filename := export.project_stats_data(l_project);
  read_output(l_filename,'stats_data_'||TO_CHAR(l_project)||'_');
  assert_header('Raw project header','PROJECT,'||l_project_desc);
  assert_true('Raw Alpha observation',has_line('Alpha,1.25'));
  assert_true('Raw Beta observation',has_line('Beta,1.25'));
  assert_true('Raw Gamma observation',has_line('Gamma,3.5'));
  assert_true('Raw export exactly three observations',l_lines.COUNT=4);

  INSERT INTO stats_project(description) VALUES(l_project_desc||' Empty')
    RETURNING stats_project_id INTO l_empty_project;
  reserve_names('stats_data_'||TO_CHAR(l_empty_project)||'_');
  l_filename := export.project_stats_data(l_empty_project);
  read_output(l_filename,'stats_data_'||TO_CHAR(l_empty_project)||'_');
  assert_header('Empty raw project header','PROJECT,'||l_project_desc||' Empty');
  assert_true('Empty raw project header only',l_lines.COUNT=1);
  reserve_names('stats_'||TO_CHAR(l_empty_project)||'_');
  l_filename := export.project_stats(l_empty_project,l_empty_result);
  read_output(l_filename,'stats_'||TO_CHAR(l_empty_project)||'_');
  assert_true('Empty project report diagnostic',has_line('ERROR: No statistics found. Check data for project_id '||TO_CHAR(l_empty_project)||' in table STATS_DATA'));
  assert_true('Empty project report two lines',l_lines.COUNT=2);

  -- NULL project ID cannot match the primary key and must not create a file.
  l_filename := export.project_stats(NULL,l_result);
  assert_true('Missing project report returns NULL',l_filename IS NULL);
  l_filename := export.project_stats_data(NULL);
  assert_true('Missing raw project returns NULL',l_filename IS NULL);

  cleanup_files;
  assert_true('Temporary output files removed',TRUE);
  ROLLBACK;
  SELECT COUNT(*) INTO l_count FROM demo WHERE memorandum=l_memo;
  assert_true('DEMO fixture rolled back',l_count=0);
  SELECT COUNT(*) INTO l_count FROM item WHERE ordid=c_ord;
  assert_true('ITEM fixture rolled back',l_count=0);
  SELECT COUNT(*) INTO l_count FROM ord WHERE ordid=c_ord;
  assert_true('ORD fixture rolled back',l_count=0);
  SELECT COUNT(*) INTO l_count FROM customer WHERE custid=c_cust;
  assert_true('CUSTOMER fixture rolled back',l_count=0);
  SELECT COUNT(*) INTO l_count FROM product WHERE prodid=c_prod;
  assert_true('PRODUCT fixture rolled back',l_count=0);
  SELECT COUNT(*) INTO l_count FROM stats_data WHERE stats_project_id IN (l_project,l_empty_project);
  assert_true('STATS_DATA fixtures rolled back',l_count=0);
  SELECT COUNT(*) INTO l_count FROM stats_project WHERE stats_project_id IN (l_project,l_empty_project);
  assert_true('STATS_PROJECT fixtures rolled back',l_count=0);
  dbms_output.put_line('EXPORT tests: '||l_pass||' passed, '||l_fail||' failed');
  dbms_output.put_line('Temporary files removed and database changes rolled back.');
  IF l_fail>0 THEN raise_application_error(-20099,'EXPORT regression tests failed.'); END IF;
EXCEPTION WHEN OTHERS THEN
  -- A failed export can leave a UTL_FILE handle open; this is a dedicated session.
  BEGIN utl_file.fclose_all; EXCEPTION WHEN OTHERS THEN NULL; END;
  l_open := FALSE;
  BEGIN cleanup_files; EXCEPTION WHEN OTHERS THEN dbms_output.put_line(SQLERRM); END;
  ROLLBACK;
  RAISE;
END;
/
ROLLBACK;
