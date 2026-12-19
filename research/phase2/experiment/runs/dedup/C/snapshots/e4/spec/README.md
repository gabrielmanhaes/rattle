# dedup: what the contracts can't say

## Both functions

- No allocation, no panic, always terminates, on any input including an empty slice.
- They only rearrange `items` (contract `rearranged`: `items.new` is a permutation of `items.old`). So with `n`
  the result, `items[n..]` holds exactly the removed items: every removed copy, including 0 placeholders for
  `dedup`, in unspecified order. A release job reads and releases `items[n..]`. Elements must be moved by swapping
  (never overwritten).

## `dedup_sorted`

- Defined on any input (no sortedness precondition): it behaves like Unix `uniq`, keeping one item per run of
  equal adjacent items, in order. On sorted input this equals each distinct value once, in increasing order.
- Performance must not regress: one linear pass over `items` — at most `items.len() - 1` comparisons of an item
  with the last kept item, at most one swap per kept item, O(1) extra space. No extra pass to check or restore
  sortedness, no searching of the kept prefix.

## `dedup`

- Id 0 is a placeholder ("no item"): `dedup` removes every 0, so 0 never appears in `items[..n]`. Nonzero values
  behave as before. `dedup_sorted` is not affected: it keeps 0 like any other value.
- The order of `items[..n]` is unspecified (the contract is a permutation of the distinct nonzero values); e.g.
  `items[..n]` may come out sorted.
- Performance: batches are up to a few million ids, usually almost sorted (mostly increasing, some repeats, a few
  late out-of-order stragglers that may belong far earlier). Requirements:
  - A batch of 1,000,000 almost-sorted ids must take well under a second (target: under ~200 ms).
  - Worst case O(n log n) comparisons and moves on every input, n = `items.len()`: never quadratic, including on
    sorted, reverse-sorted, all-equal, all-zero and adversarial input. E.g. in-place heapsort, or an introsort
    that falls back to heapsort, followed by one linear pass that swaps the kept items to the front (zeros sort first and are skipped). Searching the kept
    prefix for each item, insertion sort, and quicksort without a worst-case fallback are not acceptable.
  - No allocation: O(1) extra space besides the call stack, and call-stack depth at most O(log n).
