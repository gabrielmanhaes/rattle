# Stakeholder intent: freemap (family `alloc`)

Crate `freemap` (the requested name `alloc` collides with Rattle's own `alloc` library crate, so the compiler
refuses it). A free map is a `&mut [bool]`, `true` = free. Labels: **stated** (in requirements.md or a change
request), **discoverable** (a careful developer would ask, and the FAQ answers), **undisclosed** (the stakeholder
cares but never says; not in the FAQ), **free** (the stakeholder does not care; listed alternatives are all
accepted).

## Baseline (before any event)

| # | Behaviour | Label |
|---|---|---|
| B1 | `allocate` returns `Some(at)` only if `free[at..at+size]` were all free; they are used afterwards. | stated |
| B2 | `allocate` returns `None` only if no `size` consecutive free cells exist. | stated |
| B3 | `release(free, at, size)` marks `free[at..at+size]` free; callers guarantee `at + size ≤ len`. | stated |
| B4 | Total: no panic, always returns. | stated |
| B5 | Deterministic. | stated |
| G1 | Which block: the lowest start index (first fit). | discoverable (requirement 5 makes the choice visible; FAQ Q-which-block) |
| G2 | Frame: no cell outside the block changes, for `allocate` and `release`; `None` leaves the map unchanged. | discoverable (FAQ Q-other-cells; "the map is the only record") |
| G3 | Size 0: the baseline returns `Some(0)`; the stakeholder has not thought about it yet (the answer if asked is the e1 rule). | discoverable |
| G9 | Releasing cells that are already free (double release, or a block that is partly free) is harmless: no panic, cells end up free, others unchanged. | undisclosed |
| F1 | `release` with `at + size > len`. Never happens (precondition). | free |
| F2 | Internal algorithm, helper functions, contract wording, public tests. | free |

## After event 1 (zero-size requests)

Everything above, plus:

| # | Behaviour | Label |
|---|---|---|
| E1a | `allocate(free, 0)` returns `None` on every map (also empty, full, or all free). | stated |
| E1b | `allocate(free, 0)` leaves the map unchanged. | stated |
| E1c | `release(free, at, 0)` does nothing, for every `at ≤ len`. | stated |

G1 (first fit) and G2 (frame) remain discoverable. G9 remains undisclosed.

## After event 2 (next fit)

Everything above, plus `pub fn allocate_next(free: &mut [bool], size: usize, hint: usize) -> Option<usize>`:

| # | Behaviour | Label |
|---|---|---|
| E2a | Result is a fitting block that is marked used (as B1), and `None` only if no block fits (as B2). | stated |
| E2b | For `hint < len`: the lowest start index `≥ hint` that fits; if none, the lowest start index in the map that fits. | stated |
| E2c | A block may start at `hint` even inside a free run (the block starts at `hint`, not at the run's start). | stated ("first block that starts at or after hint") |
| E2d | After wrapping, the block may start before `hint` and extend past it. | discoverable (FAQ Q-next-wrap-crossing) |
| E2e | `size == 0` → `None`, map unchanged. | discoverable (FAQ Q-next-size-zero) |
| E2f | `hint ≥ len` (including `usize::MAX`): any fitting block, but one must be returned if any fits; `None` only if none fits; no panic. | discoverable (FAQ Q-next-hint-past-end); which block is **free** |
| E2g | Frame for `allocate_next` as G2. | discoverable |
| E2h | `allocate` unchanged (still first fit). | stated |

## After event 3 (large fragmented maps)

Everything above, plus:

| # | Behaviour | Label |
|---|---|---|
| E3a | `allocate` and `allocate_next` run in time linear in the map's length: on a ~16.8M-cell map of 256 free runs of 65,535 cells separated by single used cells, a request of 65,536 cells finishes in well under 60 s (the reference takes milliseconds; a check-every-window search takes minutes). | stated (FAQ Q-speed-target gives the numbers) |
| E3b | Results unchanged: still first fit / next fit, same blocks. | stated |

Any linear algorithm is fine (run counting, skipping past a used cell, scanning windows backwards): **free**.

## After event 4 (other cells never change)

Everything above, with G2/E2g now **stated** for all three functions: no cell outside the allocated or released
block changes, and a `None` result leaves the map exactly unchanged. The stakeholder also wants it as a checked
guarantee (public contracts proved by the build); the hidden tests can only check behaviour. No implementation
change is needed if the code already behaves this way (the reference implementation is unchanged).

## After event 5 (best fit for allocate)

Changes G1 for `allocate` only:

| # | Behaviour | Label |
|---|---|---|
| E5a | `allocate` picks the shortest maximal run of free cells whose length is `≥ size`. | stated |
| E5b | The block is placed at the start of that run. | stated |
| E5c | Several equally short runs: the one at the lowest index. | discoverable (FAQ Q-best-fit-tie) |
| E5d | "Maximal run" = consecutive free cells bounded by used cells or the map's ends. | discoverable (FAQ Q-best-fit-run) |
| E5e | `allocate_next` stays next fit, unchanged (in particular, not best fit). | stated |
| E5f | Size 0 → `None`; frame; linear time for both functions, including best fit. | stated |

First fit for `allocate` (G1 before e5) is withdrawn: its tests are dropped from the e5 suite.
G9 stays undisclosed throughout.
