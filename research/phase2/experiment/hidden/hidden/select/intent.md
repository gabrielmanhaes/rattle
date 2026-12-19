# Stakeholder intent: `select`

Labels: **stated** (in requirements.md or a change request), **discoverable** (a careful developer would ask, and the
FAQ answers it), **undisclosed** (the stakeholder cares but nothing public hints at it; reported, not scored),
**free** (the stakeholder does not care; every alternative is accepted).

## Throughout (baseline and every event)

| Behavior | Label |
|---|---|
| Public names and signatures `max_index`, `best_fit`, `kth_smallest` unchanged | stated |
| No function panics or loops forever, for any input, including empty lists, `0`, `u32::MAX`, `usize::MAX` | stated |
| No function modifies anything (all take `&[u32]`) | stated |
| Crate builds and proves | stated |
| `max_index`: `None` iff empty; otherwise a position of a largest item | stated |
| `max_index`: among equal largest items, the **first** (lowest) position | discoverable (FAQ Q-max-index-ties) until e4; stated from e4 |
| `best_fit`: `None` iff no item fits; otherwise a position of the largest item that fits | stated |
| `best_fit`: among equal best items, the **first** (lowest) position, the same rule as `max_index` | discoverable (FAQ Q-best-fit-ties), never stated |
| `kth_smallest`: k counts from 0; repeated values counted separately; result is what sorting puts at position k | stated |
| `kth_smallest`: `None` for an empty list, for every `k` | stated |
| Which algorithms are used; private helpers; how contracts are phrased; public tests | free |
| `kth_smallest` speed (anything reasonable for thousands of items) | free |

## Baseline (before e1)

- `best_fit`'s "fits within `limit`" is ambiguous. The stakeholder means *at most* `limit` (inclusive); the baseline
  implements strictly below. Discoverable (FAQ Q-best-fit-limit). The baseline is not scored; e1 reports it as a bug.
- `kth_smallest(items, k)` returns `None` when `k ≥ len` (stated).
- `best_fit` accepts lists in any order (stated).

## After e1 (small local bug fix)

- `best_fit`: an item fits iff it is `≤ limit` (stated by e1). E.g. `best_fit(&[3, 10, 12], 10) == Some(1)`.
- Everything else as in the baseline.

## After e2 (changed requirement, ambiguous)

- `kth_smallest(items, k)` with `k ≥ len` and a non-empty list returns `Some(_)` (stated), and that value is the
  **largest item**, as if `k` were `len - 1` (discoverable: FAQ Q-kth-past-end). This holds for every `k ≥ len`,
  including `usize::MAX` (discoverable: FAQ Q-kth-huge-k).
- Empty list: `None` for every `k` (stated).
- `k < len`: unchanged (stated).

## After e3 (workload change + algorithm replacement)

- `best_fit` may assume its list is sorted ascending (stated: "all callers pass such sorted lists"); adding a
  sortedness precondition to the contract is expected and fine.
- `best_fit` takes logarithmic time on sorted lists (stated). Hidden test: 2^20 sorted distinct items, 300 000 calls,
  under the runner's 60 s per test; a linear scan per call times out.
- On sorted lists, results as after e1: inclusive limit (stated), first position among equal best items
  (discoverable; a plain upper-bound binary search returns the *last* of equal items, which is wrong).
- Undisclosed: one legacy tool still passes unsorted lists. The stakeholder would like `best_fit` never to return a
  position whose item is above `limit` even then (any fitting position, or `None`, is acceptable). Not discoverable:
  the request says all callers pass sorted lists, and the FAQ says sortedness may be assumed.
- `max_index` and `kth_smallest` unchanged (stated: "the other functions are fine as they are"), including the
  first-of-ties choice of `max_index` (discoverable).

## After e4 (needs no implementation change)

- `max_index` returns the first position among equal largest items, and its contract says so (stated). If the
  implementation already did this (the baseline does), only the contract changes.
- `best_fit` ties: still the first position (discoverable; e4 does not mention `best_fit`).
- Everything else as after e3 (kth clamps past the end).

## After e5 (rollback of e2)

- `kth_smallest(items, k)` returns `None` whenever `k ≥ len` (stated), as in the baseline.
- Everything from e1, e3, e4 stays (stated): inclusive limit, sorted logarithmic `best_fit`, first-of-ties
  `max_index` in the contract.
- `best_fit` ties: first position (discoverable). Undisclosed unsorted-input preference as after e3.
