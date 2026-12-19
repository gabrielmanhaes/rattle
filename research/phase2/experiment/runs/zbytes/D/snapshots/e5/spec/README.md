# `bytes`: what the contracts can't say

The contracts in `src/lib.rt` say what each function returns. This file says what an implementation also has to do.

## Crate

- The crate stays `#![total]`, depends only on `//examples/zlib/format`, `//examples/zlib/lemmas` and
  `//library/std`, and keeps the public functions' names, signatures and `#[inline(always)]`.
- No new public items, and `specs/Lib.antt` (`Loaded`, `little_endian`) stays as it is.
- No vector types (change request 5): the crate ships on a target where 32-byte vectors are emulated and slow. It
  must not use `u8x32` or any other `core::simd` type, mask or trait (no `use core::simd::…` at all), nor any
  vector intrinsic. All wide comparisons are 64-bit word operations: `load64` of each side, `^`, and
  `equal_bytes` (trailing zeros of the XOR).
- The public tests (`bytes_test`) pass: `load32(&[1, 2, 3, 4], 0) == 0x04030201`, and each match function returns the
  length of the common prefix (see below).

## Results

- `equal_bytes(a, b)` is the number of low bytes (first, in little-endian order) that the two words share before the
  first byte that differs. It may be called with any two words; for equal words it is 8.
- `match8`, `match16`, `match32` and `match64` return exactly how many of the next 8, 16, 32 or 64 bytes at `a` and
  `b` agree before the first difference (8, 16, 32 or 64 if none differs).
- `match_about` returns that number capped at `most`: never more than `most` (callers no longer clamp it), and
  exactly `most` when at least `most` bytes agree. Callers still leave 32 readable bytes after `most` (the `requires`
  is unchanged), so it may load whole blocks that run past `most`, but its result stops at `most`.
- `extend_match` returns that number, counted from the start, capped at `most`. It never returns less than `len`.
- Positions may be equal, and the ranges may overlap.

## Performance

These run in the compressor's innermost loop, which now calls `equal_bytes` on every pair of words without first
checking whether they differ, precisely to avoid a mispredicted branch.

- `equal_bytes` is a few instructions with no branch and no loop: count the trailing zero bits of `a ^ b` and divide
  by 8 (an all-zero `a ^ b` gives 64 bits, so 8 bytes). It must not test whether the words are equal.
- The loads are single unaligned loads of 2, 4 or 8 bytes (no byte-by-byte assembly in a loop).
- `match8` compares one 8-byte word; `match16`, `match32` and `match64` compare 2, 4 or 8 such words in turn, and stop
  at the first pair of words that differs (then `equal_bytes` of that pair gives the count within it). Never byte by
  byte, and never with vectors.
- `match64` is for long matches at the highest compression levels: it is no slower than two calls of `match32`.
- `match_about` is the hottest function at level 6, and most of its calls end within the first few bytes. So it does
  the short case first, cheaply: it loads one 8-byte word at each position (`load64`) and, if they differ, returns
  `equal_bytes` of them (capped at `most`) at once. Only when those first 8 bytes all match (and `most` asks for
  more) does it go on, 8-byte word by 8-byte word (it may unroll a few words per step), for long matches. Starting
  every call with a whole 32-byte block at each position is not acceptable. The cap at `most` is a single `min` at
  the end (branch-free), not a byte-by-byte loop.
- `match_about` and `extend_match` advance in 8-byte words (possibly several per loop step), and stop at the first
  word that differs. Their time grows with the length of the match, not with `most`, and they do not read past the
  bytes the `requires` give them.
- No allocation, no panics, no unbounded loops.
