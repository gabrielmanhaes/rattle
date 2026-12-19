# search: what the contracts can't say

- Every function is total (`#![total]`): it never panics and always returns.
- Logs hold up to a few million keys. A single linear scan is expected: `find` and `find_in` stop at the first
  match; `count` makes one pass. No allocation is needed or expected.
- `find` and `find_in` report the earliest occurrence (of the whole log, or of the window): later occurrences are
  retransmissions, and consumers fetch the record body at the reported position.
- Examples for the public tests: `find(&[4, 2, 4, 2], 2) == Some(1)` and `find_in(&[4, 2, 4, 2], 2, 0, 4) == Some(1)`
  (position 3 is a retransmission); `find_in(&[4, 7, 9, 7], 7, 2, 4) == Some(3)`.
