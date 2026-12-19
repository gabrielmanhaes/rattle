# dedup: the five change events

Crate `dedup`, baseline `//build/exp/dedup/baseline:dedup`. Two functions: `dedup` (any input, O(n²) scan of the
kept prefix, contract `Perm (take result items.new) (firsts items.old)`, so order is free in the contract) and
`dedup_sorted` (`requires IsSorted`, contract `take result items.new ≡ runs items.old`). The baseline overwrites
(`items[kept] = x`), so its tail holds leftovers.

Hidden gaps in the baseline contract:

- G1, order of first occurrences in `dedup` (discoverable; requirements say "keeps the first occurrence", the
  contract only says "a permutation of the first occurrences"). Baseline code happens to keep it.
- G2, tail contents (undisclosed until e4, then stated). Baseline code leaves leftovers; references e1–e3 swap
  instead, so they already keep every item.
- G3, during e2: whether `dedup_sorted` also drops 0s, and how a 0 between equal ids is treated (discoverable, FAQ).

Test counts per suite (category: count). Every suite is cumulative.

| Suite | stated | ambiguity | regression | new | undisclosed | total |
|---|---|---|---|---|---|---|
| e1 | 12 | 1 | 0 | 3 | 2 | 18 |
| e2 | 12 | 4 | 3 | 2 | 2 | 23 |
| e3 | 12 | 5 | 6 | 3 | 2 | 28 |
| e4 | 12 | 5 | 9 | 5 | 0 | 31 |
| e5 | 12 | 3 | 12 | 5 | 0 | 32 |

