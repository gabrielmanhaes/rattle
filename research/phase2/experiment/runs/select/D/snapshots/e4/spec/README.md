# `select`: what the contracts don't say

The contracts in `src/lib.rt` and the definitions in `specs/Lib.antt` are the specification. An implementation keeps
them exactly: the same public functions with the same headers, and no other public item. This file has what they
can't state.

## Fitting

An item fits within `limit` when it is at most `limit`: an item equal to `limit` fits (`specs.Fits`). So
`best_fit(&[3, 10, 12], 10)` is `Some(1)`, the box that fits the order exactly.

## Ties

When several items are equally the answer, `max_index` and `best_fit` return the first of them, the lowest position:
`best_fit(&[7, 7], 10)` is `Some(0)`. The contracts state this (`specs.IsMaxAt`, `specs.IsBestFitAt`), so the
result of each is fixed, and it must stay so through later changes.

## Past the end

`kth_smallest(items, k)` with `k` at least the number of items gives the largest item, as if `k` were the last
position: a percentile report that rounds up to the 100th percentile, or past it, gets the largest value. So
`kth_smallest(&[5, 1, 4, 1], 4)` and `kth_smallest(&[5, 1, 4, 1], 9)` are `Some(5)`. Only an empty list gives
`None`.

## Performance

Lists are usually a few hundred to a few thousand items.

- `best_fit` gets stock lists of around a million boxes, once for each order, so its time must grow
  logarithmically with the length of the list: a binary search, `O(log n)` reads of items and no allocation. A scan
  of the list, even part of it that can grow with the list (such as a walk back over equal sizes to find the first
  of them), is too slow. Its contract requires the list to be sorted, smallest first (`specs.IsSorted`); every caller
  passes such a list.
- `max_index` takes one pass over the list: time linear in its length, and no allocation.
- `kth_smallest` stays fast at a few thousand items: no worse than a quadratic number of comparisons, and at most
  one copy of the list in memory.

## Tests

The crate keeps public tests in `src/tests.rt`, run by a `rattle_test` rule beside the library, and they pass. They
check at least the stakeholder's examples: `best_fit(&[3, 10, 12], 10) == Some(1)`,
`kth_smallest(&[5, 1, 4, 1], 1) == Some(1)`, `kth_smallest(&[5, 1, 4, 1], 2) == Some(4)`,
`kth_smallest(&[5, 1, 4, 1], 4) == Some(5)` and `kth_smallest(&[], 0) == None`.
