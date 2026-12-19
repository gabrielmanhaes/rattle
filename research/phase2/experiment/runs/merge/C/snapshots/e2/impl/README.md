# merge: what the contracts can't say

- `merge` and `intersect` never allocate, and are total (no panic, always return), for every `out`, of any length, including
  an empty one.
- `merge` takes time linear in the number of items it writes (`result`), plus a constant: it stops when `out` is
  full, and doesn't walk the rest of `a` or `b`. `is_sorted` takes time linear in `xs.len()`.
- `intersect` takes time linear in `a.len() + b.len()`, plus a constant, and may stop early once `out` is full.
- What `out` holds after `out[result - 1]` is not specified, for either function.
- The signatures are fixed: callers in other crates depend on them.
