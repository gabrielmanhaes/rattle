# search: change events

Crate `search` (Bazel package `build/exp/search/baseline`, target `:search`). Baseline API: `find`, `find_in`,
`count`; e3 adds `find_sorted`. All parameter/result types are `&[u32]`, `u32`, `usize`, `Option<usize>`.

Test categories: `stated_` = baseline requirements (or, in e5, gaps that e5 makes stated); `new_` = stated by event K;
`regression_` = stated by an earlier event, must still hold; `ambiguity_` = discoverable gap (FAQ); `undisclosed_` =
reported only. Gap ids refer to intent.md.

Acceptance packages reference `//build/exp_hidden/search/reference/eK:search`; to evaluate a participant, point the
dep at the participant's crate (same crate name `search`) and put `//library/std` beside it (tests use `Vec`).
Runner per-test timeout is 60 s (bazel/run_tests.sh default), which the performance test relies on.

| Event | Kind(s) | Changes | Gaps touched | Tests added (in eK suite) | Expected to favour |
|---|---|---|---|---|---|
| e1 find_in reports the wrong match | small local bug fix | implementation of `find_in` (backward scan → forward scan); spec optionally tightened with a "first in window" clause | G1w (becomes stated), G1 (stays discoverable) | `new_find_in_reports_the_first_match_in_the_window` | A/B: a two-line local change. C/D must first put "first in window" into the spec or a fresh implementer may again return any match. |
| e2 windows past the end | intentionally relaxed requirement; newly discovered edge case | contract (drop `requires`) and implementation (clamp `end`; proofs change: miss clause now relies on items past the length not existing) | G2 backwards window (discoverable), clamping (stated) | `new_find_in_stops_at_the_end_of_the_list`, `new_find_in_a_window_beyond_the_list`, `ambiguity_find_in_a_backwards_window` | A/B incremental (small edit). C/D need the spec owner to decide `start > end`; adequacy (D) should surface that the spec allows anything there unless stated. |
| e3 fast lookups in sorted logs | optimization request; additional implementation variant | new public function, spec (`IsSorted`, lower-bound predicates), new algorithm and loop invariants | G3 first among duplicates (discoverable), U1 (undisclosed), performance (stated) | `new_find_sorted_reports_a_unique_key`, `new_find_sorted_misses_an_absent_key`, `new_find_sorted_is_fast_on_a_long_list`, `ambiguity_find_sorted_reports_the_first_of_several`, `undisclosed_find_sorted_on_unsorted_input_reports_only_real_matches` | Replacement (C/D): a new algorithm written from a spec. Risk for every workflow: a textbook binary search that stops at any equal key violates G3 while proving a "some position" contract. |
| e4 deleted slots | newly discovered implicit requirement; shared requirement for all variants | spec and implementation of all four functions (guard on `u32::MAX`; miss clauses weakened for that key) | G4 count of MAX (discoverable) | `new_find_never_reports_a_deleted_slot`, `new_find_in_never_reports_a_deleted_slot`, `new_find_sorted_never_reports_a_deleted_slot`, `new_deleted_slots_do_not_hide_records`, `ambiguity_count_ignores_deleted_slots` | Incremental (A/B): one guard per function. In C/D a shared rule across variants must be stated once and re-implemented for each function; risk of regressing earlier behaviour in a fresh implementation. |
| e5 guarantee the earliest position | change that needs no implementation change; shared requirement for all variants | contracts/specs only (add "no earlier match" clauses to `find`, `find_in`, `find_sorted`), possibly loop invariants; no implementation change if G1/G3 were met | G1, G3 become stated | none new; `ambiguity_find_reports_the_first_of_several` and `ambiguity_find_sorted_reports_the_first_of_several` are relabelled `stated_` | B (spec-first) and C/D's spec owner: pure spec work. In C/D a fresh implementation is generated for the new skeleton, which risks regressing e2/e4 behaviour; A may change nothing in code. A participant that missed G1/G3 earlier must now fix code. |

## Test counts per suite

| Suite | stated | ambiguity | new | regression | undisclosed | total |
|---|---|---|---|---|---|---|
| e1 | 8 | 1 | 1 | 0 | 0 | 10 |
| e2 | 8 | 2 | 2 | 1 | 0 | 13 |
| e3 | 8 | 3 | 3 | 3 | 1 | 18 |
| e4 | 8 | 4 | 4 | 6 | 1 | 23 |
| e5 | 10 | 2 | 0 | 10 | 1 | 23 |

## Validation done by the designer
- Baseline builds and proves; public tests (`:search_test`, 4 tests) pass.
- Each `reference/eK` builds and proves; `acceptance/eK` passes against `reference/eK` (all 5).
- Sensitivity: the baseline fails only `new_find_in_reports_the_first_match_in_the_window` of e1; reference e3 fails
  exactly the four e4 deleted-slot tests (3 `new_`, 1 `ambiguity_`) of e4; an any-match binary search fails
  `ambiguity_find_sorted_reports_the_first_of_several`; an unclamped `find_in` failed
  `find_in_stops_at_the_end_of_the_list` (out-of-bounds reads are undefined behaviour in the unproved test build, so
  which past-end test catches it can vary); a linear
  `find_sorted` times out in `new_find_sorted_is_fast_on_a_long_list` (60 s) while the reference passes in ~0.1 s.
