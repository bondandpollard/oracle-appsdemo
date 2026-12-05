CREATE OR REPLACE PACKAGE export AS
  /*
  ** (c) Bond and Pollard Ltd 2022
  ** This software is free to use and modify at your own risk.
  ** 
  ** Module Name   : export
  ** Description   : Export data from database into CSV files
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
  ** 13/07/2022       Ian Bond            Program created
  ** 22/03/2026       Ian Bond            Add function to export statistics to CSV file.  
  ** 24/03/2026       Ian Bond            Create functions to export project stats.
  ** 14/05/2026       Ian Bond            Function stats renamed to stats_export to prevent scope clash with stats package which
  **                                      gives compile error PLS-00225: subprogram or cursor 'STATS' reference is out of scope
  ** 20/05/2026       Ian Bond            Fix time format HH24MI not HH24MM. Add function project_stats_data.
  **                                      demo and orders functions amended to return filename.
  ** 31/05/2026       Ian Bond            Amend project_stats_data: Remove quote delimiters from CSV fields.
  ** 29/11/2026       Ian Bond            Use ungrouped, dot-decimal numeric fields in CSV exports.
  ** 29/11/2026       Ian Bond            Document raw-data interchange and report CSV formats;
  **                                      identify the companion C++ Statistics GitHub repository.
  ** 05/12/2026       Ian Bond            Correct export documentation (comments only).
  */
  
 
  /*
  ** Global constants
  */
  gc_import_directory      CONSTANT plsql_constants.filenamelength_t    := plsql_constants.import_directory;
  gc_import_error_dir      CONSTANT plsql_constants.filenamelength_t    := plsql_constants.import_error_dir;
  gc_import_processed_dir  CONSTANT plsql_constants.filenamelength_t    := plsql_constants.import_processed_dir;
  gc_export_directory      CONSTANT plsql_constants.filenamelength_t    := plsql_constants.export_directory;
  gc_delim                 CONSTANT plsql_constants.csv_delimiter%TYPE  := plsql_constants.csv_delimiter;
  gc_quote                 CONSTANT plsql_constants.double_quote%TYPE   := plsql_constants.double_quote;
  gc_error                 CONSTANT plsql_constants.severity_error%TYPE := plsql_constants.severity_error;
  gc_info                  CONSTANT plsql_constants.severity_info%TYPE  := plsql_constants.severity_info;
  gc_warn                  CONSTANT plsql_constants.severity_warn%TYPE  := plsql_constants.severity_warn;

  /*
  ** Global exceptions
  */
  e_file_not_found EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_file_not_found,-20000);


  /*
  ** Public functions and procedures
  */

  /*
  ** demo - export demo data to a CSV file
  **
  **
  ** IN
  ** RETURN
  **   VARCHAR2  Filename of CSV file created, null if export failed
  ** EXCEPTIONS
  **   <exception_name1>      - <brief description>
  */
  FUNCTION demo RETURN VARCHAR2;

  /*
  ** orders - export order data to a CSV file
  ** Monetary fields use two decimal places, a full stop and no grouping separators.
  **
  ** IN
  ** RETURN
  **   VARCHAR2  Filename of CSV file created, null if export failed
  ** EXCEPTIONS
  **   <exception_name1>      - <brief description>
  */
  FUNCTION orders RETURN VARCHAR2;

  /*
  ** stats_export - export statistics to a CSV file
  ** 
  ** Export frequency table and statistics to a CSV report for Excel.
  ** This is a report, not a raw-data import file. Original observation labels
  ** are not retained. For project data interchange use PROJECT_STATS_DATA.
  **
  ** The CSV file is created in DATA_HOME/data_out
  ** File name: stats_[tag]_YYYYMMDD_HH24MISS.csv
  ** The tag is derived from p_name: retain letters, digits and spaces,
  ** truncate to 15 characters and trim spaces (notag if the filtered name is NULL).
  **
  ** The CSV contains:
  **  Header info is the name passed in p_name
  **  Frequency Table 
  **  Statistics calculated from frequency table
  ** Numeric statistics use ten decimal places, a full stop and no grouping
  ** separators; counts are integers. Undefined values are empty fields.
  ** If the frequency table is NULL, the file contains an error message instead
  ** of the statistics; its filename is still returned if written successfully.
  **
  ** IN
  **   p_stats_result           - Record containing stats and frequency table
  **   p_name                   - Name to include in CSV file header, used to derive filename tag
  **   p_pct                    - Optional percentile, number from 0 to 1 inclusive, default 0.5
  **
  ** RETURN
  **   VARCHAR2  Filename of CSV file created, null if export failed
  ** EXCEPTIONS
  **   <exception_name1>      - <brief description>
  */
  FUNCTION stats_export(
    p_stats_result IN plsql_types.t_stats_result,
    p_name VARCHAR2 DEFAULT NULL,
    p_pct IN NUMBER DEFAULT 0.5
  ) RETURN VARCHAR2;
  
  /*
  ** project_stats - export project statistics to a CSV file
  ** 
  ** Export frequency table and statistics for a project's
  ** data to a CSV report for Excel. This is not an input to IMPORT.STATS_IMP
  ** or the companion C++ Statistics application (stats.cpp); use
  ** PROJECT_STATS_DATA for raw data.
  **
  ** Statistics data for each project are stored in tables:
  **  STATS_PROJECT 
  **  STATS_DATA
  **
  ** The CSV file is created in DATA_HOME/data_out
  ** File name: stats_[Project ID]_YYYYMMDD_HH24MISS.csv
  **
  ** The CSV contains:
  **  Header info identifying project id and description
  **  Frequency Table 
  **  Statistics calculated from frequency table
  ** Numeric statistics use ten decimal places, a full stop and no grouping
  ** separators; counts are integers. Undefined values are empty fields.
  ** If the frequency table is NULL, the file contains an error message instead
  ** of the statistics; its filename is still returned if written successfully.
  **
  ** IN
  **   p_project_id             - Primary key identifying project data to export
  **   p_stats_result           - Record containing stats and frequency table
  **   p_pct                    - Optional percentile, number from 0 to 1 inclusive, default 0.5
  **
  ** RETURN
  **   VARCHAR2  Filename of CSV file created, null if export failed
  ** EXCEPTIONS
  **   <exception_name1>      - <brief description>
  */
  FUNCTION project_stats(
    p_project_id IN stats_project.stats_project_id%TYPE,
    p_stats_result IN plsql_types.t_stats_result,
    p_pct IN NUMBER DEFAULT 0.5
  ) RETURN VARCHAR2;
  
  /*
  ** project_stats_data - export original labelled observations to a raw-data CSV
  ** Run SQL/STATS_DATA_EXPORT.SQL and enter an existing project ID.
  ** This format can be imported by IMPORT.STATS_IMP or loaded using Load Data
  ** in the companion C++ Statistics application (stats.cpp):
  ** https://github.com/bondandpollard/statistics
  ** It contains one project, not calculated statistics.
  ** The export query does not specify a record order.
  **
  ** Statistics data for each project are stored in tables:
  **  STATS_PROJECT 
  **  STATS_DATA
  **
  ** The CSV file is created in DATA_HOME/data_out
  ** File name: stats_data_[Project ID]_YYYYMMDD_HH24MISS.csv
  **
  ** CSV file format
  ** One header record with the project description, followed by one body
  ** record per stored observation. At least one observation is required for
  ** re-import; an existing project with no observations exports only a header.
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
  **   Data               Number                  STATS_DATA.STATS_VALUE
  **
  ** Values use ungrouped dot-decimal numeric text, without fixed-scale rounding.
  ** Descriptions are unquoted in this interface and must not contain CSV
  ** delimiters, quotes or line breaks. Do not start observation labels with
  ** PROJECT (case-insensitive). Avoid significant surrounding whitespace.
  ** Use matching numeric settings on import and stay within both applications
  ** field and numeric limits. Oracle NUMBER and C++ double differ in precision.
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
  ** IN
  **   p_project_id             - Primary key identifying project data to export
  **
  ** RETURN
  **   VARCHAR2  Filename of CSV file created, null if export failed
  ** EXCEPTIONS
  **   <exception_name1>      - <brief description>
  */
  FUNCTION project_stats_data(
    p_project_id IN stats_project.stats_project_id%TYPE
  ) RETURN VARCHAR2;

END export;
/