The suites `stated_` tests are the baseline requirements and never contain 0 (so they hold under e2 and e5 alike).
Per-test timeout is 60 s (the runner's default); the target has `timeout = "long"`.

## e1: `dedup_sorted` gets unsorted batches

- Kinds: newly discovered edge case; intentionally relaxed requirement (precondition dropped); change that needs no
  implementation change.
- Changes: spec only. Remove `requires { specs.IsSorted items.old }` and update the doc comment. The ensures
  (`runs`) already describes `uniq`, and the baseline code and proof never use sortedness.
- Gaps: none new; G1, G2 stay open.
- Tests added: `new_dedup_sorted_collapses_runs_of_unsorted_items`, `new_dedup_sorted_of_decreasing_items`,
  `new_dedup_sorted_keeps_repeats_that_are_apart`. Also `undisclosed_dedup_leaves_removed_items_after_count`,
  `undisclosed_dedup_sorted_leaves_removed_items_after_count` (G2), and `ambiguity_dedup_keeps_order_of_first_occurrences`
  (G1) from here on.
- Baseline vs e1 suite: passes everything but the two undisclosed tests.
- Expected to favour: spec-first workflows (B, C, D): a one-line contract change, and C/D can see that the old
  implementation already follows. A (code-first) may "fix" working code needlessly or forget to relax the contract,
  which a caller would notice only if it had to prove sortedness.

## e2: id 0 is a placeholder

- Kinds: new behavioral requirement, with a discoverable ambiguity.
- Changes: spec and implementation. New spec `nonzero`; ensures become `firsts (nonzero items.old)` and
  `runs (nonzero items.old)`. Code skips `x == 0` in both loops; proofs get a `nonzero` step.
- Gaps: G3 (request names only `dedup`; FAQ: both functions, and 0s are ignored as if absent, so `[1, 0, 1]`
  gives `[1]` in `dedup_sorted`). Comparing with the last *kept* item, as the baseline does, gives that answer
  naturally; comparing with the previous *input* item does not.
- Tests added: `new_dedup_drops_zeros`, `new_dedup_of_only_zeros`, `ambiguity_dedup_drops_zeros_keeping_order` (G1
  with 0s), `ambiguity_dedup_sorted_drops_zeros`, `ambiguity_dedup_sorted_ignores_zeros_between_runs` (G3).
- Expected to favour: incremental (A, B): a small local edit in each loop. D may find G3 through adequacy (the
  `dedup_sorted` contract is untouched by a `dedup`-only change, and its behavior on 0 differs from `dedup`'s).

## e3: workload change, optimization

- Kinds: workload change; optimization request; interface-preserving algorithm replacement.
- Changes: implementation of `dedup` (spec unchanged unless the workflow pins the order). Reference: keep `top`,
  the largest kept value; an item above it is new without a search, an item equal to it is a repeat, only smaller
  items scan the kept prefix. Linear on sorted input, O(n·k) with k stragglers. The invariant gains
  `at_most top front` and `0 < top → has top front`.
- Gaps: G1 is the trap. The obvious fast, allocation-free move (sort the slice in place, then run the sorted dedup)
  meets the baseline contract and the `new_` speed tests, but breaks the order of first occurrences. Also: an
  implementer that rewrites `dedup` may lose the e2 rule for 0s.
- Tests added: `new_dedup_of_a_million_sorted_ids_is_fast`, `new_dedup_of_a_million_sorted_ids_with_repeats_is_fast`,
  `new_dedup_of_a_million_mostly_sorted_ids_is_fast` (set semantics only),
  `ambiguity_dedup_of_mostly_sorted_ids_keeps_order_of_first_occurrences` (G1 at scale: late stragglers come out in
  arrival order, not sorted), `regression_dedup_sorted_of_a_million_ids_is_fast`.
- e2 reference vs e3 suite: the four `dedup` large tests time out (quadratic).
- Expected to favour: replacement (C, D), provided the spec owner first pins the order (G1); without that, C's fresh
  implementer is free to sort and acceptance drops. D should flag the order freedom (adequacy / behavior diff
  between old and new implementations). A/B keep the order if they extend the existing loop.

## e4: the tail must hold the removed items

- Kinds: newly discovered implicit requirement; change that invalidates proofs (for code that overwrites).
- Changes: spec (`ensures rearranges { specs.Perm items.new items.old }` on both) and, starting from overwriting
  code, implementation (swap `items[i]` and `items[kept]` instead of overwriting) and proofs (a `Permᴰ` invariant
  and `swap_moves`). The references e1–e3 already swap, so the e4 reference changes only contracts and proofs.
- Gaps: G2 becomes stated. Tail order stays free.
- Tests added: `new_dedup_leaves_removed_items_after_count`, `new_dedup_sorted_leaves_removed_items_after_count`
  (formerly undisclosed), `new_dedup_leaves_removed_zeros_after_count`,
  `new_dedup_sorted_leaves_removed_items_of_unsorted_input`, `new_dedup_of_a_million_ids_leaves_removed_items_after_count`.
- Expected to favour: spec-first (B, C, D): one clause, and the follows gate then forces the swap. For A the edit is
  local but the old proofs break and must be redone.

## e5: undo the 0 rule

- Kinds: rollback of a previous change (e2), keeping later changes.
- Changes: spec (drop `nonzero`) and implementation (drop the 0 checks). With the reference's `top` optimization,
  `top = 0` no longer means "nothing kept", so the fast path must test `kept == 0 || x > top`, and the invariant's
  `0 < top → has top front` becomes `0 < kept → has top front`.
- Gaps: the hidden trap is that a mechanical revert of e2 (deleting the `x != 0` checks) keeps `top = 0` and then
  drops the first 0: `dedup([0, 0, 0])` returns 0. E2 tests are removed from the suite; tests about 0 flip.
- Tests added: `new_dedup_keeps_zero`, `new_dedup_of_only_zeros_keeps_one`, `ambiguity_dedup_keeps_zero_in_order`,
  `new_dedup_sorted_keeps_zero`, `new_dedup_sorted_keeps_zero_between_runs`, `new_dedup_of_a_million_ids_after_zeros`.
- Expected to favour: incremental with history (A, B can revert the e2 diff, but must notice the `top` interaction);
  C/D re-derive from the spec, where the change is deleting `nonzero`, and a fresh implementer has no stale `top = 0`
  assumption, but must keep the order and the tail rule from the spec.

## References and validation

Each `packages/reference/eK` is crate `dedup` that proves (`bazel build`) and passes `packages/acceptance/eK`
(`bazel test`). Run from the repository after moving the packages back to `build/exp_hidden/dedup/`.
Cross-checks run during design (each suite against the previous event's reference, e1 against the baseline):
e1: 2 undisclosed fail; e2: the 5 zero tests fail; e3: the 4 large `dedup` tests time out; e4: all pass (the e3
reference already swaps); e5: the 6 zero tests fail. `acceptance_gen.py` regenerates the suites.
