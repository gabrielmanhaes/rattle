# `bytes`: what the contracts don't say

## Target: no vectors

The compressor ships on a target where 32-byte vectors are emulated and slow. The crate must not use `u8x32`, nor
any other `core::simd` vector type: every comparison is done with 64-bit word operations (`load64`, `^`, trailing
zero bits). Smaller loads (`load16`, `load32`) stay as they are.

## Performance

- `equal_bytes` sits in the compressor's inner loop, which calls it on every pair of 8-byte words without first
  checking whether they differ. It must not branch on its arguments, in particular not on whether the words are
  equal: compute the count straight from the words (for example, the trailing zero bits of `a ^ b`, divided by 8,
  which is 8 when the words are equal).
- `match8`, `match16`, `match32` and `match64` compare 8 bytes at a time, one 64-bit word at each position per
  step (1, 2, 4 and 8 steps), and never byte by byte. A step whose words differ ends the match there.
- `match64` is for long matches at the highest compression levels, where most of the time goes; it must be as cheap
  per byte as `match32`.
- `match_about` is the hottest function at level 6, and most of its calls end within the first few bytes. The short
  case must be cheap: compare one 8-byte word at each position first (`load64`, then the count of equal low bytes,
  as `equal_bytes` computes it), and return as soon as that word shows where the match ends. Only a match that runs
  through the whole first word goes on, 64-bit words at a time. Below `most` the result is the exact match length
  (`stops`), and it never exceeds `most` (`few`), so callers no longer clamp it. Words may read past `most` (callers
  leave 32 bytes of room); clamp the count to `most` once, at the end, branch-free (a `min`), not by shortening the
  comparisons near `most`.
