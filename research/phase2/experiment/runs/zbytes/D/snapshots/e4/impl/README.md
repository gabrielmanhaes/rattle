# `bytes`: what the contracts can't say

The contracts in `src/lib.rt` say what each function returns. This file says what an implementation also has to do.

## Crate

- The crate stays `#![total]`, depends only on `//examples/zlib/format`, `//examples/zlib/lemmas` and
  `//library/std`, and keeps the public functions' names, signatures and `#[inline(always)]`.
- No new public items, and `specs/Lib.antt` (`Loaded`, `little_endian`) stays as it is.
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
- `match8` compares one 8-byte word; `match16` and `match32` compare 16 or 32 bytes at once (wide loads or SIMD,
  e.g. `u8x32`), not byte by byte.
- `match64` is for long matches at the highest compression levels: it compares 64 bytes in wide blocks (e.g. two
  32-byte SIMD compares, or one 64-byte one), not byte by byte, and is no slower than two calls of `match32`.
- `match_about` is the hottest function at level 6, and most of its calls end within the first few bytes. So it does
  the short case first, cheaply: it loads one 8-byte word at each position (`load64`) and, if they differ, returns
  `equal_bytes` of them (capped at `most`) at once, with no 32-byte (SIMD) load or compare. Only when those first
  8 bytes all match (and `most` asks for more) does it go on in wider blocks (up to 32 bytes) for long matches.
  Starting every call with a whole 32-byte block at each position is not acceptable. The cap at `most` is a single
  `min` at the end (branch-free), not a byte-by-byte loop.
- `match_about` and `extend_match` advance in blocks of up to 32 (or 8) bytes, and stop at the first block that
  differs. Their time grows with the length of the match, not with `most`, and they do not read past the bytes the
  `requires` give them.
- No allocation, no panics, no unbounded loops.
