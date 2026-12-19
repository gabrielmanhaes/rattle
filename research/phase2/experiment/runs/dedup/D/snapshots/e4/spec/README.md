# dedup: what the contracts don't say

## `dedup_sorted`

- Defined on every input (change request 1): it behaves like Unix `uniq`, collapsing each run of equal adjacent items
  into one, keeping the runs in order (`specs.runs`). It no longer requires sorted input. On sorted input the result is
  what it was before.
- Performance: it must not be slower than before. It makes a single left-to-right pass over `items`, comparing each
  item only with the last item kept, so it runs in O(n) time with O(1) extra space, doing at most one comparison and at
  most one swap per item (swaps rather than overwrites, since change request 4 requires the removed items to stay in
  the slice). It does not allocate (it must not call `dedup`, sort, or otherwise do more than linear work).

## `dedup`

- Id 0 is a placeholder for "no item" (change request 2): `dedup` removes every 0, so 0 never appears among the
  returned items. Otherwise it is unchanged. `dedup_sorted` is not affected: it keeps 0 like any other value.
- Performance (change request 3, replaces the old "batches are small, quadratic is fine"): batches are now up to a few
  million ids, usually almost sorted (mostly increasing, some repeats, a few late out-of-order stragglers).
  - A batch of one million almost-sorted ids must be handled in well under a second (optimized build, ordinary
    x86-64 machine). Quadratic time on such input (e.g. comparing each item with every kept item) is not acceptable.
  - Any input must still work; inputs far from sorted may be slower, but the time must stay O(n log n) in the worst
    case, so that a few million ids in any order still finish in seconds, not minutes.
  - Still no allocation: O(1) extra memory besides `items` itself, and stack depth at most O(log n) (no recursion
    whose depth grows linearly with n).
  - The contract leaves the order of `items[..n]` open (`Perm`), so reordering `items` in place, e.g. sorting it
    and then collapsing runs, is allowed. Nothing about the result changes.

## Both

- Neither function allocates, panics or fails to terminate on any input, including an empty slice.
- Change request 4: the release job reads `items[n..]` as the removed ids and releases each. So afterwards the slice
  holds exactly the ids it held before, only rearranged (`Perm items.new items.old`): `items[..n]` is as before, and
  `items[n..]` is every removed copy, including 0 placeholders for `dedup`, in any order. The order of `items[n..]`
  is left open.
