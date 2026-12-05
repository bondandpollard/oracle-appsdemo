# SEARCH package — reference and testing

The APPSDEMO SEARCH package provides numeric search functions for one-based, dense VARRAYs (`PLSQL_TYPES.T_NUMBER_ARRAY`) and comma-separated lists. The package specification is the definitive interface reference. The list functions call `UTIL_NUMERIC.LIST_TO_ARRAY`; numeric conversion follows the session's numeric conventions.

## Public interfaces

Except for `BINARY_CHOP_SEARCH`, each list function has a corresponding `_ARRAY` function. `p_target` is numeric, `p_list` is the comma-separated string, and `p_array` is the VARRAY. The legacy chop uses `p_key` instead of `p_target`. The range functions take `p_range_from` and `p_range_to` rather than `p_target`. The leftmost and rightmost functions also accept `p_exact_match IN BOOLEAN DEFAULT TRUE`.

| List function | Array function | Return value |
|---|---|---|
| `binary_chop_search` | — | Any matching position in the internally sorted array |
| `binary_search` | `binary_search_array` | Any matching position |
| `binary_rank` | `binary_rank_array` | Count of values strictly smaller than target |
| `binary_search_leftmost` | `binary_search_leftmost_array` | First match, or missing-value insertion position in non-exact mode |
| `binary_search_rightmost` | `binary_search_rightmost_array` | Last match, or missing-value insertion position in non-exact mode |
| `binary_search_predecessor` | `binary_search_predecessor_array` | Last position strictly below target |
| `binary_search_successor` | `binary_search_successor_array` | First position strictly above target |
| `binary_search_nearest` | `binary_search_nearest_array` | Closest strict neighbour; ties favour successor |
| `binary_search_range` | `binary_search_range_array` | Inclusive count of all matching elements |
| `search_unsorted` | `search_unsorted_array` | First matching position (linear search, ignores NULL elements) |

## Input and return conventions

- Sorted searches require an ascending collection with no NULL elements. Duplicates are permitted. The legacy chop sorts the input first; linear unsorted search does not require sorting and ignores NULL elements.
- Position results are one-based. Zero means no match or no neighbour; a count of zero is valid. NULL means invalid input or a failure, with a diagnostic reported through UTIL_ADMIN.
- Initialised empty VARRAYs are valid. They return zero for exact match, neighbour, rank or range searches, and one for non-exact insertion. An uninitialised (atomically NULL) collection is invalid. Oracle treats an empty string as NULL, so an empty list string is invalid. NULL targets, range limits and exact-match flags are invalid.
- Leftmost/rightmost non-exact searches return a matching position if one exists. Only a missing target returns an insertion index in 1..COUNT+1. An index of COUNT+1 represents append; it is not an existing element.
- Nearest means nearest *strict* predecessor or successor, not an exact match. When distances tie, return the successor position. If neither exists return zero.
- Range endpoints are inclusive; duplicates count separately. A reversed range returns zero for valid inputs.

## Worked example

Array: `1,1,2,2,2,3,4,4,4,4,5,6,8`.

| Operation | Expected |
|---|---:|
| Leftmost 4 | 7 |
| Rightmost 4 | 10 |
| Rank 4 | 6 |
| Predecessor 4 | 6 |
| Successor 4 | 11 |
| Nearest 4 | 11 |
| Non-exact rightmost 99 | 14 |
| Successor 99 | 0 |
| Nearest 99 | 13 |
| Inclusive range 4..4 | 4 |
| Inclusive range 4..4.5 | 4 |
| Inclusive range 9..99 | 0 |

## Implementation and complexity

The leftmost loop finds the first position with value >= target; the rightmost loop finds the first position with value > target. The candidate boundary interval is [1, COUNT+1]. Its midpoint is always a real index while the loop executes. COUNT+1 is a sentinel boundary, never dereferenced. The rightmost resolution checks the element immediately before that boundary, returning the last match if present.

Rank equals the lower boundary minus one. The predecessor position equals rank. The successor function converts the rightmost result into the first strictly greater position. Inclusive range count equals the upper boundary of the upper limit minus the lower boundary of the lower limit, substituting COUNT+1 where the successor is absent.

Each binary search loop takes O(log n) comparisons and O(1) auxiliary space. The input validators scan the collection and take O(n) time; the complete validated calls are therefore linear in array length, excluding list conversion and other overhead. List parsing, collection construction and legacy sorting add cost. The legacy sort is quadratic. Unsorted search is linear. Diagnostic logging may add database access overhead.

The UTIL_NUMERIC validation helpers treat initialised empty arrays as containing no NULL elements and being sorted. A NULL collection is invalid: ARRAY_CONTAINS_NULL returns TRUE and IS_SORTED_ARRAY returns FALSE.

## Regression tests

Run `test/regression-testing/test_search.sql` from the repository root in a clean SQL*Plus session connected to a test APPSDEMO installation after compiling the packages. Alternatively, from the regression-testing directory, run `@test_search.sql`. It asserts expected results for all public SEARCH functions, input and boundary cases, the two numeric validation helpers, original-order duplicate removal, and a small STATS regression. The deliberately invalid cases emit diagnostic messages. A successful run reports `SEARCH tests: 130 passed, 0 failed`; any failed assertion produces an error. Review the output before release.
