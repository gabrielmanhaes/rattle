# merge: what the contracts can't say

- `merge` and `intersect` never allocate, and are total (no panic, always return), for every `out`, of any length, including
  an empty one.
- `merge` takes time linear in the number of items it writes (`result`), plus a constant: it stops when `out` is
  full, and doesn't walk the rest of `a` or `b`. `is_sorted` takes time linear in `xs.len()`.
- `intersect` must be fast when one list is much shorter than the other (typical: tens of ids against
  millions). With `s` the length of the shorter list and `l` that of the longer, whichever of `a` and `b` that is,
  it takes time O(s · log(l / s + 2)), plus a constant: so O(s · log l), and never worse than O(s + l). It must not
  walk the long list item by item; e.g. search ahead in it (galloping/exponential search, then binary search)
  for each item of the short one. For lists of similar length it must stay about as fast as a plain linear walk
  of both (within a small constant factor). It may stop early once `out` is full.
- What `out` holds after `out[result - 1]` is not specified, for either function.
- Callers tell that `merge` cut its output short only by `result < a.len() + b.len()`; there is no other signal.
  That is why `merge` keeps every copy of every item of both lists, and never deduplicates.
- "Sorted" (`specs/Order.antt`, shared by the team, adopted as given) means each item is at most every later one,
  so ids may repeat. `is_sorted` checks exactly that; the inputs and outputs of both functions are in that order.
- Ids may repeat, so `intersect` writes an id that `a` has m times and `b` has n times exactly min(m, n) times
  on every path, including the fast search of a long list (`specs.Common`): after a match it must consume one
  copy from each list, not skip past all copies.
- The signatures are fixed: callers in other crates depend on them.
