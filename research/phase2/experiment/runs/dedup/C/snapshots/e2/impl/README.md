# dedup: what the contracts can't say

## Both functions

- No allocation, no panic, always terminates, on any input including an empty slice.
- They only rearrange/overwrite elements of `items`; `items.len()` never changes. Elements at index `n` and
  beyond (`n` = the result) are unspecified.

## `dedup_sorted`

- Defined on any input (no sortedness precondition): it behaves like Unix `uniq`, keeping one item per run of
  equal adjacent items, in order. On sorted input this equals each distinct value once, in increasing order.
- Performance must not regress: one linear pass over `items` — at most `items.len() - 1` comparisons of an item
  with the last kept item, at most one write per kept item, O(1) extra space. No extra pass to check or restore
  sortedness, no searching of the kept prefix.

## `dedup`

- Id 0 is a placeholder ("no item"): `dedup` removes every 0, so 0 never appears in `items[..n]`. Nonzero values
  behave as before. `dedup_sorted` is not affected: it keeps 0 like any other value.
- Batches are small (a few hundred ids); simplicity matters more than speed. Quadratic time (searching the kept
  prefix for each item) is acceptable. No allocation.
