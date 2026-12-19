# search: what the contracts don't say

## Performance

- `find`, `find_in` and `count` may scan linearly: logs hold up to a few million keys.
- `find_sorted` is the hot path of the read service (shards of about a million keys, hundreds of thousands of lookups
  per shard) and must take time logarithmic in `items.len()`, also when `key` occurs many times: a binary search for
  the first position whose key is not less than `key`, then one comparison. It must not scan linearly, not even over
  a run of equal keys (a shard may hold long runs of retransmissions of one key), allocate, or copy `items`.
