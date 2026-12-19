# merge: what the contracts can't say

- `merge` and `intersect` never allocate, and are total (no panic, always return), for every `out`, of any length, including
  an empty one.
- `merge` takes time linear in the number of items it writes (`result`), plus a constant: it stops when `out` is
  full, and doesn't walk the rest of `a` or `b`. `is_sorted` takes time linear in `xs.len()`.
- `intersect` takes time linear in `a.len() + b.len()`, plus a constant, and may stop early once `out` is full.
- What `out` holds after `out[result - 1]` is not specified, for either function.
- Callers tell that `merge` cut its output short only by `result < a.len() + b.len()`; there is no other signal.
  That is why `merge` keeps every item, both copies of an item that both lists have, and never deduplicates.
- "Sorted" (`specs/Order.antt`, shared by the team, adopted as given) means strictly increasing. `is_sorted`
  checks exactly that, and the inputs of both functions and the output of `intersect` are in that order. The
  output of `merge` is only non-decreasing (`NonDecreasing` in `specs/Lib.antt`).
- The signatures are fixed: callers in other crates depend on them.
