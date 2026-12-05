-- UTIL_FILE regression tests. Run as APPSDEMO in a fresh test session.
-- DATA_IN and DATA_IN_PROCESSED must be writable Oracle directories.
-- Do not run import batches concurrently. Expected error diagnostics are normal.
-- Database rows are rolled back; sequence/identity values may advance.
-- Filesystem changes are not transactional: only unique test files are removed.
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
DECLARE
  l_in CONSTANT VARCHAR2(128) := util_file.gc_import_directory;
  l_processed CONSTANT VARCHAR2(128) := util_file.gc_import_processed_dir;
  l_prefix CONSTANT VARCHAR2(80) := 'reg_util_file_' || RAWTOHEX(SYS_GUID());
  l_csv CONSTANT VARCHAR2(100) := l_prefix || '_data.csv';
  l_empty CONSTANT VARCHAR2(100) := l_prefix || '_empty.csv';
  l_missing CONSTANT VARCHAR2(100) := l_prefix || '_missing.csv';
  l_source CONSTANT VARCHAR2(100) := l_prefix || '_source.csv';
  l_dest CONSTANT VARCHAR2(100) := l_prefix || '_dest.csv';
  l_fileid NUMBER;
  l_count NUMBER;
  l_result NUMBER;
  l_error NUMBER;
  l_pass PLS_INTEGER := 0;
  l_fail PLS_INTEGER := 0;
  l_cleanup_allowed BOOLEAN := FALSE;
  l_cleanup_failed BOOLEAN := FALSE;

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

  FUNCTION file_exists(p_dir VARCHAR2, p_name VARCHAR2) RETURN BOOLEAN IS
    l_exists BOOLEAN;
    l_length NUMBER;
    l_block_size BINARY_INTEGER;
  BEGIN
    utl_file.fgetattr(p_dir, p_name, l_exists, l_length, l_block_size);
    RETURN l_exists;
  END;

  PROCEDURE create_file(p_dir VARCHAR2, p_name VARCHAR2,
                        p_line1 VARCHAR2 DEFAULT NULL,
                        p_line2 VARCHAR2 DEFAULT NULL,
                        p_line3 VARCHAR2 DEFAULT NULL) IS
    l_handle utl_file.file_type;
    l_open BOOLEAN := FALSE;
  BEGIN
    IF file_exists(p_dir, p_name) THEN
      raise_application_error(-20097, 'Test filename already exists: ' || p_name);
    END IF;
    l_handle := utl_file.fopen(p_dir, p_name, 'w', 32767);
    l_open := TRUE;
    IF p_line1 IS NOT NULL THEN utl_file.put_line(l_handle, p_line1); END IF;
    IF p_line2 IS NOT NULL THEN utl_file.put_line(l_handle, p_line2); END IF;
    IF p_line3 IS NOT NULL THEN utl_file.put_line(l_handle, p_line3); END IF;
    utl_file.fclose(l_handle);
    l_open := FALSE;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_open THEN
        BEGIN utl_file.fclose(l_handle); EXCEPTION WHEN OTHERS THEN NULL; END;
      END IF;
      RAISE;
  END;

  FUNCTION read_first_line(p_dir VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l_handle utl_file.file_type;
    l_open BOOLEAN := FALSE;
    l_line VARCHAR2(32767);
  BEGIN
    l_handle := utl_file.fopen(p_dir, p_name, 'r', 32767);
    l_open := TRUE;
    utl_file.get_line(l_handle, l_line);
    utl_file.fclose(l_handle);
    l_open := FALSE;
    RETURN l_line;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_open THEN
        BEGIN utl_file.fclose(l_handle); EXCEPTION WHEN OTHERS THEN NULL; END;
      END IF;
      RAISE;
  END;

  PROCEDURE remove_test_file(p_dir VARCHAR2, p_name VARCHAR2) IS
  BEGIN
    IF file_exists(p_dir, p_name) THEN
      utl_file.fremove(p_dir, p_name);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      l_cleanup_failed := TRUE;
      dbms_output.put_line('CLEANUP FAILED: ' || p_dir || '/' || p_name || ' ' || SQLERRM);
  END;

  PROCEDURE cleanup_files IS
  BEGIN
    IF l_cleanup_allowed THEN
      remove_test_file(l_in, l_csv);
      remove_test_file(l_in, l_empty);
      remove_test_file(l_in, l_source);
      remove_test_file(l_processed, l_dest);
    END IF;
  END;
BEGIN
  dbms_output.put_line('UTIL_FILE regression tests');
  dbms_output.put_line('Test file prefix: ' || l_prefix);
  -- Check all fixture names before allowing cleanup or creating any files.
  IF file_exists(l_in, l_csv) OR file_exists(l_in, l_empty) OR
     file_exists(l_in, l_missing) OR file_exists(l_in, l_source) OR
     file_exists(l_processed, l_dest) THEN
    raise_application_error(-20097, 'Test filename collision; no files created.');
  END IF;
  l_cleanup_allowed := TRUE;

  create_file(l_in, l_csv, 'CODE,DESCRIPTION', '1,Alpha', '2,"Beta,Gamma"');
  assert_true('CSV fixture exists', file_exists(l_in, l_csv));
  l_fileid := util_file.load_csv(l_csv);
  assert_true('LOAD_CSV returns positive FILEID', l_fileid > 0);
  SELECT COUNT(*) INTO l_count FROM importcsv WHERE fileid = l_fileid;
  assert_true('Three staging rows loaded', l_count = 3);
  SELECT COUNT(*) INTO l_count FROM importcsv
    WHERE fileid = l_fileid AND filename = l_csv;
  assert_true('All rows have correct filename', l_count = 3);
  SELECT COUNT(*) INTO l_count FROM importcsv
    WHERE fileid = l_fileid AND filename = l_csv AND csv_rec = 'CODE,DESCRIPTION';
  assert_true('Header loaded unchanged', l_count = 1);
  SELECT COUNT(*) INTO l_count FROM importcsv
    WHERE fileid = l_fileid AND filename = l_csv AND csv_rec = '1,Alpha';
  assert_true('First data row loaded unchanged', l_count = 1);
  SELECT COUNT(*) INTO l_count FROM importcsv
    WHERE fileid = l_fileid AND filename = l_csv AND csv_rec = '2,"Beta,Gamma"';
  assert_true('Quoted comma loaded unchanged', l_count = 1);
  SELECT COUNT(DISTINCT recid) INTO l_count FROM importcsv WHERE fileid = l_fileid;
  assert_true('Three distinct generated RECIDs', l_count = 3);
  assert_true('LOAD_CSV leaves source file in place', file_exists(l_in, l_csv));
  -- Avoid touching other staging data if a broken LOAD_CSV returned a wrong ID.
  SELECT COUNT(*) INTO l_count FROM importcsv
    WHERE fileid = l_fileid AND (filename <> l_csv OR filename IS NULL);
  IF l_fileid IS NULL OR l_fileid <= 0 OR l_count <> 0 THEN
    raise_application_error(-20097, 'Unsafe FILEID returned; stopping before DELETE_CSV.');
  END IF;
  l_result := util_file.delete_csv(l_fileid);
  assert_true('DELETE_CSV returns three deleted rows', l_result = 3);
  SELECT COUNT(*) INTO l_count FROM importcsv WHERE fileid = l_fileid;
  assert_true('Staging rows deleted', l_count = 0);
  l_result := util_file.delete_csv(l_fileid);
  assert_true('Deleting absent FILEID returns zero', l_result = 0);

  l_result := util_file.load_csv(l_missing);
  assert_true('Missing file returns -1', l_result = -1);
  SELECT COUNT(*) INTO l_count FROM importcsv WHERE filename = l_missing;
  assert_true('Missing file creates no staging rows', l_count = 0);
  create_file(l_in, l_empty);
  l_error := 0;
  BEGIN
    l_result := util_file.load_csv(l_empty);
  EXCEPTION WHEN OTHERS THEN l_error := SQLCODE;
  END;
  assert_true('Empty file raises ORA-20010', l_error = -20010);
  SELECT COUNT(*) INTO l_count FROM importcsv WHERE filename = l_empty;
  assert_true('Empty file creates no staging rows', l_count = 0);
  assert_true('Empty source file retained', file_exists(l_in, l_empty));

  -- Successful move across Oracle directories.
  create_file(l_in, l_source, 'original source');
  util_file.rename_file(l_in, l_source, l_processed, l_dest, FALSE, TRUE);
  assert_true('Rename removes source', NOT file_exists(l_in, l_source));
  assert_true('Rename creates destination', file_exists(l_processed, l_dest));
  assert_true('Rename preserves content', read_first_line(l_processed, l_dest) = 'original source');

  -- Destination collision: legacy log-only and strict error propagation.
  create_file(l_in, l_source, 'replacement source');
  l_error := 0;
  BEGIN
    util_file.rename_file(l_in, l_source, l_processed, l_dest);
  EXCEPTION WHEN OTHERS THEN l_error := SQLCODE;
  END;
  assert_true('Default collision does not propagate', l_error = 0);
  assert_true('Default collision retains source', file_exists(l_in, l_source));
  assert_true('Default collision retains destination content',
              read_first_line(l_processed, l_dest) = 'original source');
  l_error := 0;
  BEGIN
    util_file.rename_file(l_in, l_source, l_processed, l_dest, FALSE, TRUE);
  EXCEPTION WHEN OTHERS THEN l_error := SQLCODE;
  END;
  assert_true('Strict collision propagates error', l_error <> 0);
  assert_true('Strict collision retains source content',
              read_first_line(l_in, l_source) = 'replacement source');
  assert_true('Strict collision retains destination content',
              read_first_line(l_processed, l_dest) = 'original source');

  -- Explicit overwrite of our own temporary fixture only.
  util_file.rename_file(l_in, l_source, l_processed, l_dest, TRUE, TRUE);
  assert_true('Overwrite removes source', NOT file_exists(l_in, l_source));
  assert_true('Overwrite replaces destination content',
              read_first_line(l_processed, l_dest) = 'replacement source');

  cleanup_files;
  assert_true('File cleanup succeeded', NOT l_cleanup_failed);
  assert_true('CSV fixture removed', NOT file_exists(l_in, l_csv));
  assert_true('Empty fixture removed', NOT file_exists(l_in, l_empty));
  assert_true('Rename source absent', NOT file_exists(l_in, l_source));
  assert_true('Rename destination removed', NOT file_exists(l_processed, l_dest));
  ROLLBACK;
  SELECT COUNT(*) INTO l_count FROM importcsv
    WHERE filename IN (l_csv, l_empty, l_missing);
  assert_true('No test staging rows remain', l_count = 0);
  SELECT COUNT(*) INTO l_count FROM applog WHERE INSTR(message, l_prefix) > 0;
  assert_true('Temporary log rows rolled back', l_count = 0);
  dbms_output.put_line('UTIL_FILE tests: ' || l_pass || ' passed, ' || l_fail || ' failed');
  IF l_fail > 0 THEN
    raise_application_error(-20099, 'UTIL_FILE regression tests failed.');
  END IF;
  dbms_output.put_line('Temporary files removed and database changes rolled back.');
EXCEPTION
  WHEN OTHERS THEN
    cleanup_files;
    ROLLBACK;
    RAISE;
END;
/
