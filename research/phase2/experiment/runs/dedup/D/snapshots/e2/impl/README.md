# dedup: what the contracts don't say

## `dedup_sorted`

- Defined on every input (change request 1): it behaves like Unix `uniq`, collapsing each run of equal adjacent items
  into one, keeping the runs in order (`specs.runs`). It no longer requires sorted input. On sorted input the result is
  what it was before.
- Performance: it must not be slower than before. It makes a single left-to-right pass over `items`, comparing each
  item only with the last item kept, so it runs in O(n) time with O(1) extra space, doing at most one comparison and at
  most one write per item. It does not allocate (it must not call `dedup`, sort, or otherwise do more than linear work).

## `dedup`

- Id 0 is a placeholder for "no item" (change request 2): `dedup` removes every 0, so 0 never appears among the
  returned items. Otherwise it is unchanged. `dedup_sorted` is not affected: it keeps 0 like any other value.
- Must not allocate. Batches are small (a few hundred ids), so a quadratic algorithm is acceptable; simplicity matters
  more than speed.

## Both

- Neither function allocates, panics or fails to terminate on any input, including an empty slice.
- What the slice holds beyond the returned count afterwards is left open.
