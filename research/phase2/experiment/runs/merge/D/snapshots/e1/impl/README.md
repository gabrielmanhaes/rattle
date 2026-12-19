# merge: what the contracts can't say

- `merge` never allocates: it writes only into the caller's `out`.
- `merge` takes time linear in `a.len() + b.len()`, and uses constant stack, whatever the lengths: no recursion
  over the lists.
- `is_sorted` takes time linear in `xs.len()` and constant stack.
