# Change events: freemap (family `alloc`)

Test labels: `stated_` = stated in requirements.md; `new_` = requested by this event's text; `regression_` =
requested by an earlier event and still wanted; `ambiguity_` = discoverable gap answered by the FAQ;
`undisclosed_` = never said (reported, not scored). Exhaustive tests run every map of up to 7 cells, every size,
and (for `allocate_next`) every hint up to `len + 2` plus 1000 and `usize::MAX`. Size-0 cases are excluded from
the exhaustive `stated_`/`ambiguity_` checks so that the zero-size rule is scored only by its own tests.

Baseline: `allocate` (first fit, checks every window: O(n·size)), `release`, private `is_free` and `fill`.
Contracts state B1–B3 only: no frame (G2), no "lowest index" (G1), and `none` says `result ≡ None → NoFit`, which
is false for size 0 once size 0 must return `None`. The private `fill` already proves its own frame.

## e1: zero-size requests
- Kinds: newly discovered edge case; small local fix. It also invalidates the old `none` postcondition (a size-0
  `None` contradicts `NoFit`), so the contract must change, not only the code.
- Changes: spec (add `size ≡ 0 → result ≡ None`, weaken `none` to `size ≡ 0 ⊎ NoFit`) and implementation (one
  guard). `release` needs nothing.
- Gaps touched: G3 (becomes stated). G1, G2 still open.
- Tests added: `new_zero_size_*` (4). Suite: stated 6, new 4, ambiguity 5, undisclosed 1 (16).
- Expected to favour A/B: a one-line fix. C/D have a fresh implementer rewrite `allocate` from the skeleton; if the
  skeleton doesn't pin first fit (G1) or the frame (G2), the new implementation may legitimately break them.

## e2: next fit (`allocate_next`)
- Kinds: additional implementation variant; new behavioural requirement.
- Changes: spec (new function and its contract) and implementation (new function); `allocate` unchanged.
- Gaps touched: E2d wrap crossing the hint, E2e size 0, E2f hint past the end (free choice, but must find a block),
  E2g frame; G1 for `allocate` still open.
- Tests added: `new_next_*` (7), `ambiguity_next_*` (5). Suite: stated 6, regression 4, new 7, ambiguity 10,
  undisclosed 1 (28).
- Expected: roughly neutral. A/B reuse the existing helpers; C/D get a clean new function from a spec but must
  resolve the wrap and hint-past-end questions (D's adequacy reports should surface them).

## e3: large, fragmented maps
- Kinds: workload change; optimization request; interface-preserving algorithm replacement.
- Changes: implementation only (contracts unchanged; speed is not in the contracts). The reference replaces the
  per-window check with one pass that counts the current run of free cells, which needs new loop invariants and a
  hand proof (proof repair).
- Gaps touched: G1/E2b (results must not change: the replacement must still be first fit / next fit), E3a speed.
- Tests added: `new_large_*` (3): ~16.8M-cell maps of 256 runs of 65,535 free cells, requests of 65,536; 60 s per
  test. Calibrated: the baseline-style algorithm times out on all three (60 s each); the reference passes all
  three in about 0.1 s together. Suite: stated 6, regression 11, new 3, ambiguity 10, undisclosed 1 (31).
- Expected to favour replacement (C/D): a new algorithm written against the spec. Risk for C/D: if G1 isn't in
  the spec, a "faster" implementation may return a different block (e.g. the run with most room), and only the
  `ambiguity_lowest_address_*` tests catch it.

## e4: other cells never change
- Kinds: newly discovered implicit requirement; change that needs no implementation change.
- Changes: spec only (frame postconditions for all three public functions, and "None leaves the map unchanged").
  The reference e4 is byte-identical to e3, whose contracts already state the frame; the baseline's private
  `fill` already proves it, so lifting it to the public contracts is cheap.
- Gaps touched: G2/E2g become stated.
- Tests: the four frame tests (`ambiguity_*changes*` before) become `new_`, plus 3 more `new_` (exhaustive release
  frame, failed `allocate_next` frame for every hint, frame on a large map). Suite: stated 6, regression 14,
  new 7, ambiguity 6, undisclosed 1 (34).
- Expected to favour spec-first workflows (B/C/D): only contracts change. A may add tests only; the hidden tests
  can't tell, but the reviewer should ("guaranteed, checked"). C/D should not commission a new implementation
  (doing so is wasted work, and a risk).

## e5: best fit for `allocate`
- Kinds: new (changed) behavioural requirement that reverses earlier first-fit behaviour; algorithm replacement.
- Changes: spec (drop/replace the first-fit postcondition of `allocate`) and implementation (one-pass best fit:
  track the shortest long-enough run; a hand proof for the loop). `allocate_next` must stay next fit.
- Gaps touched: E5c ties (discoverable), E5d maximal run (discoverable), E5e next stays next fit (stated), speed
  and frame (regression).
- Tests: removes `ambiguity_lowest_address_*` (superseded). Adds `new_best_fit_*` (4, the exhaustive one accepts
  any of the equally short runs), `regression_next_is_not_best_fit`, `regression_large_best_fit_is_fast`,
  `ambiguity_best_fit_ties_take_the_lowest_run`. Suite: stated 6, regression 23, new 4, ambiguity 5,
  undisclosed 1 (39).
- Expected to favour replacement (C/D): a new algorithm from a new spec. Risks: an implementer that shares the
  search with `allocate_next` and changes both; a quadratic best fit (fails the 60 s test); ties to the last run.

## Undisclosed throughout
- G9: releasing cells that are already free must not panic, and leaves them free (`undisclosed_releasing_free_cells_is_harmless`).
  A spec-first workflow that adds `requires` "cells are used" to `release` is still fine, as long as the code
  doesn't assert it at run time.

## Validation
- Every reference `eK` proves (`bazel build //build/exp_hidden/alloc/reference/eK:freemap`) and passes its
  `acceptance/eK` suite.
- Acceptance e1 against the baseline: 3 failures (`new_zero_size_is_refused`, `_leaves_map_alone`,
  `_on_every_small_map`; release of size 0 already did nothing). Acceptance e3 against reference e2 (naive
  search): the 3 `new_large_*` tests time out (60 s each). Acceptance e5 against reference e4 (first fit):
  5 failures (the 3 `new_best_fit_*` that pin a result, `regression_large_best_fit_is_fast`, and the tie test).
  Acceptance e4 against reference e3 passes (no implementation change needed).
- Packages are in `packages/` (move them back under `rattle/build/exp_hidden/alloc/` to run them; labels use that
  path).
