# search: looking up keys in a record log

## Purpose

Our ingest service keeps, for each shard, a log of record keys: a list of `u32` keys in the order the records
arrived. The list is not sorted, and a key may occur more than once, because producers retransmit records they think
were lost. When a key occurs more than once, the earliest record for it is the one that counts; later ones are
retransmissions and are ignored by downstream consumers, which use the position a lookup reports to fetch the record
body from the shard.

The `search` crate answers lookups on such a log. It must be a verified Rattle crate (it builds and proves with
`bazel build`), and every function is total: it never panics and always returns.

## Public API

```rattle
/// A position of `key` in `items`, or `None` if `key` doesn't occur.
pub fn find(items: &[u32], key: u32) -> Option<usize>

/// A position of `key` in the window `start..end` of `items`, or `None` if it doesn't occur there.
pub fn find_in(items: &[u32], key: u32, start: usize, end: usize) -> Option<usize>

/// How many times `key` occurs in `items`.
pub fn count(items: &[u32], key: u32) -> usize
```

## Requirements

1. `find(items, key)` returns `Some(i)` only if `items[i] == key`, and returns `None` only if `key` does not occur in
   `items`. For example `find(&[4, 7, 9], 7) == Some(1)` and `find(&[4, 7, 9], 5) == None`.
2. `find_in(items, key, start, end)` looks only at positions `start..end` (start included, end excluded). It returns
   `Some(i)` only if `start <= i < end` and `items[i] == key`, and `None` only if `key` does not occur at any of those
   positions. Callers pass a window with `start <= end <= items.len()`; this is the function's precondition. For
   example `find_in(&[4, 7, 9, 7], 9, 1, 3) == Some(2)` and `find_in(&[4, 7, 9, 7], 4, 1, 3) == None`.
3. `count(items, key)` returns the number of positions `i` with `items[i] == key`. For example
   `count(&[4, 7, 9, 7], 7) == 2`.
4. An empty list contains no key.
5. Logs hold up to a few million keys; a linear scan is acceptable for these functions.

The crate's contracts state requirements 1–4; the public tests in `src/tests.rt` show the examples.
