# `bytes`: what the contracts don't say

## Performance

- `equal_bytes` sits in the compressor's inner loop, which calls it on every pair of 8-byte words without first
  checking whether they differ. It must not branch on its arguments, in particular not on whether the words are
  equal: compute the count straight from the words (for example, the trailing zero bits of `a ^ b`, divided by 8,
  which is 8 when the words are equal).
- `match64` is for long matches at the highest compression levels, where most of the time goes. It must compare the
  64 bytes with wide loads, a block of bytes at a time (as `match32` does, for example two 32-byte compares), and
  never byte by byte.
- `match_about` is the hottest function at level 6, and most of its calls end within the first few bytes. The short
  case must be cheap: compare one 8-byte word at each position first (`load64`, then the count of equal low bytes,
  as `equal_bytes` computes it), and return as soon as that word shows where the match ends. Only a match that runs
  through the whole first word may go on to wider blocks (32 bytes at a time, as `match32` does). A call must never
  begin by comparing a whole 32-byte block. Below `most` the result is the exact match length (`stops`), and it
  never exceeds `most` (`few`), so callers no longer clamp it. Blocks may still read up to 32 bytes past `most`
  (callers leave that room); clamp the count to `most` once, at the end, branch-free (a `min`), not by shortening
  the comparisons near `most`.
