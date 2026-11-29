CREATE OR REPLACE PACKAGE BODY search AS

  /*
  ** Private functions and procedures
  */
  
  
  
  /* 
  ** Public functions and procedures
  */
  
    
  FUNCTION binary_chop_search(
    p_key   IN NUMBER,
    p_list  IN VARCHAR2
  ) RETURN NUMBER
  IS
    v_list_array plsql_types.t_number_array;
    v_lower_bound INTEGER;
    v_upper_bound INTEGER;
    v_interval INTEGER;
    v_half INTEGER;
    v_position INTEGER :=1;
    found BOOLEAN := FALSE;
    v_insert_position INTEGER :=1;
    v_debug_msg applog.message%TYPE;
    v_debug_module applog.program_name%TYPE := 'SEARCH.BINARY_CHOP_SEARCH';
    v_debug_mode VARCHAR2(1) := 'X';
    e_null_list EXCEPTION;
    e_null_value EXCEPTION;
  BEGIN
    IF p_key IS NULL THEN
      RAISE e_invalid_data;
    END IF;
   
    IF p_list IS NULL THEN
      RAISE e_null_list;
    END IF;
    
    v_debug_msg := 'Key to find is ' || to_char(p_key);
    util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, v_debug_mode, gc_info);
      
    -- Populate array with fields passed in p_list, a comma separated list of values
    v_list_array := util_numeric.list_to_array(p_list);
    
    -- Check there are no null values
    IF util_numeric.array_contains_null(v_list_array) THEN 
      RAISE e_null_value;
    END IF;
    
    -- Sort the array ascending, as binary chop only works with sorted array.
    v_list_array := util_numeric.sort_array(v_list_array);
    
    v_lower_bound := 1;
    
    -- Set upper bound to the last position in the sorted array.
    v_upper_bound := v_list_array.COUNT;
  
    IF v_debug_mode <> 'X' THEN 
      -- Display contents of sorted list
      FOR m IN 1 .. v_upper_bound LOOP
        util_admin.log_message('Array item ' || to_char(m) || '=' || to_char(v_list_array(m)), sqlerrm, v_debug_module, v_debug_mode, gc_info);
      END LOOP;
    END IF;
  
    -- Search list for position of key value
    WHILE v_lower_bound <= v_upper_bound
    LOOP
      -- Determine position of value at halfway point in list
      v_interval := v_upper_bound - v_lower_bound +1;
      v_half := floor(v_interval / 2);
      v_position := v_lower_bound + v_half;
      v_debug_msg := 'v_lower_bound='   || to_char(v_lower_bound) || 
                     ' v_upper_bound='  || to_char(v_upper_bound) || 
                     ' v_interval='     || to_char(v_interval)    ||
                     ' v_half='         || to_char(v_half)        || 
                     ' v_list_array('   || to_char(v_position)    || ') = ' || 
                                           to_char(v_list_array(v_position));
      util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, v_debug_mode, gc_info);
      IF p_key = v_list_array(v_position) THEN
        -- Search value found
        found := TRUE;
        EXIT;
      ELSIF p_key > v_list_array(v_position) THEN
        -- The value sought must be greater than the found value in the list so search the half of the list above
        v_lower_bound := v_position +1;
      ELSE
        -- The value sought is less than the found value in the list so search the half of the list below
        v_upper_bound := v_position -1;
      END IF;
    END LOOP;
    
    IF NOT found THEN
      -- Key not found in list. Final upper bound plus one is the insertion point if you wanted to add the value to the list. All items at and
      -- above insertion point must first be moved 1 position forward.

      v_debug_msg :=  'New value to insert='              || to_char(p_key)         || 
                      ' Upper Bound Position of Search='  || to_char(v_upper_bound);
      util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, v_debug_mode, gc_info);
      v_insert_position := v_upper_bound +1;
      v_debug_msg := 'Key value ' || to_char(p_key) || ' not found in list. Insert new value at position ' || to_char(v_insert_position);
      util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, 'S', gc_info);
      v_position :=0;
    END IF;
    RETURN v_position;
    
  EXCEPTION
    WHEN e_invalid_data THEN
      util_admin.log_message('Target must not be NULL.', sqlerrm, 'SEARCH.BINARY_CHOP_SEARCH', 'S', gc_error);
      RETURN NULL;
    WHEN e_null_list THEN 
      util_admin.log_message('Invalid data, input string must not be null.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
    WHEN e_null_value THEN 
      util_admin.log_message('Invalid data, null values not allowed.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END binary_chop_search;
  
  
  FUNCTION binary_search_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS 
    l PLS_INTEGER; -- Left bound of array to search
    r PLS_INTEGER; -- Right bound of array to search
    n PLS_INTEGER; -- Number of array elements
    t NUMBER;      -- Search target value
    m PLS_INTEGER; -- Mid position of range [l,r]
    p PLS_INTEGER; -- Position of target
    e_null_value EXCEPTION;
    e_unsorted_array EXCEPTION;
  BEGIN
    IF p_target IS NULL THEN
      RAISE e_invalid_data;
    END IF;
  
    IF util_numeric.array_contains_null(p_array) THEN 
      RAISE e_null_value;
    END IF;
    
    IF NOT util_numeric.is_sorted_array(p_array) THEN 
      RAISE e_unsorted_array;
    END IF;
    
    t := p_target;
    n := p_array.COUNT;
    l := 1;
    r := n;
    p := 0;

    -- Find position of target t in array
    WHILE l <= r LOOP
      m := l + floor((r -l) / 2);
      IF p_array(m) < t THEN 
        l := m+1;
      ELSIF p_array(m) > t THEN 
        r := m-1;
      ELSE
        p := m;
        EXIT;
      END IF;
    END LOOP;
    RETURN p;
  EXCEPTION
    WHEN e_invalid_data THEN
      util_admin.log_message('Target must not be NULL.', sqlerrm, 'SEARCH.BINARY_SEARCH_ARRAY', 'S', gc_error);
      RETURN NULL;
    WHEN e_null_value THEN 
      util_admin.log_message('Array must not contain null values.', sqlerrm, 'SEARCH.BINARY_SEARCH_ARRAY', 'S', gc_error);
      RETURN NULL;
    WHEN e_unsorted_array THEN 
      util_admin.log_message('Array must be pre-sorted into ascending sequence.', sqlerrm, 'SEARCH.BINARY_SEARCH_ARRAY', 'S', gc_error);
      RETURN NULL;
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_ARRAY', 'S', gc_error);
      RETURN NULL;
  END binary_search_array;
  
  
  FUNCTION binary_search(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER
  IS
  BEGIN
    RETURN binary_search_array(p_target,util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH', 'S', gc_error);
      RETURN NULL;
  END binary_search;
 
  FUNCTION binary_rank_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS
    p NUMBER;
  BEGIN
    -- Leftmost non-exact search returns the lower boundary (or n + 1).
    p := search.binary_search_leftmost_array(p_target, p_array, FALSE);
    RETURN p - 1; -- Count strictly smaller elements; NULL propagates.
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_RANK_ARRAY', 'S', gc_error);
      RETURN NULL;
  END binary_rank_array;
  
  FUNCTION binary_rank(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER
  IS
  BEGIN
    -- Convert the list and return the number of strictly smaller elements.
    RETURN search.binary_rank_array(p_target, util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_RANK', 'S', gc_error);
      RETURN NULL;
  END binary_rank;
  
  FUNCTION binary_search_leftmost_array(
    p_target        IN NUMBER,
    p_array         IN plsql_types.t_number_array,
    p_exact_match   IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER
  IS 
    l PLS_INTEGER; -- Left bound of array to search
    r PLS_INTEGER; -- Right bound of array to search
    n PLS_INTEGER; -- Number of array elements
    t NUMBER;      -- Search target value
    m PLS_INTEGER; -- Mid position of range [l,r]
    p PLS_INTEGER; -- Position of target
    v_debug_msg applog.message%TYPE;
    v_debug_module applog.program_name%TYPE := 'SEARCH.BINARY_SEARCH_LEFTMOST_ARRAY';
    v_debug_mode VARCHAR2(1) := 'X';
    e_null_value EXCEPTION;
    e_unsorted_array EXCEPTION;
  BEGIN
    IF p_target IS NULL OR p_exact_match IS NULL THEN
      RAISE e_invalid_data;
    END IF;
    IF util_numeric.array_contains_null(p_array) THEN 
      RAISE e_null_value;
    END IF;
    
    IF NOT util_numeric.is_sorted_array(p_array) THEN 
      RAISE e_unsorted_array;
    END IF;
    
    t := p_target;
    n := p_array.COUNT;
    l := 1;
    r := n + 1; -- One-past-end boundary; never dereferenced.
    p := 0;

    -- Find first position whose value is >= target, or n + 1.
    WHILE l < r LOOP
      m := l + floor((r -l) / 2);
      IF p_array(m) < t THEN 
        l := m+1;
      ELSE
        r := m;
      END IF;
    END LOOP;
    
    v_debug_msg :=  't=' || to_char(t) ||
                   ' n=' || to_char(n) ||
                   ' l=' || to_char(l) ||
                   ' r=' || to_char(r) ||    
                   ' m=' || to_char(m);   
    util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, v_debug_mode, gc_info);

    IF l <= n AND p_array(l) = t THEN
      p := l; -- Leftmost matching value.
    ELSIF p_exact_match THEN
      p := 0; -- No exact match.
    ELSE
      p := l; -- Insertion position, including n + 1.
    END IF;
    RETURN p;
  EXCEPTION
    WHEN e_invalid_data THEN
      util_admin.log_message('Target and exact-match flag must not be NULL.', sqlerrm, 'SEARCH.BINARY_SEARCH_LEFTMOST_ARRAY', 'S', gc_error);
      RETURN NULL;
    WHEN e_null_value THEN 
      util_admin.log_message('Array must not contain null values.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
    WHEN e_unsorted_array THEN 
      util_admin.log_message('Array must be pre-sorted into ascending sequence.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END binary_search_leftmost_array;
  
  FUNCTION binary_search_leftmost(
    p_target        IN NUMBER,
    p_list          IN VARCHAR2,
    p_exact_match   IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER
  IS
    v_debug_msg applog.message%TYPE;
    v_debug_module applog.program_name%TYPE := 'SEARCH.BINARY_SEARCH_LEFTMOST';
    v_debug_mode VARCHAR2(1) := 'X';
  BEGIN
    RETURN search.binary_search_leftmost_array(p_target, util_numeric.list_to_array(p_list), p_exact_match);
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END binary_search_leftmost;
  
  FUNCTION binary_search_rightmost_array(
    p_target      IN NUMBER,
    p_array       IN plsql_types.t_number_array,
    p_exact_match IN BOOLEAN DEFAULT TRUE
  ) RETURN NUMBER
  IS 
    l PLS_INTEGER; -- Left bound of array to search
    r PLS_INTEGER; -- Right bound of array to search
    n PLS_INTEGER; -- Number of array elements
    t NUMBER;      -- Search target value
    m PLS_INTEGER; -- Mid position of range [l,r]
    p PLS_INTEGER; -- Position of target
    v_debug_module applog.program_name%TYPE := 'SEARCH.BINARY_SEARCH_RIGHTMOST_ARRAY';
    v_debug_msg applog.message%TYPE;
    v_debug_mode VARCHAR2(1) := 'X';
    e_null_value EXCEPTION;
    e_unsorted_array EXCEPTION;
  BEGIN
    IF p_target IS NULL OR p_exact_match IS NULL THEN
      RAISE e_invalid_data;
    END IF;
    IF util_numeric.array_contains_null(p_array) THEN 
      RAISE e_null_value;
    END IF;
    
    IF NOT util_numeric.is_sorted_array(p_array) THEN 
      RAISE e_unsorted_array;
    END IF;
    
    t := p_target;
    n := p_array.COUNT;
    l := 1;
    r := n + 1; -- One-past-end boundary; never dereferenced.
    p := 0;
                            
    -- Find first position whose value is > target, or n + 1.
    WHILE l < r LOOP
      m := l + floor((r -l) / 2);
      v_debug_msg := 'In WHILE loop. m=' || to_char(m) || ' l=' || to_char(l) || ' r=' || to_char(r);
      util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, v_debug_mode, gc_info);
      IF p_array(m) > t THEN 
        util_admin.log_message('p_array(m) > t THEN r:=m; m=' || to_char(m), sqlerrm, v_debug_module, v_debug_mode, gc_info);
        r := m;
      ELSE
        util_admin.log_message('ELSE l := m+1 =' || to_char(m+1), sqlerrm, v_debug_module, v_debug_mode, gc_info);
        l := m+1;
      END IF;
    END LOOP;

    v_debug_msg := ' EXIT LOOP '        || 
                   ' t=' || to_char(t)  ||
                   ' n=' || to_char(n)  ||
                   ' l=' || to_char(l)  ||
                   ' r=' || to_char(r)  ||    
                   ' m=' || to_char(m);    
    util_admin.log_message(v_debug_msg, sqlerrm, v_debug_module, v_debug_mode, gc_info);
    
    IF l > 1 AND p_array(l-1) = t THEN
      p := l - 1; -- Rightmost matching value, including the last element.
    ELSIF p_exact_match THEN
      p := 0; -- No exact match.
    ELSE
      p := l; -- Insertion position, including n + 1.
    END IF;
    RETURN p;
  EXCEPTION
    WHEN e_invalid_data THEN
      util_admin.log_message('Target and exact-match flag must not be NULL.', sqlerrm, 'SEARCH.BINARY_SEARCH_RIGHTMOST_ARRAY', 'S', gc_error);
      RETURN NULL;
    WHEN e_null_value THEN 
      util_admin.log_message('Array must not contain null values.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
    WHEN e_unsorted_array THEN 
      util_admin.log_message('Array must be pre-sorted into ascending sequence.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END binary_search_rightmost_array;
  
  FUNCTION binary_search_rightmost(
    p_target      IN NUMBER,
    p_list        IN VARCHAR2,
    p_exact_match IN BOOLEAN DEFAULT TRUE  
  ) RETURN NUMBER
  IS
    v_debug_module applog.program_name%TYPE := 'SEARCH.BINARY_SEARCH_RIGHTMOST';
    v_debug_msg applog.message%TYPE;
    v_debug_mode VARCHAR2(1) := 'X';
  BEGIN
    RETURN search.binary_search_rightmost_array(p_target, util_numeric.list_to_array(p_list), p_exact_match);
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END binary_search_rightmost;
 
  FUNCTION binary_search_predecessor_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS
  BEGIN
    -- The rank is also the position of the last strictly smaller value.
    RETURN search.binary_rank_array(p_target, p_array);
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_PREDECESSOR_ARRAY', 'S', gc_error);
      RETURN NULL;
  END binary_search_predecessor_array;
  
  FUNCTION binary_search_predecessor(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER
  IS
  BEGIN
    RETURN search.binary_search_predecessor_array(p_target, util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_PREDECESSOR', 'S', gc_error);
      RETURN NULL;
  END binary_search_predecessor;

  FUNCTION binary_search_successor_array(
    p_target   IN NUMBER,
    p_array    IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS
    p NUMBER;
    n PLS_INTEGER;
  BEGIN
    -- Non-exact rightmost search returns a match or an insertion position.
    p := search.binary_search_rightmost_array(p_target, p_array, FALSE);
    IF p IS NULL THEN
      RETURN NULL; -- Invalid input or failed boundary search.
    END IF;
    n := p_array.COUNT;
    IF p <= n AND p_array(p) = p_target THEN
      p := p + 1; -- Skip the rightmost equal value.
    END IF;
    IF p > n THEN
      RETURN 0; -- No strictly greater value.
    END IF;
    RETURN p;
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_SUCCESSOR_ARRAY', 'S', gc_error);
      RETURN NULL;
  END binary_search_successor_array;
  
  FUNCTION binary_search_successor(
    p_target   IN NUMBER,
    p_list     IN VARCHAR2
  ) RETURN NUMBER
  IS 
  BEGIN
    RETURN search.binary_search_successor_array(p_target, util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_SUCCESSOR', 'S', gc_error);
      RETURN NULL;
  END binary_search_successor;
 
  FUNCTION binary_search_nearest_array(
    p_target       IN NUMBER,
    p_array        IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS
    v_predecessor_pos NUMBER;
    v_successor_pos NUMBER;
  BEGIN
    v_predecessor_pos := search.binary_search_predecessor_array(p_target, p_array);
    v_successor_pos := search.binary_search_successor_array(p_target, p_array);
    IF v_predecessor_pos IS NULL OR v_successor_pos IS NULL THEN
      RETURN NULL;
    ELSIF v_predecessor_pos = 0 THEN
      RETURN v_successor_pos; -- Also zero when neither neighbour exists.
    ELSIF v_successor_pos = 0 THEN
      RETURN v_predecessor_pos;
    ELSIF p_target - p_array(v_predecessor_pos) < p_array(v_successor_pos) - p_target THEN
      RETURN v_predecessor_pos;
    ELSE
      RETURN v_successor_pos; -- Prefer the higher value on a tie.
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_NEAREST_ARRAY', 'S', gc_error);
      RETURN NULL;
  END binary_search_nearest_array;

  FUNCTION binary_search_nearest(
    p_target       IN NUMBER,
    p_list         IN VARCHAR2
  ) RETURN NUMBER
  IS
    v_debug_module applog.program_name%TYPE := 'SEARCH.BINARY_SEARCH_NEAREST';
    v_debug_msg applog.message%type;
    v_debug_mode VARCHAR2(1) := 'X';
  BEGIN
    RETURN search.binary_search_nearest_array(p_target, util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END binary_search_nearest;

  FUNCTION binary_search_range_array(
    p_range_from   IN NUMBER,
    p_range_to     IN NUMBER,
    p_array        IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS
    v_lower_bound NUMBER;
    v_upper_bound NUMBER;
  BEGIN
    -- Inclusive range: first value >= lower limit, first value > upper limit.
    v_lower_bound := search.binary_search_leftmost_array(p_range_from, p_array, FALSE);
    v_upper_bound := search.binary_search_successor_array(p_range_to, p_array);
    IF v_lower_bound IS NULL OR v_upper_bound IS NULL THEN
      RETURN NULL;
    END IF;
    IF p_range_from > p_range_to THEN
      RETURN 0; -- Empty range.
    END IF;
    IF v_upper_bound = 0 THEN
      v_upper_bound := p_array.COUNT + 1;
    END IF;
    RETURN v_upper_bound - v_lower_bound;
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_RANGE_ARRAY', 'S', gc_error);
      RETURN NULL;
  END binary_search_range_array;
  
  FUNCTION binary_search_range(
    p_range_from   IN NUMBER,
    p_range_to     IN NUMBER,
    p_list         IN VARCHAR2
  ) RETURN NUMBER
  IS
  BEGIN
    RETURN search.binary_search_range_array(p_range_from, p_range_to, util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.BINARY_SEARCH_RANGE', 'S', gc_error);
      RETURN NULL;
  END binary_search_range;

  FUNCTION search_unsorted_array(
    p_target       IN NUMBER,
    p_array        IN plsql_types.t_number_array
  ) RETURN NUMBER
  IS
  BEGIN
    IF p_target IS NULL THEN
      util_admin.log_message('Target must not be NULL.', NULL, 'SEARCH.SEARCH_UNSORTED_ARRAY', 'S', gc_error);
      RETURN NULL;
    END IF;
    IF p_array IS NULL THEN
      util_admin.log_message('Array must not be NULL.', NULL, 'SEARCH.SEARCH_UNSORTED_ARRAY', 'S', gc_error);
      RETURN NULL;
    END IF;
    -- A linear search returns the first match and ignores NULL elements.
    FOR i IN 1 .. p_array.COUNT LOOP
      IF p_array(i) = p_target THEN
        RETURN i;
      END IF;
    END LOOP;
    RETURN 0;
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, 'SEARCH.SEARCH_UNSORTED_ARRAY', 'S', gc_error);
      RETURN NULL;
  END search_unsorted_array;
  
  FUNCTION search_unsorted(
    p_target       IN NUMBER,
    p_list         IN VARCHAR2
  ) RETURN NUMBER
  IS
    v_debug_module applog.program_name%TYPE := 'SEARCH.SEARCH_UNSORTED';
    v_debug_msg applog.message%TYPE;
    v_debug_mode VARCHAR2(1) := 'X';
  BEGIN
    RETURN search_unsorted_array(p_target, util_numeric.list_to_array(p_list));
  EXCEPTION
    WHEN OTHERS THEN
      util_admin.log_message('Unexpected error.', sqlerrm, v_debug_module, 'S', gc_error);
      RETURN NULL;
  END search_unsorted;
  
END search;
/
