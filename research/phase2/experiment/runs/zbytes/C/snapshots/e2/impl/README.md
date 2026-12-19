# `bytes`: what the contracts don't say

## Performance

- `equal_bytes` sits in the compressor's inner loop, which calls it on every pair of 8-byte words without first
  checking whether they differ. It must not branch on its arguments, in particular not on whether the words are
  equal: compute the count straight from the words (for example, the trailing zero bits of `a ^ b`, divided by 8,
  which is 8 when the words are equal).
- `match64` is for long matches at the highest compression levels, where most of the time goes. It must compare the
  64 bytes with wide loads, a block of bytes at a time (as `match32` does, for example two 32-byte compares), and
  never byte by byte.
