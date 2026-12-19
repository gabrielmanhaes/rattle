# merge: what the contracts can't say

- `merge` never allocates, and is total (no panic, always returns), for every `out`, of any length, including
  an empty one.
- `merge` takes time linear in the number of items it writes (`result`), plus a constant: it stops when `out` is
  full, and doesn't walk the rest of `a` or `b`. `is_sorted` takes time linear in `xs.len()`.
- What `out` holds after `out[result - 1]` is not specified.
- The signatures are fixed: callers in other crates depend on them.
