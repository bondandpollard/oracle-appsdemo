CREATE OR REPLACE PACKAGE import AS
  /*
  ** (c) Bond and Pollard Ltd 2022
  ** This software is free to use and modify at your own risk.
  ** 
  ** Module Name   : import
  ** Description   : Import CSV data
  **
  ** Companion application: Bond and Pollard Ltd C++ Statistics (stats.cpp).
  ** GitHub repository: https://github.com/bondandpollard/statistics
  ** References to the C++ statistics application below mean this program.
  **
  **------------------------------------------------------------------------
  ** Modification History
  **  
  ** Date             Name                Description
  **------------------------------------------------------------------------
  ** 24/06/2022       Ian Bond            Program created
  ** 05/03/2025       Ian Bond            ord_imp: use shorthand to assign ordid_seq.NEXTVAL
  **                                      to l_ordid
  ** 16/02/2026       Ian Bond            Ord_imp handle null fields.
  ** 10/03/2026       Ian Bond            Add stats_imp to load CSV data into STATS_DATA
  ** 18/03/2026       Ian Bond            Amend stats_imp to handle CSV structure for multiple
  **                                      projects, grouped into header record followed by data.
  ** 24/03/2026       Ian Bond            Amend stats_imp to return table of project_id
  ** 25/05/2026       Ian Bond            Improve documentation in comments re commit.
  ** 28/11/2026       Ian Bond            Check staging cleanup and archive movement; validate order quantity.
  **                                      Clarify file recovery and transaction outcomes.
  ** 28/11/2026       Ian Bond            Reject demo files with no data and statistics projects without data;
  **                                      correct statistics project error key extraction.
  ** 29/11/2026       Ian Bond            Document raw-data interchange and report formats;
  **                                      identify the companion C++ Statistics GitHub repository.
  ** 05/12/2026       Ian Bond            Align comments with tested import and transaction behaviour.
  */
  

  /*
  **Global constants
  */
  gc_import_directory      CONSTANT plsql_constants.filenamelength_t    := plsql_constants.import_directory;
  gc_import_error_dir      CONSTANT plsql_constants.filenamelength_t    := plsql_constants.import_error_dir;
  gc_import_processed_dir  CONSTANT plsql_constants.filenamelength_t    := plsql_constants.import_processed_dir;
  gc_export_directory      CONSTANT plsql_constants.filenamelength_t    := plsql_constants.export_directory;
  gc_error                 CONSTANT plsql_constants.severity_error%TYPE := plsql_constants.severity_error;
  gc_info                  CONSTANT plsql_constants.severity_info%TYPE  := plsql_constants.severity_info;
  gc_warn                  CONSTANT plsql_constants.severity_warn%TYPE  := plsql_constants.severity_warn;

  /*
  ** Global exceptions
  */
  e_file_not_found EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_file_not_found,-20000);

  e_invalid_data EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_invalid_data,-20001);

  e_duplicate_ordref EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_duplicate_ordref,-20002);

  e_ordid_value_error EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_ordid_value_error,-20003);
  
  e_null_field EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_null_field,-20004);
  
  
  /*
  ** TYPES
  */
  TYPE tb_project IS TABLE OF PLS_INTEGER;
 
  
  /*
  ** Public functions and procedures
  */
  
  /*
  ** demo_imp - Import data from a CSV file into the Demo table.
  **
  ** User Guide:
  ** 1. Copy a complete CSV file (DEMO*.CSV) with a unique filename to DATA_HOME/RECEIVED.
  ** 2. Run import_demo from APP_HOME/com; check the batch ERRORLEVEL (0 or 1).
  ** 3. Check DATA_HOME/DATA_IN/processed or DATA_HOME/DATA_IN/error.
  **    A file left in DATA_IN requires investigation; it is not retried automatically.
  ** 4. Check APPLOG and the import_errors SQL report for diagnostics.
  ** 5. Verify the committed data and file location. Before resubmission, confirm that no data
  **    from the file was committed; retain a backup and use a new unique filename.
  **
  ** This function operates as follows:
  **  1. Set savepoint before_load_csv before loading the file.
  **  2. Calls the package function UTIL_FILE.LOAD_CSV to load data from a CSV file into the 
  **     IMPORTCSV staging table. 
  **  3. The load_csv function returns an integer FILEID, which identifies the group of records loaded
  **     from the CSV file into the staging table.
  **  3.1. If the file was not found, report error and return with status FALSE (failed).
  **  4. Validate the data in IMPORTCSV matching FILEID. Empty files are rejected by LOAD_CSV.
  **     Reject files containing no demo data (including header-only files).
  **  4.1. Set field KEY_VALUE in IMPORTCSV to a value that identifies the data, in this 
  **       case it will be the text of the first field, ENTRY_DATE. Uniqueness is not enforced.
  **  4.2. Record all validation errors found in the IMPORTERROR table. Include KEY_VALUE field as a reference.
  **  5. If data fails validation:
  **  5.1. Delete staging rows for this FILEID; check the result and raise on failure.
  **  5.2. Attempt to move the CSV file to the error directory; recover manually if this fails.
  **  5.3. Return with status FALSE (failed).
  **  6. If data passes validation:
  **  6.1. Insert data into the DEMO table.
  **  6.2. Delete old error messages from the IMPORTERROR table for the data successfully imported,
  **       using the KEY_VALUE column of IMPORTCSV.
  **  6.3. Delete staging rows for this FILEID; check the result and raise on failure.
  **  6.4. Move the CSV to the processed directory; propagate any archive move failure.
  **  6.5. Return with status TRUE (succeeded).
  **  7. If an unexpected error occurs during loading, validation or import:
  **  7.1. Rollback data to savepoint before data was loaded into staging table.
  **  7.2. Log error in APPLOG, IMPORTERROR.
  **  7.3. Attempt to move the CSV file to the error directory; if the move fails, recover manually.
  **  7.4. Return with status FALSE (failed).
  **
  **
  ** Commit - Transaction Processing:
  **  The PL/SQL program does not commit data. This is handled by the calling application.
  **  If validation failed:
  **    Delete staging rows rather than roll back, so validation diagnostics can be retained.
  **    Errors are logged in table IMPORTERROR pending commit.
  **    Staging rows for this FILEID are deleted, pending commit.
  **    Control returns to the caller with a value FALSE (failed).
  **  If validation succeeded:
  **    Previous errors matching the imported KEY_VALUE values are deleted; unrelated errors may remain.
  **    Rows are inserted into the DEMO table.
  **    Staging rows for this FILEID are deleted, pending commit.
  **    Control returns to the caller with a value TRUE (succeeded).
  **    If an unexpected import error occurs:
  **      A ROLLBACK is issued and the data rolls back to the state at the savepoint before data was 
  **      loaded into the staging table.
  **      Failure diagnostics are recorded in APPLOG and IMPORTERROR after rollback.
  **      Control returns to the caller with a value FALSE (failed).
  **  The calling application:
  **    Explicitly commits success or retained diagnostics after a handled failure.
  **    Rolls back unhandled failures before recording diagnostics.
  **    Returns SQL*Plus status 0 on success or 1 on failure; exits with explicit status and ROLLBACK.
  **  Filesystem operations are not rolled back by Oracle. The archive move precedes COMMIT;
  **  verify both the database and file location before retrying an uncertain outcome.
  **
  ** CSV FILE
  ** Header 
  **  "Entry Date","Memorandum"
  ** Body 
  **   Field              Type    Size            Maps To
  **   ===========================================================
  **   Entry Date         Date    DD/MM/YYYY      DEMO.ENTRY_DATE
  **   Memorandum         Char                    DEMO.MEMORANDUM
  **
  ** TABLES
  **   DEMO           One row created per data record (excluding the header).
  **   Date conversion uses DD/MM/YYYY; validation does not explicitly reject NULL fields.
  **   The whole CSV record must fit in IMPORTCSV.CSV_REC (VARCHAR2(4000)).
  **
  ** IN
  **   p_filename      - Name of file being imported
  ** RETURN
  **   BOOLEAN   Returns TRUE if all data imported successfully, otherwise FALSE
  ** EXCEPTIONS
  **   Unexpected exceptions escaping the function are handled by the calling SQL script.
  */
  FUNCTION demo_imp (
    p_filename IN VARCHAR2
  ) RETURN BOOLEAN;

   
  /*
  ** ord_imp - Import order data from a CSV file into the ORD and ITEM tables
  **
  ** User Guide:
  ** 1. Copy a complete CSV file (ORDER*.CSV) with a unique filename to DATA_HOME/RECEIVED.
  ** 2. Run import_order from APP_HOME/com; check the batch ERRORLEVEL (0 or 1).
  ** 3. Check DATA_HOME/DATA_IN/processed or DATA_HOME/DATA_IN/error.
  **    A file left in DATA_IN requires investigation; it is not retried automatically.
  ** 4. Check APPLOG and the import_errors SQL report for diagnostics.
  ** 5. Verify the committed data and file location. Before resubmission, confirm that no data
  **    from the file was committed; retain a backup and use a new unique filename.
  **
  ** The csv file containing the order data must be in the import directory DATA_IN.
  **
  ** This function operates as follows:
  **  1. Set savepoint before_load_csv before loading the file.
  **  2. Calls the package function UTIL_FILE.LOAD_CSV to load order data from a CSV file into the 
  **     IMPORTCSV staging table. 
  **  3. The load_csv function returns an integer FILEID, which identifies the group of records loaded
  **     from the CSV file into the staging table.
  **  3.1. If the file was not found, report error and return with status FALSE (failed).
  **  4. Validate the data in IMPORTCSV matching FILEID. Empty files are rejected by LOAD_CSV.
  **     Reject files containing no order data (including header-only files).
  **  4.1. Set field KEY_VALUE in IMPORTCSV to a unique value, that identifies the order, in this 
  **       case it  will be the first field in the CSV file, ORDREF
  **  4.2. Record all validation errors found in the IMPORTERROR table. Include KEY_VALUE field as a reference.
  **  5. If data fails validation:
  **  5.1. Delete staging rows for this FILEID; check the result and raise on failure.
  **  5.2. Attempt to move the CSV file to the error directory; recover manually if this fails.
  **  5.3. Return with status FALSE (failed).
  **  6. If data passes validation:
  **  6.1. Insert data into the ORD and ITEM tables.
  **  6.2. Delete old error messages from the IMPORTERROR table for the orders successfully imported,
  **       using the KEY_VALUE column of IMPORTCSV.
  **  6.3. Delete staging rows for this FILEID; check the result and raise on failure.
  **  6.4. Move the CSV to the processed directory; propagate any archive move failure.
  **  6.5. Return with status TRUE (succeeded).
  **  7. If an unexpected error occurs during loading, validation or import:
  **  7.1. Rollback data to savepoint before data was loaded into staging table.
  **  7.2. Log error in APPLOG, IMPORTERROR.
  **  7.3. Attempt to move the CSV file to the error directory; if the move fails, recover manually.
  **  7.4. Return with status FALSE (failed).
  **
  ** Commit - Transaction Processing:
  **  The PL/SQL program does not commit data. This is handled by the calling application.
  **  If validation failed:
  **    Delete staging rows rather than roll back, so validation diagnostics can be retained.
  **    Errors are logged in table IMPORTERROR pending commit. 
  **    Staging rows for this FILEID are deleted, pending commit.
  **    Control returns to the caller with a value FALSE (failed).
  **  If validation succeeded:
  **    Previous errors matching the imported KEY_VALUE values are deleted; unrelated errors may remain.
  **    Rows are inserted into the ORD and ITEM tables.
  **    Staging rows for this FILEID are deleted, pending commit.
  **    Control returns to the caller with a value TRUE (succeeded).
  **    If an unexpected import error occurs:
  **      A ROLLBACK is issued and the data rolls back to the state at the savepoint before data was 
  **      loaded into the staging table.
  **      Failure diagnostics are recorded in APPLOG and IMPORTERROR after rollback.
  **      Control returns to the caller with a value FALSE (failed).
  **  The calling application:
  **    Explicitly commits success or retained diagnostics after a handled failure.
  **    Rolls back unhandled failures before recording diagnostics.
  **    Returns SQL*Plus status 0 on success or 1 on failure; exits with explicit status and ROLLBACK.
  **  Filesystem operations are not rolled back by Oracle. The archive move precedes COMMIT;
  **  verify both the database and file location before retrying an uncertain outcome.
  **
  ** CSV FILE
  ** Header 
  **   "Ord Ref","Order Date","Comm","Customer","Ship Date","Product","Qty"
  ** Body 
  **   Field              Type    Size            Maps To
  **   ===========================================================
  **   Order Reference    Char    10              ORD.ORDREF
  **   Order Date         Date    DD/MM/YYYY      ORD.ORDERDATE
  **   Commission Plan    Char    1               ORD.COMMPLAN
  **   Customer           Number  6               ORD.CUSTID
  **   Ship Date          Date    DD/MM/YYYY      ORD.SHIPDATE
  **   Product ID         Number  6               ITEM.PRODID
  **   Order Qty          Number  8               ITEM.QTY
  **
  ** Validation: ORDREF must be non-blank, fit ORD.ORDREF and not already exist on ORD.
  ** Order and ship dates are mandatory; ship date must be on or after order date.
  ** Commission may be NULL or fit the one-byte COMMPLAN column; A-Z is not explicitly enforced.
  ** Customer and product must exist; quantity must be a whole number from 1 to 99999999.
  **
  ** Input data: IMPORTCSV 
  **  The IMPORTCSV table may contain data for 1 or more orders,each with 1 or more
  **  associated items.
  **  The ORD header data is duplicated for each item. Lines for an order must be contiguous
  **  and their header values must agree. These are input requirements, not explicitly validated.
  **  Header values are taken from the first data row of each order group.
  **  Each order in the import file is uniquely identified by the first field
  **  "Ord Ref". 
  **
  ** TABLES
  ** ORD Table 
  **  ORD_IMP explicitly obtains ORDID from ORDID_SEQ.NEXTVAL at each change of ORDREF.
  **  CUSTID must reference a row on the CUSTOMER table 
  **  TOTAL is calculated as the sum of ITEM.ITEMTOT.
  **  Store the original order reference from the CSV file in the column ORDREF
  **
  ** ITEM table
  **  The primary key is ORDID from ORD plus ITEMID
  **  Generate the ITEMID as a sequential number starting at 1 for each order
  **  PRODID must reference a row on the PRODUCT table
  **  ORDERRP.CURRENTPRICE returns MAX(STDPRICE) for the product where STARTDATE <= SYSDATE
  **  and ENDDATE is NULL or >= SYSDATE; returns 0 if no price is found or an error occurs.
  **  Store the returned price in ACTUALPRICE; ITEMTOT is calculated from ACTUALPRICE * QTY.
  **  ITEMTOT and ORD.TOTAL are NUMBER(8,2); overflow causes import failure.
  **
  **
  ** IN
  **   p_filename      - Name of file being imported
  ** RETURN
  **   BOOLEAN   Returns TRUE if all data imported successfully, otherwise FALSE
  ** EXCEPTIONS
  **   Unexpected exceptions escaping the function are handled by the calling SQL script.
  */
  FUNCTION ord_imp (
    p_filename IN VARCHAR2
  ) RETURN BOOLEAN;



  /*
  ** stats_imp - Import original observations into STATS_PROJECT and STATS_DATA.
  ** Use raw-data CSV from EXPORT.PROJECT_STATS_DATA (SQL/STATS_DATA_EXPORT.SQL),
  ** SAVE Data in the companion C++ Statistics application (stats.cpp), or a
  ** text editor. GitHub: https://github.com/bondandpollard/statistics
  ** Do not import statistical report CSV files from EXPORT.PROJECT_STATS or
  ** EXPORT.STATS_EXPORT, or the companion application's Print Results text file.
  **
  ** User Guide:
  ** 1. Copy a complete CSV file (STATS*.CSV) with a unique filename to DATA_HOME/RECEIVED.
  ** 2. Run import_stats from APP_HOME/com; check the batch ERRORLEVEL (0 or 1).
  ** 3. Check DATA_HOME/DATA_IN/processed or DATA_HOME/DATA_IN/error.
  **    A file left in DATA_IN requires investigation; it is not retried automatically.
  ** 4. Check APPLOG and the import_errors SQL report for diagnostics.
  ** 5. Verify the committed data and file location. Before resubmission, confirm that no data
  **    from the file was committed; retain a backup and use a new unique filename.
  **
  ** The csv file containing the data must be in the import directory DATA_IN.
  **
  ** This function operates as follows:
  **  1. Set savepoint before_load_csv before loading the file.
  **  2. Calls the package function UTIL_FILE.LOAD_CSV to load data from a CSV file into the 
  **     IMPORTCSV staging table. 
  **  3. The load_csv function returns an integer FILEID, which identifies the group of records loaded
  **     from the CSV file into the staging table.
  **  3.1. If the file was not found, report error and return NULL (failed).
  **  4. Validate the data in IMPORTCSV matching FILEID. Empty files are rejected by LOAD_CSV.
  **     Require a PROJECT header before observations and at least one observation per project.
  **  4.1. Set KEY_VALUE on header and observation rows to the first 30 characters of the
  **       project description. This is an error-reporting key, not a unique project ID.
  **  4.2. Record all validation errors found in the IMPORTERROR table. Include KEY_VALUE field as a reference.
  **  5. If data fails validation:
  **  5.1. Delete staging rows for this FILEID; check the result and raise on failure.
  **  5.2. Attempt to move the CSV file to the error directory; recover manually if this fails.
  **  5.3. Return NULL (failed).
  **  6. If data passes validation:
  **  6.1. Insert data into the STATS_PROJECT and STATS_DATA tables.
  **  6.2. Delete old error messages from the IMPORTERROR table for the data successfully imported,
  **       using the KEY_VALUE column of IMPORTCSV.
  **  6.3. Delete staging rows for this FILEID; check the result and raise on failure.
  **  6.4. Move the CSV to the processed directory; propagate any archive move failure.
  **  6.5. Return the tb_project collection of generated project IDs (succeeded).
  **  7. If an unexpected error occurs during loading, validation or import:
  **  7.1. Rollback data to savepoint before data was loaded into staging table.
  **  7.2. Log error in APPLOG, IMPORTERROR.
  **  7.3. Attempt to move the CSV file to the error directory; if the move fails, recover manually.
  **  7.4. Return NULL (failed).
  **
  ** Commit - Transaction Processing:
  **  The PL/SQL program does not commit data. This is handled by the calling application.
  **  If validation failed:
  **    Delete staging rows rather than roll back, so validation diagnostics can be retained.
  **    Errors are logged in table IMPORTERROR pending commit. 
  **    Staging rows for this FILEID are deleted, pending commit.
  **    Control returns to the caller with NULL (failed).
  **  If validation succeeded:
  **    Previous errors matching the imported KEY_VALUE values are deleted; unrelated errors may remain.
  **    Rows are inserted into the STATS_PROJECT and STATS_DATA tables.
  **    Staging rows for this FILEID are deleted, pending commit.
  **    Control returns to the caller with the tb_project collection of generated project IDs (succeeded).
  **    If an unexpected import error occurs:
  **      A ROLLBACK is issued and the data rolls back to the state at the savepoint before data was 
  **      loaded into the staging table.
  **      Failure diagnostics are recorded in APPLOG and IMPORTERROR after rollback.
  **      Control returns to the caller with NULL (failed).
  **  The calling application:
  **    IMPORT_STATS.SQL logs every generated project ID with the filename and commits
  **    the imported data before calculating statistics and exporting reports.
  **    On NULL, commits retained diagnostics and cleanup.
  **    Rolls back unhandled failures before recording diagnostics.
  **    Returns SQL*Plus status 0 on success, 1 on import failure, or 2 when committed
  **    project data has incomplete calculation/export. The batch aggregates failures to 1.
  **    Recover output for existing project IDs; do not re-import committed projects.
  **  Filesystem operations are not rolled back by Oracle. The archive move precedes COMMIT;
  **  verify both the database and file location before retrying an uncertain outcome.
  **
  ** Raw-data CSV file
  ** For interchange with the companion C++ Statistics application, use
  ** exactly one PROJECT header and at least one
  ** labelled observation. Use a unique STATS*.CSV filename for import_stats.
  ** Use simple text without commas, quotes or line breaks; do not start an
  ** observation label with PROJECT (case-insensitive). Avoid significant
  ** surrounding whitespace. Use finite numbers with decimal points and no
  ** grouping separators, matching Oracle numeric settings on import. Respect
  ** field and numeric limits; Oracle NUMBER and C++ double differ in precision.
  ** For each project, there will be a group of records consisting of a header
  ** record with the project description, followed by 1 or more body records containing 
  ** statistics data.
  **
  ** Headers are recognised by the first seven characters, PROJECT, ignoring case.
  **
  ** Header Record
  **   Field              Type    Size            Description
  **   ========================================================================
  **   Record Type        Char                    PROJECT identifies the header
  **   Project Desc       Char    100             Maps to STATS_PROJECT.DESCRIPTION
  **
  ** Body Record (1 to N records per header)
  **   ========================================================================
  **   Data Description   Char                    STATS_DATA.DESCRIPTION
  **   Data               Number                  STATS_DATA.STATS_VALUE (not NULL)
  **
  **  e.g.
  **    PROJECT,PL/SQL Exam Results
  **    Fred,90
  **    Jim,93
  **    Ann,97
  **    Ian,98
  **    Steve F,100
  **    Bruce Scott,99
  **    Tiger,95
  **    Mary,91
  **    Connor McD,100
  **
  ** TABLES
  **   STATS_PROJECT   Unique stats_project_id created for each CSV header record.
  **   STATS_DATA      Stats data for each project, values taken from CSV body records.
  **
  ** IN
  **   p_filename      - Name of file being imported
  ** RETURN
  **   tb_project   Collection of newly generated STATS_PROJECT_ID values;
  **                NULL on handled import failure.
  ** EXCEPTIONS
  **   Unexpected exceptions escaping the function are handled by the calling SQL script.
  */
  FUNCTION stats_imp (
    p_filename IN VARCHAR2
  ) RETURN tb_project;
  
END import;
/