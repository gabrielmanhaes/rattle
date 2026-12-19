# parse: what the contracts don't say

## Performance of `parse_u32` (change request 4)

`parse_u32` is on the request-handling hot path. Besides keeping its contracts, an implementation must:

- Check the range of the value **once per field**, not once per digit. The digit loop must not compare the
  running value against a limit (no `value > u32::MAX / 10`-style test, no `checked_mul`/`checked_add` or
  other overflow check per digit).
- Bound the work up front instead: after skipping the spaces at both ends, a field with more than ten
  bytes left may be rejected with `None` at once (the contract allows it), so at most ten digits are ever
  accumulated. Accumulate them in a type wide enough for any ten-digit number (`u64`), which cannot
  overflow, then compare the result with `u32::MAX` a single time.
- Make a single pass over the bytes of the field (plus the trimming of its two ends), with no allocation
  and no calls that copy the input.
- Stay `#![total]`: no panics, no unbounded loops.

`parse_prefix` keeps its current behaviour and has no performance requirement.
