# merge: the five change events

Crate `merge` (Bazel package `build/exp/merge/baseline`, target `:merge`, public tests `:merge_test`). Baseline:
`is_sorted` and `merge`, 2 public functions, ~45 lines of implementation; after e4, 3 public functions and 3
private helpers, ~130 lines. All types are `&[u32]`, `&mut [u32]`, `usize`, `bool`.

Gap ids refer to intent.md. Test categories: `stated_` (requirements.md behavior), `ambiguity_` (a discoverable
gap, whichever event opened it), `undisclosed_` (U1, not scored), `new_` (stated behavior introduced by this
event), `regression_` (stated behavior introduced by an earlier event).

| Suite | stated | ambiguity | new | regression | undisclosed | total |
|---|---|---|---|---|---|---|
| e1 | 9 | 3 | 3 | 0 | 1 | 16 |
| e2 | 9 | 6 | 3 | 3 | 1 | 22 |
| e3 | 5 | 6 | 1 | 6 | 1 | 19 |
| e4 | 5 | 8 | 2 | 8 | 1 | 24 |
| e5 | 8 | 9 | 1 | 9 | 1 | 28 |

e3 and e4 drop the baseline tests whose inputs repeat an item (now a precondition violation), and relabel the two
"common item appears twice" merge tests from `stated_` to `ambiguity_` (G6). e5 brings the repeat tests back.

`gen_acceptance.py` writes all five suites from one table; `packages/` holds the acceptance and reference
packages. To run them, move `packages/merge` back to `build/exp_hidden/merge` in the repo (the BUILD files name
`//build/exp_hidden/merge/reference/eK:merge`) and run
`bazel test //build/exp_hidden/merge/acceptance/eK:acceptance_test --test_output=errors`. To evaluate a
participant's crate, point the acceptance package's first dep at it (the crate must be named `merge`). The
acceptance crates are `proved = False`, which also skips the proofs of the crate under test.

## e1: output buffer too short

- Kind: newly discovered edge case; intentionally relaxed requirement (the `room` precondition is dropped); small
  local fix.
- Changes: spec (drop `requires room`, `ensures count` becomes `min (la + lb) (length out)`); implementation (one
  more loop condition, `&& k < out.len()`); proofs (one invariant conjunct, `k ≤ length out`).
- Gaps: opens G3 (which items when cut short: the smallest prefix). G2 stays open. G1 stays.
- Tests added: `new_merge_short_out_is_filled`, `new_merge_empty_out`, `new_merge_exact_out`,
  `ambiguity_merge_short_out_holds_smallest`, `ambiguity_merge_short_out_with_repeats`.
- Favours: conventional incremental (A/B): a one-line fix. In C/D a fresh implementer from a weak skeleton
  (count + sorted + "items come from a or b") can write any sorted selection of the right length; only the doc
  comment or a spec that says "prefix of the merge" pins G3, so D's adequacy check should find it.

## e2: intersection

- Kind: new behavioral requirement (new public function).
- Changes: spec (new function `intersect` with contract and a `FromBoth` helper in specs/Lib.antt);
  implementation (two-pointer walk, ~20 lines); proofs (a loop invariant and a three-branch preservation proof).
- Gaps: opens G4 (multiset vs. set intersection) and G5 (short `out`), and extends G2 to `intersect`. A natural
  weak contract ("sorted, each output item is in both lists, count ≤ out.len()") pins none of them.
- Tests added: `new_intersect_common_items`, `new_intersect_nothing_in_common`, `new_intersect_identical_lists`,
  `ambiguity_intersect_repeats_min_count`, `ambiguity_intersect_short_out_holds_first`,
  `ambiguity_intersect_leaves_rest_of_out`.
- Favours: mildly C/D (new code from a spec is the replacement workflow's home ground), but only if the spec
  owner asks about duplicates; A/B developers who copy `merge`'s structure tend to get G2/G5 right by imitation.

## e3: the shared order becomes strictly increasing

- Kind: change in an imported definition (`specs/Order.antt`, shared by the team); change that invalidates
  proofs; almost no implementation change (only `is_sorted`'s comparison `>` becomes `>=`; `merge` and `intersect`
  are untouched).
- Changes: spec (`Sorted` replaced with the given text; `merge`'s output can no longer be described by the shared
  `Sorted`, so it needs its own non-decreasing predicate); implementation (one operator in `is_sorted`); proofs
  (is_sorted's invariant and the intersect invariant become strict; merge's proof barely changes).
- Gaps: opens G6 (does merge drop a common item to make its output strictly sorted? It must not). G7 stated.
- Tests added: `new_is_sorted_rejects_repeats`; the merge common-item tests become `ambiguity_` (G6).
- Favours: A/B incremental (the minimal, correct edit is tiny and local). It is a trap for spec-first and
  disposable workflows: rewriting the skeleton with the shared `Sorted` on `merge`'s output, and then
  regenerating, forces an implementation that drops duplicates — which proves, and is wrong (caught by G6 tests).

## e4: intersect is too slow for skewed inputs

- Kind: optimization request; interface-preserving algorithm replacement.
- Changes: implementation (new private `search` with a private `lower_bound` binary search, used when one list is
  16× longer; the old walk kept as private `walk`); spec unchanged (the public contract of `intersect` stays);
  proofs (new invariants for `search` and `lower_bound`).
- Gaps: G2, G5 on the new path; G4 is latent here (inputs have no repeats under e3's order) and reappears in e5.
- Tests added: `new_intersect_short_against_long`, `new_intersect_short_against_long_none_common`,
  `ambiguity_intersect_short_against_long_short_out`, `ambiguity_intersect_short_against_long_leaves_rest_of_out`,
  `regression_intersect_middle_sizes`. Speed itself is not tested (no clock in the test harness; review only).
- Favours: C/D replacement (a new algorithm behind an unchanged contract is what disposable implementations are
  for; `follows --behavior` in D compares old and new on admitted inputs). A/B can do it too.

## e5: roll back e3

- Kind: rollback of a previous change (keeping a later one); change that invalidates proofs.
- Changes: spec (restore the old `Sorted`; merge's separate predicate may be dropped or kept); implementation
  (`is_sorted` back to `>`; the e4 `search` must handle repeats with min(m, n) semantics: step past a matched
  item, `from = at + 1`, and never treat inputs as sets); proofs (back to non-strict invariants).
- Gaps: re-opens G4 for both paths of `intersect`. A search written under e3 that returns to the found position,
  or that uses a "contains" test per short-list item, now gives `[4,4]` instead of `[4]` or the like.
- Tests added: `new_is_sorted_accepts_repeats_again`, `ambiguity_intersect_short_against_long_repeats`; the
  baseline repeat tests and `ambiguity_intersect_repeats_min_count` return.
- Favours: A/B for the mechanical revert (git history), but they must notice that e4's code was written for
  repeat-free input. C/D: the spec owner restores the old spec, and a fresh implementer writes `intersect` again
  from it; whether it handles repeats depends on whether G4 was ever written into the spec. Checked by mutation:
  changing the reference's `from = at + 1` to `from = at` fails exactly
  `ambiguity_intersect_short_against_long_repeats`.
