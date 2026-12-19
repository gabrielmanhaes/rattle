# parse: what the contracts can't say

The contracts in `src/lib.rt` fix the results. They don't say how fast an implementation runs. This file does.

## Performance of `parse_u32` (change request 4)

`parse_u32` takes about 5% of request-handling time, so it must be fast. Its results must stay exactly what the
contract allows. Within that:

- **The range is checked once per field, not once per digit.** The loop that reads digits must not compare the
  running value against a limit (such as `u32::MAX`, `429496729` or `4294967296`) on every digit. It also must not
  use checked or overflowing arithmetic on every digit. A field the implementation reads has at most ten digits
  (see below), so a ten-digit value fits in a `u64`. Read the digits into a `u64` without any check, then compare
  the result with `4294967295` once, after the last digit.
- **Fields of more than ten digits may be rejected up front.** The contract lets `parse_u32` return `None` for a
  field written with more than ten digits (leading zeros included). An implementation should do that by looking at
  the field's length before reading any digit. That way the digit loop never runs more than ten times.
- **One pass, no allocation.** Skip the leading spaces with an index and the trailing spaces with an end index,
  without copying the field. Then make a single pass over at most ten bytes that checks each byte is a digit and
  accumulates its value. The function must not allocate.
- Time is linear in the number of leading and trailing spaces, plus at most ten digit steps.

## `parse_prefix`

`parse_prefix` has no speed requirement beyond being linear in the digits it reads.
