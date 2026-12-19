# search: what the contracts can't say

- Sizes: logs hold up to a few million keys. Each function may take time linear in the length of `items`
  (for `find_in`, linear in the window is fine too), and constant extra memory: no allocation proportional to the log.
- `find` and `find_in` report the earliest matching position (in the window, for `find_in`): the earliest record for a
  key is the one that counts, later ones are retransmissions. Their contracts fix the result, so `find_in(items, key, 0,
  items.len())` always equals `find(items, key)`.
- `find_in` has no precondition: any `start` and `end` are valid. Positions past the end of `items` are simply not
  in the window, and `start >= end` gives an empty window (`None`).
- Every function is total: it never panics and always returns, on any input.
