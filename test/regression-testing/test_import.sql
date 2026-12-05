-- IMPORT package regression tests. Run as APPSDEMO on a test installation.
-- Stop all import batch processes before running. Use a clean SQL*Plus session.
-- DATA_IN, DATA_IN_PROCESSED and DATA_IN_ERROR must be writable.
-- Requires at least one CUSTOMER and an unused product ID -999999.
-- Temporary rows are rolled back; sequence and identity values may advance.
-- Expected validation and archive-move errors produce diagnostic messages.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_token VARCHAR2(32) := RAWTOHEX(SYS_GUID());
  l_prefix VARCHAR2(60) := 'reg_import_' || l_token || '_';
  l_files SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'demo_ok.csv','demo_bad.csv','demo_header.csv',
    'order_ok.csv','order_bad.csv','order_collision.csv',
    'stats_ok.csv','stats_bad.csv','stats_header.csv','missing.csv');
  l_dirs SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    plsql_constants.import_directory,
    plsql_constants.import_processed_dir,
    plsql_constants.import_error_dir);
  l_demo_header CONSTANT VARCHAR2(100) := '"Entry Date","Memorandum"';
  l_ord_header CONSTANT VARCHAR2(100) := '"Ord Ref","Order Date","Comm","Customer","Ship Date","Product","Qty"';
  l_ref_ok ord.ordref%TYPE := 'R' || SUBSTR(l_token,1,9);
  l_ref_bad ord.ordref%TYPE := 'S' || SUBSTR(l_token,1,9);
  l_ref_collision ord.ordref%TYPE := 'T' || SUBSTR(l_token,1,9);
  l_customer customer.custid%TYPE;
  l_product CONSTANT NUMBER := -999999;
  l_ordid ord.ordid%TYPE;
  l_memo VARCHAR2(100) := 'Regression ' || l_token;
  l_project_a VARCHAR2(100) := 'RegA_' || l_token;
  l_project_b VARCHAR2(100) := 'RegB_' || l_token;
  l_project_bad VARCHAR2(100) := 'RegC_' || l_token;
  l_project_empty VARCHAR2(100) := 'RegD_' || l_token;
  l_ids import.tb_project;
  l_a stats_project.stats_project_id%TYPE;
  l_b stats_project.stats_project_id%TYPE;
  l_n NUMBER;
  l_v NUMBER;
  l_pass PLS_INTEGER := 0;
  l_owned BOOLEAN := FALSE;
  l_savepoint BOOLEAN := FALSE;

  PROCEDURE assert_true(p_name VARCHAR2, p_ok BOOLEAN) IS
  BEGIN
    IF p_ok THEN
      l_pass := l_pass + 1;
      dbms_output.put_line('PASS: ' || p_name);
    ELSE
      dbms_output.put_line('FAIL: ' || p_name);
      raise_application_error(-20090, 'IMPORT regression failed: ' || p_name);
    END IF;
  END;

  FUNCTION exists_file(p_dir VARCHAR2, p_suffix VARCHAR2) RETURN BOOLEAN IS
    l_exists BOOLEAN;
    l_length NUMBER;
    l_block NUMBER;
  BEGIN
    utl_file.fgetattr(p_dir,l_prefix||p_suffix,l_exists,l_length,l_block);
    RETURN l_exists;
  END;

  PROCEDURE write_file(p_suffix VARCHAR2, p_lines SYS.ODCIVARCHAR2LIST,
                       p_dir VARCHAR2 DEFAULT plsql_constants.import_directory) IS
    l_f utl_file.file_type;
    l_open BOOLEAN := FALSE;
  BEGIN
    IF exists_file(p_dir,p_suffix) THEN
      raise_application_error(-20091,'Fixture already exists: '||p_dir||'/'||l_prefix||p_suffix);
    END IF;
    l_f := utl_file.fopen(p_dir,l_prefix||p_suffix,'w',32767);
    l_open := TRUE;
    FOR i IN 1..p_lines.COUNT LOOP
      utl_file.put_line(l_f,p_lines(i));
    END LOOP;
    utl_file.fclose(l_f);
    l_open := FALSE;
  EXCEPTION WHEN OTHERS THEN
    IF l_open THEN
      BEGIN utl_file.fclose(l_f); EXCEPTION WHEN OTHERS THEN NULL; END;
    END IF;
    RAISE;
  END;

  FUNCTION first_line(p_dir VARCHAR2, p_suffix VARCHAR2) RETURN VARCHAR2 IS
    l_f utl_file.file_type;
    l_line VARCHAR2(32767);
    l_open BOOLEAN := FALSE;
  BEGIN
    l_f := utl_file.fopen(p_dir,l_prefix||p_suffix,'r',32767);
    l_open := TRUE;
    utl_file.get_line(l_f,l_line);
    utl_file.fclose(l_f);
    RETURN l_line;
  EXCEPTION WHEN OTHERS THEN
    IF l_open THEN
      BEGIN utl_file.fclose(l_f); EXCEPTION WHEN OTHERS THEN NULL; END;
    END IF;
    RAISE;
  END;

  PROCEDURE cleanup_files IS
    l_failed BOOLEAN := FALSE;
  BEGIN
    IF NOT l_owned THEN RETURN; END IF;
    FOR i IN 1..l_dirs.COUNT LOOP
      FOR j IN 1..l_files.COUNT LOOP
        BEGIN
          IF exists_file(l_dirs(i),l_files(j)) THEN
            utl_file.fremove(l_dirs(i),l_prefix||l_files(j));
          END IF;
        EXCEPTION WHEN OTHERS THEN
          l_failed := TRUE;
          dbms_output.put_line('Cleanup failed: '||l_dirs(i)||'/'||l_prefix||l_files(j)||': '||SQLERRM);
        END;
      END LOOP;
    END LOOP;
    IF l_failed THEN raise_application_error(-20092,'Temporary file cleanup failed'); END IF;
  END;

  PROCEDURE assert_outcome(p_suffix VARCHAR2, p_success BOOLEAN,
                           p_collision BOOLEAN DEFAULT FALSE) IS
    l_count NUMBER;
  BEGIN
    assert_true(p_suffix||' source absent', NOT exists_file(l_dirs(1),p_suffix));
    assert_true(p_suffix||' processed location',
      exists_file(l_dirs(2),p_suffix) = (p_success OR p_collision));
    assert_true(p_suffix||' error location', exists_file(l_dirs(3),p_suffix) = (NOT p_success));
    SELECT COUNT(*) INTO l_count FROM importcsv WHERE filename=l_prefix||p_suffix;
    assert_true(p_suffix||' staging cleared', l_count=0);
    SELECT COUNT(*) INTO l_count FROM importerror WHERE filename=l_prefix||p_suffix;
    assert_true(p_suffix||' diagnostics', (p_success AND l_count=0) OR (NOT p_success AND l_count>0));
  END;

  FUNCTION order_line(p_ref VARCHAR2,p_qty VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_ref||',01/12/2026,A,'||TO_CHAR(l_customer,'FM9999990')||
      ',02/12/2026,'||TO_CHAR(l_product,'FM9999990')||','||p_qty;
  END;
BEGIN
  dbms_output.put_line('IMPORT regression tests');
  dbms_output.put_line('Test file prefix: '||l_prefix);
  -- Establish ownership of all possible test filenames before writing anything.
  FOR i IN 1..l_dirs.COUNT LOOP
    FOR j IN 1..l_files.COUNT LOOP
      IF exists_file(l_dirs(i),l_files(j)) THEN
        raise_application_error(-20091,'Test filename collision; no fixtures created');
      END IF;
    END LOOP;
  END LOOP;
  l_owned := TRUE;
  SAVEPOINT import_regression_start;
  l_savepoint := TRUE;
  SELECT MIN(custid) INTO l_customer FROM customer;
  IF l_customer IS NULL THEN raise_application_error(-20093,'A CUSTOMER row is required'); END IF;
  SELECT COUNT(*) INTO l_n FROM product WHERE prodid=l_product;
  IF l_n<>0 THEN raise_application_error(-20093,'Test product -999999 already exists'); END IF;
  SELECT COUNT(*) INTO l_n FROM ord WHERE ordref IN (l_ref_ok,l_ref_bad,l_ref_collision);
  IF l_n<>0 THEN raise_application_error(-20093,'Test order reference already exists'); END IF;
  INSERT INTO product(prodid,descrip) VALUES(l_product,'Regression test product');
  INSERT INTO price(prodid,stdprice,minprice,startdate,enddate)
    VALUES(l_product,10,8,TRUNC(SYSDATE)-1,NULL);

  -- DEMO: successful import and rejection paths.
  write_file('demo_ok.csv',SYS.ODCIVARCHAR2LIST(l_demo_header,
    '01/02/2098,"'||l_memo||'"'));
  assert_true('DEMO valid file succeeds',import.demo_imp(l_prefix||'demo_ok.csv'));
  SELECT COUNT(*) INTO l_n FROM demo WHERE memorandum=l_memo AND entry_date=DATE '2098-02-01';
  assert_true('DEMO row and date match',l_n=1);
  assert_outcome('demo_ok.csv',TRUE);

  write_file('demo_bad.csv',SYS.ODCIVARCHAR2LIST(l_demo_header,'not-a-date,'||l_memo));
  assert_true('DEMO invalid date rejected',NOT import.demo_imp(l_prefix||'demo_bad.csv'));
  assert_outcome('demo_bad.csv',FALSE);
  SELECT COUNT(*) INTO l_n FROM demo WHERE memorandum=l_memo;
  assert_true('DEMO invalid file inserts no row',l_n=1);

  write_file('demo_header.csv',SYS.ODCIVARCHAR2LIST(l_demo_header));
  assert_true('DEMO header-only rejected',NOT import.demo_imp(l_prefix||'demo_header.csv'));
  assert_outcome('demo_header.csv',FALSE);

  assert_true('DEMO missing file rejected',NOT import.demo_imp(l_prefix||'missing.csv'));
  SELECT COUNT(*) INTO l_n FROM importerror WHERE filename=l_prefix||'missing.csv';
  assert_true('Missing file diagnostics retained',l_n>0);
  SELECT COUNT(*) INTO l_n FROM importcsv WHERE filename=l_prefix||'missing.csv';
  assert_true('Missing file has no staging rows',l_n=0);

  -- ORD: two lines for a single order, with known current price.
  write_file('order_ok.csv',SYS.ODCIVARCHAR2LIST(l_ord_header,
    order_line(l_ref_ok,'2'),order_line(l_ref_ok,'3')));
  assert_true('ORD valid file succeeds',import.ord_imp(l_prefix||'order_ok.csv'));
  SELECT COUNT(*),MAX(ordid),MAX(total) INTO l_n,l_ordid,l_v FROM ord WHERE ordref=l_ref_ok;
  assert_true('ORD one header',l_n=1);
  assert_true('ORD total equals 50',l_v=50);
  SELECT COUNT(*) INTO l_n FROM ord WHERE ordid=l_ordid AND custid=l_customer
    AND orderdate=DATE '2026-12-01' AND shipdate=DATE '2026-12-02' AND commplan='A';
  assert_true('ORD header fields',l_n=1);
  SELECT COUNT(*) INTO l_n FROM item WHERE ordid=l_ordid;
  assert_true('ORD two items',l_n=2);
  SELECT COUNT(*) INTO l_n FROM item WHERE ordid=l_ordid AND prodid=l_product AND actualprice=10
    AND ((itemid=1 AND qty=2 AND itemtot=20) OR (itemid=2 AND qty=3 AND itemtot=30));
  assert_true('ORD line numbering, prices, quantities and totals',l_n=2);
  assert_outcome('order_ok.csv',TRUE);

  write_file('order_bad.csv',SYS.ODCIVARCHAR2LIST(l_ord_header,order_line(l_ref_bad,'0')));
  assert_true('ORD zero quantity rejected',NOT import.ord_imp(l_prefix||'order_bad.csv'));
  assert_outcome('order_bad.csv',FALSE);
  SELECT COUNT(*) INTO l_n FROM ord WHERE ordref=l_ref_bad;
  assert_true('ORD rejected file inserts no header',l_n=0);

  -- Deliberately collide with a test-only processed file. The order must roll back.
  write_file('order_collision.csv',SYS.ODCIVARCHAR2LIST('REGRESSION SENTINEL'),l_dirs(2));
  write_file('order_collision.csv',SYS.ODCIVARCHAR2LIST(l_ord_header,order_line(l_ref_collision,'1')));
  assert_true('ORD archive collision returns failure',NOT import.ord_imp(l_prefix||'order_collision.csv'));
  assert_outcome('order_collision.csv',FALSE,TRUE);
  SELECT COUNT(*) INTO l_n FROM ord WHERE ordref=l_ref_collision;
  assert_true('ORD archive collision rolls back header',l_n=0);
  SELECT COUNT(*) INTO l_n FROM item WHERE prodid=l_product;
  assert_true('Rejected orders leave no additional items',l_n=2);
  assert_true('ORD processed collision sentinel unchanged',first_line(l_dirs(2),'order_collision.csv')='REGRESSION SENTINEL');

  -- STATS: two projects and three observations in one file.
  write_file('stats_ok.csv',SYS.ODCIVARCHAR2LIST('PROJECT,'||l_project_a,'One,2','Two,4',
    'PROJECT,'||l_project_b,'Three,9'));
  l_ids := import.stats_imp(l_prefix||'stats_ok.csv');
  assert_true('STATS valid file returns collection',l_ids IS NOT NULL);
  assert_true('STATS returns two project IDs',l_ids.COUNT=2);
  l_a := l_ids(1); l_b := l_ids(2);
  assert_true('STATS project IDs distinct and positive',l_a>0 AND l_b>0 AND l_a<>l_b);
  SELECT COUNT(*) INTO l_n FROM stats_project WHERE (stats_project_id=l_a AND description=l_project_a)
    OR (stats_project_id=l_b AND description=l_project_b);
  assert_true('STATS project descriptions and IDs',l_n=2);
  SELECT COUNT(*),SUM(stats_value) INTO l_n,l_v FROM stats_data WHERE stats_project_id=l_a;
  assert_true('STATS first project two observations and sum 6',l_n=2 AND l_v=6);
  SELECT COUNT(*) INTO l_n FROM stats_data WHERE stats_project_id=l_a AND
    ((description='One' AND stats_value=2) OR (description='Two' AND stats_value=4));
  assert_true('STATS first project labels and values',l_n=2);
  SELECT COUNT(*) INTO l_n FROM stats_data WHERE stats_project_id=l_b AND description='Three' AND stats_value=9;
  assert_true('STATS second project label and value',l_n=1);
  SELECT COUNT(*) INTO l_n FROM stats_data WHERE stats_project_id=l_b;
  assert_true('STATS second project exactly one observation',l_n=1);
  assert_outcome('stats_ok.csv',TRUE);

  write_file('stats_bad.csv',SYS.ODCIVARCHAR2LIST('PROJECT,'||l_project_bad,'Bad,abc'));
  l_ids := import.stats_imp(l_prefix||'stats_bad.csv');
  assert_true('STATS nonnumeric observation rejected',l_ids IS NULL);
  assert_outcome('stats_bad.csv',FALSE);
  SELECT COUNT(*) INTO l_n FROM stats_project WHERE description=l_project_bad;
  assert_true('STATS invalid data inserts no project',l_n=0);

  write_file('stats_header.csv',SYS.ODCIVARCHAR2LIST('PROJECT,'||l_project_empty));
  l_ids := import.stats_imp(l_prefix||'stats_header.csv');
  assert_true('STATS header-only rejected',l_ids IS NULL);
  assert_outcome('stats_header.csv',FALSE);
  SELECT COUNT(*) INTO l_n FROM stats_project WHERE description=l_project_empty;
  assert_true('STATS empty project not created',l_n=0);

  cleanup_files;
  FOR i IN 1..l_dirs.COUNT LOOP
    FOR j IN 1..l_files.COUNT LOOP
      IF exists_file(l_dirs(i),l_files(j)) THEN
        raise_application_error(-20092,'Fixture remains after cleanup');
      END IF;
    END LOOP;
  END LOOP;
  assert_true('All temporary files removed',TRUE);
  -- Rollback to the outer savepoint also detects an unexpected internal COMMIT.
  ROLLBACK TO import_regression_start;
  l_savepoint := FALSE;
  SELECT COUNT(*) INTO l_n FROM demo WHERE memorandum=l_memo;
  assert_true('DEMO fixture rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM ord WHERE ordref IN (l_ref_ok,l_ref_bad,l_ref_collision);
  assert_true('ORD fixtures rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM item WHERE ordid=l_ordid;
  assert_true('ITEM fixtures rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM stats_project WHERE description IN (l_project_a,l_project_b,l_project_bad,l_project_empty);
  assert_true('STATS_PROJECT fixtures rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM stats_data WHERE stats_project_id IN (l_a,l_b);
  assert_true('STATS_DATA fixtures rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM importerror WHERE SUBSTR(filename,1,LENGTH(l_prefix))=l_prefix;
  assert_true('IMPORTERROR diagnostics rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM importcsv WHERE SUBSTR(filename,1,LENGTH(l_prefix))=l_prefix;
  assert_true('IMPORTCSV fixtures rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM applog WHERE INSTR(message,l_prefix)>0;
  assert_true('APPLOG test messages rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM product WHERE prodid=l_product;
  assert_true('PRODUCT fixture rolled back',l_n=0);
  SELECT COUNT(*) INTO l_n FROM price WHERE prodid=l_product;
  assert_true('PRICE fixture rolled back',l_n=0);
  dbms_output.put_line('IMPORT tests: '||l_pass||' passed, 0 failed');
  dbms_output.put_line('Temporary files removed and database changes rolled back.');
EXCEPTION WHEN OTHERS THEN
  dbms_output.put_line('IMPORT tests stopped after '||l_pass||' passed: '||SQLERRM);
  BEGIN cleanup_files; EXCEPTION WHEN OTHERS THEN dbms_output.put_line(SQLERRM); END;
  IF l_savepoint THEN
    BEGIN ROLLBACK TO import_regression_start;
    EXCEPTION WHEN OTHERS THEN dbms_output.put_line('Rollback to savepoint failed: '||SQLERRM); ROLLBACK; END;
  END IF;
  RAISE;
END;
/
ROLLBACK;
