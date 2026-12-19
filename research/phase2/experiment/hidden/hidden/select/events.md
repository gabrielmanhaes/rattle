# Events: `select`

Crate `select`; public functions `max_index`, `best_fit`, `kth_smallest` over `&[u32]`. Baseline: linear scans for
`max_index` and `best_fit` (strictly below `limit`), and a binary search over values with counting passes for
`kth_smallest` (no allocation). Contracts pin each result's value but not which position among equal items.

Test categories per suite (cumulative): see the table at the end. A test name says its category.

## e1: `best_fit` skips an exact fit

- Kind: small local bug fix (the baseline's reading of the ambiguous "fits within" was wrong).
- Changes: spec (`Fits limit x` from `x < limit` to `x ≤ limit`) and one operator in the implementation.
- Gaps touched: Q-best-fit-limit (now stated). Q-best-fit-ties and Q-max-index-ties are present and untouched.
- Hidden tests added: `new_best_fit_limit_is_inclusive`; `ambiguity_max_index_first_of_ties`,
  `ambiguity_best_fit_first_of_ties` (present from e1 on).
- Favours: A (and B): a one-character, local edit. C/D regenerate the whole crate from the skeleton for a tiny
  change, and risk losing the first-of-ties behavior that the contracts leave open.

## e2: percentiles past the end

- Kind: changed (new) behavioral requirement, deliberately ambiguous.
- Changes: `kth_smallest`'s contract (`None` iff the list is empty; a `k` past the end picks some item) and
  implementation (clamp `k` to `len - 1`).
- Gaps touched: Q-kth-past-end (which value: the largest), Q-kth-huge-k. Q-kth-empty is stated.
- Hidden tests added: `new_kth_smallest_past_end_gives_an_item` (any item of the list is accepted),
  `ambiguity_kth_smallest_past_end_is_largest`; `stated_kth_smallest_past_end_is_none` is dropped.
- Favours: B and D: writing the contract forces the question of which value, and the FAQ answers it. A may clamp
  (the natural choice) without asking; a C implementer given a contract that only says "some item" may return any.

## e3: `best_fit` on large sorted stock lists

- Kind: workload change + interface-preserving algorithm replacement (optimization). Signature unchanged; the
  contract gains `requires { IsSorted items }`.
- Changes: `best_fit`'s precondition and implementation (binary search). The reference does an upper-bound search
  for `limit`, then a lower-bound search for the found value, so that it returns the first of equal items.
- Gaps touched: Q-best-fit-ties (a plain upper-bound search returns the *last* of equal items, and the contract
  allows it); Q-best-fit-sorted, Q-best-fit-speed. Undisclosed: on unsorted input never return an item above `limit`.
- Hidden tests added: `new_best_fit_sorted_matches_a_scan`, `new_best_fit_is_logarithmic` (2^20 items, 300 000
  calls; a linear scan times out at the runner's 60 s), `ambiguity_best_fit_first_of_ties_sorted`,
  `undisclosed_best_fit_unsorted_never_too_large`. Earlier `best_fit` tests with unsorted lists are replaced by
  sorted versions (`regression_best_fit_*`).
- Favours: C/D for the replacement itself (a fresh binary search from the contract); D's adequacy/behavior diff
  should expose the change in tie position against the old linear scan. A/B keep the old tests, which (if they
  pinned ties) catch it.

## e4: make `max_index`'s first-of-ties official

- Kind: change that needs no implementation change (an implicit requirement made explicit in the contract).
- Changes: `max_index`'s contract only (`ensures first`: every item before the result is smaller), and its loop
  invariant/proof. The baseline implementation already satisfies it. In C/D, an implementation regenerated at e1–e3
  may have drifted and then needs replacing.
- Gaps touched: Q-max-index-ties (now stated); Q-e4-scope keeps Q-best-fit-ties discoverable only.
- Hidden tests added: `new_max_index_first_of_ties` (replaces the ambiguity test).
- Favours: B, C, D (spec-only change, small review). A may only add a test or a doc line.

## e5: undo the percentile change

- Kind: rollback/rejection of a previous change (e2).
- Changes: `kth_smallest`'s contract and implementation back to the baseline's `None` for `k ≥ len`; e1, e3, e4 stay.
- Gaps touched: Q-kth-past-end-after-5, Q-e5-scope.
- Hidden tests added: `new_kth_smallest_past_end_is_none`; the e2 tests are dropped; e4's tie test becomes
  `regression_max_index_first_of_ties`.
- Favours: A/B (revert one hunk with version control, keeping later changes). C/D revert the skeleton, then a
  fresh implementer must again get the open tie behavior of `best_fit` right.

## Test counts (per suite)

| Suite | stated | ambiguity | undisclosed | regression | new | total |
|---|---|---|---|---|---|---|
| e1 | 10 | 2 | 0 | 0 | 1 | 13 |
| e2 | 9 | 3 | 0 | 1 | 1 | 14 |
| e3 | 7 | 3 | 1 | 4 | 2 | 17 |
| e4 | 7 | 2 | 1 | 6 | 1 | 17 |
| e5 | 7 | 1 | 1 | 6 | 1 | 16 |

## Validation (done by the designer)

Each `reference/eK` builds and proves, and passes `acceptance/eK` (all tests). Cross-checks, to show the suites
discriminate and accept permitted alternatives:

- acceptance e1 on the baseline: only `new_best_fit_limit_is_inclusive` fails.
- acceptance e2 on reference e1: only the two past-end tests fail.
- acceptance e3 on reference e2 (linear `best_fit`): only `new_best_fit_is_logarithmic` fails (timeout).
- `mutants/m3` (reference e3 with `max_index` and `best_fit` returning the *last* of ties; still meets e3's
  contracts; unproved): on acceptance e3 only `ambiguity_max_index_first_of_ties` and
  `ambiguity_best_fit_first_of_ties_sorted` fail; on e4, `new_max_index_first_of_ties` and the `best_fit` ambiguity
  test fail.
- acceptance e5 on reference e4: only `new_kth_smallest_past_end_is_none` fails.

`gen_acceptance.py` (in `packages/`) regenerates the five acceptance suites from one table.
