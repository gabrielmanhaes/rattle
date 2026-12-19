# search: what the contracts can't say

- `find_sorted` is the hot path of the read service: sorted shards hold about a million keys, with hundreds of
  thousands of lookups per shard. It must take time logarithmic in the length of `items`: O(log n) reads of items
  and comparisons (a binary search for the first position whose key is at least `key`), never a linear scan, and
  constant extra memory, with no allocation. Its result is the same as `find`'s on a sorted log: the earliest match.
  Callers guarantee the ascending order (its `requires`); duplicates may occur.
- Sizes: logs hold up to a few million keys. `find`, `find_in` and `count` may take time linear in the length of `items`
  (for `find_in`, linear in the window is fine too), and constant extra memory: no allocation proportional to the log.
- `find` and `find_in` report the earliest matching position (in the window, for `find_in`): the earliest record for a
  key is the one that counts, later ones are retransmissions. Their contracts fix the result, so `find_in(items, key, 0,
  items.len())` always equals `find(items, key)`.
- `find_in` has no precondition: any `start` and `end` are valid. Positions past the end of `items` are simply not
  in the window, and `start >= end` gives an empty window (`None`).
- Every function is total: it never panics and always returns, on any input.
- Deleted slots: the retention job overwrites a deleted record's key with `u32::MAX` (`specs.deleted`) and doesn't
  shrink the log. No real record has that key. `find`, `find_in` and `find_sorted` return `None` for `u32::MAX`,
  whatever the log holds, and work as before for every other key, also in logs with deleted slots (in a sorted log
  they are at the end). `count` is unchanged: it counts positions holding the key, deleted markers included.
