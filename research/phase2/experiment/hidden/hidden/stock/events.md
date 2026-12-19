# Stock family: events

Crate `stock`; baseline `build/exp/stock/baseline` (`reserve`, `release`, about 30 lines of code; one AnTT lemma file).
Hidden test names keep their suffix across suites; the prefix says the category in that suite (a `new_` test becomes
`regression_` later, and the baseline gaps' `ambiguity_` tests become `stated_` once event 3 states them).
Test counts per suite (stated / ambiguity / new / regression / undisclosed): e1 10/7/2/0/0 = 19; e2 10/10/9/2/0 = 31;
e3 17/3/0/11/0 = 31; e4 20/3/0/11/0 = 34; e5 18/4/3/12/1 = 38.

Gaps that the baseline contracts leave open: failure frame of `reserve`/`release` (a failed call may change the table,
e.g. a partial reservation), and success frame (other items' counts may change). Both discoverable (Q-failed-reserve,
Q-failed-release, Q-other-items), and both stated by event 3.

## e1: zero-unit requests

- Kinds: newly discovered edge case; small local fix.
- Changes: specification (`decides` of both functions gets `0 < amount`) and implementation (one condition in each).
  Existing proofs go through with the default tactic.
- Gaps touched: a zero-unit request that is refused must change nothing (B4, still discoverable here).
- Tests added: `new_reserve_zero_refused`, `new_release_zero_refused`; `ambiguity_zero_reserve_changes_nothing`,
  `ambiguity_zero_release_changes_nothing` (plus the baseline-gap `ambiguity_` tests and the `stated_` baseline tests).
- Expected to favour: A/B (conventional incremental): two one-line edits. C/D pay a full re-implementation for it.

## e2: reserving a whole order

- Kinds: new behavioral requirement (all-or-nothing batch).
- Changes: new public function `reserve_order` with spec (`CanFill`, `Filled`, all-or-nothing clause),
  implementation (check pass, then take pass), loop invariants and one hand proof (`proofs/Orders.antt`, the take
  loop's invariant needs a case split on the written index; lemmas in `proofs/Counts.antt`).
- Gaps touched: order longer than the table (discoverable, Q-order-longer: refuse even with zero extras); empty /
  all-zero orders (discoverable, Q-order-empty, Q-order-zero-entries: succeed; conflicts with a naive reading of e1);
  all-or-nothing is stated. A natural but wrong implementation stops at the first short item after taking earlier
  ones; another returns `false` on an all-zero order by reusing `reserve`.
- Tests added: 9 `new_order_*` (stated behaviour, including failure on the first/last item and unchanged table) and 3
  `ambiguity_` (`order_longer_than_table_refused`, `empty_order_succeeds_and_changes_nothing`,
  `all_zero_order_succeeds_and_changes_nothing`).
- Expected to favour: neither clearly; spec-first (B/C/D) should help state all-or-nothing precisely, and D's
  adequacy tools may surface the longer-order freedom. A may skip the longer-order question.

## e3: audit of the contracts

- Kinds: newly discovered implicit requirement; change that needs no implementation change.
- Changes: specification only (`reserve`/`release` get `stock.new ≡ set stock.old item ...` on success and
  `stock.new ≡ stock.old` on failure). The reference's code is byte-for-byte e2's; the default tactic proves the new
  clauses. A workflow whose code had a partial reservation or a stray write must fix it now.
- Gaps touched: closes B4/B5 (failure and success frames).
- Tests added: none new; the 7 baseline-gap tests are relabelled `stated_`.
- Expected to favour: C/D and B (spec-only change: the old implementation should still follow, with no new
  implementer round needed); A may change nothing at all (code-first), which passes acceptance but not the audit
  intent — a reviewer should catch that the contracts are unchanged.

## e4: faster orders

- Kinds: optimization request; interface-preserving algorithm replacement; change that invalidates proofs.
- Changes: implementation of `reserve_order` (one pass that takes as it goes, and on a short item puts back what it
  took, walking backwards); new loop invariants for both loops and three hand proofs (take loop, undo loop, and the
  all-or-nothing return via a list-extensionality lemma `same_counts`). The contract is unchanged.
- Gaps touched: none new, but the undo path is where an all-or-nothing violation (off-by-one in the undo, or undoing
  the short item too) would appear; covered by stated tests on long orders failing late.
- Tests added: `stated_large_order_succeeds`, `stated_large_order_short_at_the_end_restores_everything`,
  `stated_order_short_in_the_middle_restores_everything`. Speed and "no allocation" are wanted (Q-faster) but not
  tested by acceptance.
- Expected to favour: C/D (replacement under an unchanged contract; `follows.sh` gives the acceptance gate directly),
  while A/B must rework the proofs of the old loops.

## e5: bin capacity

- Kinds: changed behavioral requirement (tighter limit) that invalidates the old `release` bound; small local change.
- Changes: specification (`CanPut` uses `CAPACITY = 1000000` in place of `u32::MAX`) and implementation (a private
  `const CAPACITY`, and `amount > CAPACITY || stock[item] > CAPACITY - amount` to avoid underflow). Default tactic
  proves it.
- Gaps touched: items already above capacity (discoverable, Q-capacity-existing: release onto them refused;
  undisclosed: they stay reservable, singly and in orders).
- Tests added: `new_release_up_to_capacity`, `new_release_over_capacity_refused`,
  `new_release_after_reserve_back_to_capacity`, `ambiguity_release_onto_item_above_capacity_refused`,
  `undisclosed_item_above_capacity_still_reservable`. Removed: `stated_release_up_to_u32_max` (no longer intended);
  `release_refuses_overflow` stays as `regression_`.
- Expected to favour: A/B (a local edit). Implementations that compute `stock[item] + amount` in `u32` without care
  fail to prove; ones that reject over-capacity items wholesale fail the undisclosed test.

## Reference solutions

`packages/reference/eK` (crate `stock`) prove and pass `packages/acceptance/eK`. e1 = baseline + zero rule; e2 = e1 +
two-pass `reserve_order`; e3 = e2 with strengthened contracts, same code; e4 = e3 with single-pass/undo
`reserve_order`; e5 = e4 with the capacity. To run them again, move `packages` back to
`build/exp_hidden/stock` in the repository and run
`bazel test //build/exp_hidden/stock/acceptance/eK:acceptance_test --test_output=errors`.
`gen_acceptance.py` regenerates the five suites.
