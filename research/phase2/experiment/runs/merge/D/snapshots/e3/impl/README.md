# merge: what the contracts can't say

- `merge` and `intersect` never allocate: they write only into the caller's `out`.
- `merge` and `intersect` take time linear in `a.len() + b.len()`, and use constant stack, whatever the lengths: no
  recursion over the lists.
- `is_sorted` takes time linear in `xs.len()` and constant stack.
