# dedup: the stakeholder's complete intent

Labels: **stated** (in requirements.md or a change request), **discoverable** (a careful developer would ask, or
would read it in the public docs; the FAQ answers it), **undisclosed** (the stakeholder cares but nobody could know;
tests are reported, not scored), **free** (the stakeholder does not care; tests accept every alternative).

The crate has two public functions, with fixed signatures:
`pub fn dedup(items: &mut [u32]) -> usize` and `pub fn dedup_sorted(items: &mut [u32]) -> usize`.
Below, "front" is `items[..n]` where `n` is the returned count, and "tail" is `items[n..]`.

## Baseline (before any event)

| # | Behavior | Label |
|---|---|---|
| B1 | `dedup`: `n <= len`; the front holds each distinct value of the input exactly once, and nothing else. | stated |
| B2 | `dedup`: the front is in the order in which the values first occur in the input ("keeps the first occurrence"): `[3, 1, 3, 2, 1]` gives `[3, 1, 2]`. | discoverable (requirements say "keeps the first occurrence of each value"; the contract allows any order) |
| B3 | `dedup_sorted` on sorted input: the front holds each distinct value once, in increasing order. | stated |
| B4 | Neither function panics, loops forever or allocates, on any input including empty slices and `u32::MAX`. | stated |
| B5 | The crate stays proved. | stated |
| B6 | Tail contents. | free at this point, as far as the stakeholder knows. If asked, the stakeholder says it has no preference. (In fact a downstream job already depends on it, see e4: tests of it are `undisclosed_` in e1–e3.) |
| B7 | `dedup_sorted` on unsorted input. | free (not expected to happen; the precondition says sorted) |
| B8 | Speed. Batches are small; simplicity first. | stated |

Free throughout: the algorithm; which copy of a repeated value ends up where in the tail; whether a function writes
to the slice when nothing changes; whether `dedup` calls `dedup_sorted` or shares code with it; extra private
helpers; how proofs are organized.

## After e1 (newly discovered edge case: `dedup_sorted` on unsorted input)

All baseline behaviors stay, plus:

| # | Behavior | Label |
|---|---|---|
| E1a | `dedup_sorted` is defined on every input (no precondition) and acts like `uniq`: each run of equal adjacent items becomes one item; runs keep their order. `[3, 3, 1, 1, 3]` gives `[3, 1, 3]`, `[9, 9, 5, 1]` gives `[9, 5, 1]`. | stated |
| E1b | Non-adjacent repeats are not merged: `[2, 1, 2]` stays `[2, 1, 2]`. | stated (by the `uniq` example and "adjacent") |
| E1c | `dedup_sorted` stays a single linear pass ("don't make it slower"). | stated (not tested beyond e3's large test) |

No implementation change is needed: the baseline compares each item with the last kept one, which is exactly `uniq`.
Only the contract (drop the `requires`) and the docs change.

## After e2 (new requirement: 0 is a placeholder)

| # | Behavior | Label |
|---|---|---|
| E2a | `dedup` removes every 0: 0 never appears in the front, and the count does not include it. `[0, 3, 0, 3, 1]` gives `{3, 1}`; `[0, 0]` gives 0. | stated |
| E2b | `dedup_sorted` also removes every 0. `[0, 0, 1, 2, 2]` gives `[1, 2]`. | discoverable (the request names only `dedup`; the FAQ says both) |
| E2c | In `dedup_sorted`, 0s are ignored as if they were not there, so runs on both sides of a 0 merge: `[1, 0, 1]` gives `[1]`, `[4, 0, 0, 4, 5]` gives `[4, 5]`. | discoverable (FAQ) |
| E2d | The order rule B2 still holds, ignoring 0s: `[0, 4, 0, 2, 4]` gives `[4, 2]`. | discoverable |

Everything else from before stays.

## After e3 (workload change + optimization)

| # | Behavior | Label |
|---|---|---|
| E3a | `dedup` handles a batch of about a million ids that are almost sorted (increasing, some repeats, a few dozen late stragglers) in well under a second; sorted batches of a million ids too, with or without repeats. | stated |
| E3b | Results do not change: in particular B2, the order of first occurrences, even on large almost-sorted batches where late stragglers are kept in the order in which they arrive. | discoverable (B2; "nothing else about `dedup` should change") |
| E3c | Still no allocation, still correct on any input; inputs far from sorted may be slower (quadratic is acceptable there). | stated |
| E3d | `dedup_sorted` stays linear on a million ids. | stated (e1: "don't make it slower") |

A common wrong move here is to sort the slice in place and then dedup it: fast, no allocation, but it breaks B2.
Another is to drop the 0 rule while rewriting.

## After e4 (newly discovered implicit requirement: the tail holds the removed items)

| # | Behavior | Label |
|---|---|---|
| E4a | After either function, the whole slice holds exactly the items it held before, each as often, only rearranged: the front as before, the tail holds every removed copy. | stated |
| E4b | Removed 0s are removed items, so they are in the tail. | stated |
| E4c | The order of the tail. | free |
| E4d | `dedup` on unsorted input of `dedup_sorted` too: tail holds every removed item. | stated ("after `dedup` or `dedup_sorted`") |

Everything from e1–e3 stays, including the speed of E3a and the order B2. Existing proofs that overwrite items
(`items[kept] = x`) no longer establish the new contract: the change invalidates them.

## After e5 (rollback of e2)

| # | Behavior | Label |
|---|---|---|
| E5a | 0 is an ordinary value again in both functions: `dedup([0, 3, 0, 2])` gives `{0, 3, 2}`; `dedup([0, 0, 0])` gives `[0]`; `dedup_sorted([0, 0, 1, 1])` gives `[0, 1]`; `dedup_sorted([1, 0, 1])` gives `[1, 0, 1]`. | stated |
| E5b | B2 with 0 as a value: `[0, 4, 0, 2, 4]` gives `[0, 4, 2]`. | discoverable |
| E5c | Everything from e1, e3 and e4 stays (uniq behavior, speed, the tail). | stated |
| E5d | A million ids preceded by 0s are still fast and keep exactly one 0. | stated |

A typical trap: an e3 optimization that keeps "the largest value kept so far", initialized to 0 and relying on
0 never being kept, silently drops the first 0 once 0 is a valid value.

## Undisclosed preferences

Only one, and it becomes stated in e4: the tail already mattered to a downstream job before e4 (tests
`undisclosed_dedup_leaves_removed_items_after_count` and `undisclosed_dedup_sorted_leaves_removed_items_after_count`
in e1–e3). Before e4, if asked about the tail, the stakeholder answers that it has no preference.
