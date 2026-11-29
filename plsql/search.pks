CREATE OR REPLACE PACKAGE search AS
  /*
  ** (c) Bond and Pollard Ltd 2022
  ** This software is free to use and modify at your own risk.
  ** 
  ** Module Name   : search
  ** Description   : Search functions
  ** 
  **------------------------------------------------------------------------
  ** Modification History
  **  
  ** Date             Name                Description
  **------------------------------------------------------------------------
  ** 13/05/2026       Ian Bond            Created - move search functions from util_numeric, and reference common types in plsql_types.pks.
  ** 29/11/2026       Ian Bond            Correct search boundaries, range counts and invalid-input handling.
  */
 
  
  /*  
  ** Global constants
  */
  gc_error            CONSTANT plsql_constants.severity_error%TYPE := plsql_constants.severity_error;
  gc_info             CONSTANT plsql_constants.severity_info%TYPE  := plsql_constants.severity_info;
  gc_warn             CONSTANT plsql_constants.severity_warn%TYPE  := plsql_constants.severity_warn;
  gc_max_array_size   CONSTANT plsql_constants.max_arraysize%TYPE  := plsql_constants.max_arraysize; 


  /*
  ** Global variables
  */

  
  /*
  ** Global exceptions
  */
  
  e_invalid_data EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_invalid_data,-20001);
  
  e_invalid_base EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_invalid_base,-20002);
  
  e_invalid_alpha_range EXCEPTION;
  PRAGMA EXCEPTION_INIT (e_invalid_alpha_range,-20003);

  /*
  ** TYPES
  */
  
  
  /*
  ** Public functions and procedures
  */

  /*
  ** Search conventions
  ** - Array positions are one-based. Initialised empty arrays are valid.
  ** - Except BINARY_CHOP_SEARCH and SEARCH_UNSORTED, input must be ascending
  **   and contain no NULL elements. Duplicate numbers are permitted.
  ** - NULL target, range limit, exact-match flag, uninitialised array or
  **   invalid list: report an error and return NULL. List parsing uses
  **   UTIL_NUMERIC.LIST_TO_ARRAY (NULL/empty strings are invalid lists).
  ** - Return 0 for no match/neighbour, or a count of zero. For leftmost and
  **   rightmost non-exact searches an absent target returns its insertion
  **   index in 1..COUNT+1, including 1 for an empty array. A present target
  **   returns the first/last matching index, not the position after it.
  ** - Binary search loops require O(log n) comparisons and O(1) working
  **   space. Validation scans take O(n); list parsing and sorting add cost.
  **   Diagnostic messages follow the existing UTIL_ADMIN logging convention.
  */

  /*
  ** binary_chop_search
  **
  ** Sort a comma-separated list ascending, then search for an exact match.
  ** Input need not be sorted. NULL elements are invalid. Sorting costs O(n^2).
  **
  ** IN
  **   p_key                    - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return any matching position in the SORTED array, or 0 if absent.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_chop_search(
    p_key   IN NUMBER,
    p_list  IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** binary_search_array
  **
  ** Search an ascending numeric collection for an exact match.
  ** Example: target 4 in 1,1,2,2,2,3,4,4,4,4,5,6,8 returns one of 7..10.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return any matching position, or 0 if absent.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** binary_search
  **
  ** Search an ascending numeric collection for an exact match.
  ** Example: target 4 in 1,1,2,2,2,3,4,4,4,4,5,6,8 returns one of 7..10.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return any matching position, or 0 if absent.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** binary_rank_array
  **
  ** Count the elements strictly smaller than the target.
  ** Example: target 40 in 10,20,30,40,50 returns 3; 45 returns 4.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return a count from 0 to COUNT.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_rank_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** binary_rank
  **
  ** Count the elements strictly smaller than the target.
  ** Example: target 40 in 10,20,30,40,50 returns 3; 45 returns 4.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return a count from 0 to COUNT.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_rank(
    p_target   IN NUMBER,
    p_list    IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** binary_search_leftmost_array
  **
  ** Find the first matching position in an ascending collection.
  ** Example: 1,1,2,2,2,3,4,4,4,4,5,6,8; target 4 returns 7; missing 7 returns 0 (TRUE) or 13 (FALSE); 99 with FALSE returns 14.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  **   p_exact_match            - TRUE (default) requires an exact match. FALSE permits insertion position.
  ** RETURN
  **   NUMBER                 - Exact TRUE: first match or 0. FALSE: first match or missing-value insertion position.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_leftmost_array(
    p_target        IN NUMBER,
    p_array         IN plsql_types.t_number_array,
    p_exact_match   IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER;

  /*
  ** binary_search_leftmost
  **
  ** Find the first matching position in an ascending collection.
  ** Example: 1,1,2,2,2,3,4,4,4,4,5,6,8; target 4 returns 7; missing 7 returns 0 (TRUE) or 13 (FALSE); 99 with FALSE returns 14.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  **   p_exact_match            - TRUE (default) requires an exact match. FALSE permits insertion position.
  ** RETURN
  **   NUMBER                 - Exact TRUE: first match or 0. FALSE: first match or missing-value insertion position.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_leftmost(
    p_target        IN NUMBER,
    p_list          IN VARCHAR2,
    p_exact_match   IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER;

  /*
  ** binary_search_rightmost_array
  **
  ** Find the last matching position in an ascending collection.
  ** Example: 1,1,2,2,2,3,4,4,4,4,5,6,8; target 4 returns 10; missing 7 returns 0 (TRUE) or 13 (FALSE); 99 with FALSE returns 14.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  **   p_exact_match            - TRUE (default) requires an exact match. FALSE permits insertion position.
  ** RETURN
  **   NUMBER                 - Exact TRUE: last match or 0. FALSE: last match or missing-value insertion position.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_rightmost_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array,
    p_exact_match   IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER;

  /*
  ** binary_search_rightmost
  **
  ** Find the last matching position in an ascending collection.
  ** Example: 1,1,2,2,2,3,4,4,4,4,5,6,8; target 4 returns 10; missing 7 returns 0 (TRUE) or 13 (FALSE); 99 with FALSE returns 14.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  **   p_exact_match            - TRUE (default) requires an exact match. FALSE permits insertion position.
  ** RETURN
  **   NUMBER                 - Exact TRUE: last match or 0. FALSE: last match or missing-value insertion position.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_rightmost(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2,
    p_exact_match   IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER;

  /*
  ** binary_search_predecessor_array
  **
  ** Find the last position containing a value strictly smaller than the target.
  ** Example: 1,2,3,5,7; target 5 or 4 returns 3; target 1 returns 0.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the predecessor position, or 0 if none.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_predecessor_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** binary_search_predecessor
  **
  ** Find the last position containing a value strictly smaller than the target.
  ** Example: 1,2,3,5,7; target 5 or 4 returns 3; target 1 returns 0.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the predecessor position, or 0 if none.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_predecessor(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** binary_search_successor_array
  **
  ** Find the first position containing a value strictly greater than the target.
  ** Example: 1,2,3,5,7; target 5 returns 5; 4 returns 4; 7 or 99 returns 0.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the successor position, or 0 if none.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_successor_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** binary_search_successor
  **
  ** Find the first position containing a value strictly greater than the target.
  ** Example: 1,2,3,5,7; target 5 returns 5; 4 returns 4; 7 or 99 returns 0.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the successor position, or 0 if none.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_successor(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** binary_search_nearest_array
  **
  ** Find the nearest strict predecessor or successor, excluding equal values.
  ** Example: 1,2,3,6,7,8,9,10,11,12; target 3 returns 2; target 5 returns 4.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return its position, or 0 if neither exists. On equal distance choose the successor.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_nearest_array(
    p_target       IN NUMBER,
    p_array        IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** binary_search_nearest
  **
  ** Find the nearest strict predecessor or successor, excluding equal values.
  ** Example: 1,2,3,6,7,8,9,10,11,12; target 3 returns 2; target 5 returns 4.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return its position, or 0 if neither exists. On equal distance choose the successor.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_nearest(
    p_target       IN NUMBER,
    p_list         IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** binary_search_range_array
  **
  ** Count every element between the two numeric limits, inclusive of both.
  ** Example: 1,1,2,2,2,3,4,4,4,4,5,6,8; 4..4 returns 4; 4..4.5 returns 4; 9..99 returns 0.
  **
  ** IN
  **   p_range_from             - Inclusive lower limit.
  **   p_range_to               - Inclusive upper limit.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the count, including duplicates; return 0 for an empty or reversed range.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_range_array(
    p_range_from   IN NUMBER,
    p_range_to     IN NUMBER,
    p_array        IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** binary_search_range
  **
  ** Count every element between the two numeric limits, inclusive of both.
  ** Example: 1,1,2,2,2,3,4,4,4,4,5,6,8; 4..4 returns 4; 4..4.5 returns 4; 9..99 returns 0.
  **
  ** IN
  **   p_range_from             - Inclusive lower limit.
  **   p_range_to               - Inclusive upper limit.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the count, including duplicates; return 0 for an empty or reversed range.
  **                            NULL on invalid input or error.
  */
  FUNCTION binary_search_range(
    p_range_from   IN NUMBER,
    p_range_to     IN NUMBER,
    p_list         IN VARCHAR2
  ) RETURN NUMBER;

  /*
  ** search_unsorted_array
  **
  ** Search an unsorted numeric collection sequentially. NULL elements are ignored.
  ** Example: -99,-1,99,0,5,1,-1000,400,6,9999,-6; target 400 returns 8.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_array                  - Initialised numeric VARRAY (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the first matching position, or 0 if absent.
  **                            NULL on invalid input or error.
  */
  FUNCTION search_unsorted_array(
    p_target       IN NUMBER,
    p_array        IN plsql_types.t_number_array
  ) RETURN NUMBER;

  /*
  ** search_unsorted
  **
  ** Search an unsorted numeric collection sequentially. NULL elements are ignored.
  ** Example: -99,-1,99,0,5,1,-1000,400,6,9999,-6; target 400 returns 8.
  **
  ** IN
  **   p_target                 - Number to search for.
  **   p_list                   - Comma-separated numeric list (see ordering rules above).
  ** RETURN
  **   NUMBER                 - Return the first matching position, or 0 if absent.
  **                            NULL on invalid input or error.
  */
  FUNCTION search_unsorted(
    p_target       IN NUMBER,
    p_list         IN VARCHAR2
  ) RETURN NUMBER;

END search;
/
