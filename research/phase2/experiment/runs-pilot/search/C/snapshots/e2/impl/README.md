# search: specification notes

What the contracts in `src/lib.rt` can't say:

- Every function is total (`#![total]`): it never panics and always returns.
- Logs hold up to a few million keys. A single linear scan (O(n) time, O(1) extra memory, no allocation)
  is expected for `find`, `find_in` and `count`; `find_in` scans only its window `start..end`.
- `find` and `find_in` report the earliest matching position (in `find_in`, the earliest at or after
  `start`): later occurrences of a key are retransmissions, and consumers fetch the record at the
  reported position. Examples: on `[4, 2, 4, 2]`, `find(.., 2) == Some(1)`, `find_in(.., 2, 0, 4) == Some(1)`,
  `find_in(.., 2, 2, 4) == Some(3)`.
- `find_in` has no precondition: any `start`/`end` is accepted. The window is clamped to the log
  (`find_in(&[4, 7, 9], 9, 1, 10) == Some(2)`), and `start >= end` or `start >= items.len()` gives `None`.
  It must not panic or index out of bounds for such windows.
