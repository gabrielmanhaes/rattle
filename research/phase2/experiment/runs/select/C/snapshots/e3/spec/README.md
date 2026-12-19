# `select`: what the contracts can't say

## Performance

Lists are usually a few hundred to a few thousand items, except the stock lists passed to `best_fit`, which reach
about a million.

- `best_fit(items, limit)`: on a list sorted smallest first (the only lists callers pass), its time must grow
  logarithmically with the length of the list: O(log n) item reads and comparisons, for example a binary search.
  It must not scan the list, and must not allocate. On an unsorted list it must still return without panicking,
  in O(log n) time too.
- `max_index` and `kth_smallest`: unchanged; they may take time linear (`max_index`) or reasonable for lists of a
  few thousand items (`kth_smallest`).

## Totality

The crate is `#![total]`: no function panics, for any input, including empty lists, `0` and `u32::MAX`.
