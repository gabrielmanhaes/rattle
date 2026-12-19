# `bytes`: byte loads and match lengths for the compressor

`bytes` is a small Rattle crate from our zlib-compatible compressor (`examples/zlib`). The compressor finds
back-references: for the current position in its window it looks at an earlier candidate position and asks how many
bytes, starting at the two positions, are the same. These helpers answer that question, using wide loads so that
they compare several bytes at a time. The compressor turns the answer into a (length, distance) pair, so the number
these functions report is the length of the match that ends up in the compressed stream.

The baseline crate is Bazel package `build/exp/zbytes/baseline`, `rattle_library(name = "bytes")` (your working copy
may live in another package; build and test it there). It depends on
`//examples/zlib/format` (the `little_endian` byte order), `//examples/zlib/lemmas` and `//library/std`, and it is
`#![total]`: no function may panic or loop forever.

## Public API

All positions are byte offsets into `s`. `length s.now` is the slice's length, `drop a xs` is `xs` without its first
`a` items, and `take n xs` is the first `n` items of `xs`.

```rattle
pub fn load16(s: &[u8], at: usize) -> u16
    requires { at + 2 ≤ length s.now }
    ensures { specs.Loaded 2 result (drop at s.now) }

pub fn load32(s: &[u8], at: usize) -> u32
    requires { at + 4 ≤ length s.now }
    ensures { specs.Loaded 4 result (drop at s.now) }

pub fn load64(s: &[u8], at: usize) -> u64
    requires { at + 8 ≤ length s.now }
    ensures { specs.Loaded 8 result (drop at s.now) }

/// How many of the low bytes are equal.
pub fn equal_bytes(a: u64, b: u64) -> usize
    requires { a ≢ b }
    ensures few { result < 8 }
    ensures equal { take result (specs.little_endian 8 a) ≡ take result (specs.little_endian 8 b) }

/// How many of the next 8 bytes at two positions match.
pub fn match8(s: &[u8], a: usize, b: usize) -> usize
    requires a { a + 8 ≤ length s.now }
    requires b { b + 8 ≤ length s.now }
    ensures few { result ≤ 8 }
    ensures equal { take result (drop a s.now) ≡ take result (drop b s.now) }

/// The same for 16 bytes.
pub fn match16(s: &[u8], a: usize, b: usize) -> usize      // as match8, with 16 for 8

/// The same for 32 bytes.
pub fn match32(s: &[u8], a: usize, b: usize) -> usize      // as match8, with 32 for 8

/// How many bytes at two positions match, if fewer than `most`. Otherwise it may stop at `most`, or a little after.
pub fn match_about(s: &[u8], a: usize, b: usize, most: usize) -> usize
    requires a { a + most + 32 ≤ length s.now }
    requires b { b + most + 32 ≤ length s.now }
    ensures few { result ≤ most + 32 }
    ensures equal { take result (drop a s.now) ≡ take result (drop b s.now) }

/// Extends a match of `len` bytes between two positions as far as it goes, up to `most` bytes.
pub fn extend_match(s: &[u8], a: usize, b: usize, len: usize, most: usize) -> usize
    requires a { a + most ≤ length s.now }
    requires b { b + most ≤ length s.now }
    requires len { len ≤ most }
    requires equal { take len (drop a s.now) ≡ take len (drop b s.now) }
    ensures within { len ≤ result × result ≤ most }
    ensures equal { take result (drop a s.now) ≡ take result (drop b s.now) }
```

`specs.Loaded n v xs` (in `specs/Lib.antt`) says that `v` is the number whose `n` little-endian bytes are the first
`n` bytes of `xs`.

## Requirements

1. The loads read the little-endian number at `at`: `load32(&[1, 2, 3, 4], 0) == 0x04030201`.
2. `equal_bytes` says how many of the low (first, in little-endian order) bytes of two different words are equal.
3. `match8`, `match16` and `match32` say how many of the next 8, 16 or 32 bytes at positions `a` and `b` match.
4. `match_about` says how many bytes at `a` and `b` match, if that is fewer than `most`. If at least `most` bytes
   match, it may stop at `most` or a little after it (it reads in blocks of up to 32 bytes, which is why callers
   leave 32 bytes after `most`).
5. `extend_match` is given `len` bytes that are already known to match, and extends the match as far as it goes,
   up to `most`.
6. Positions may be equal, and the ranges at `a` and `b` may overlap.
7. Callers rely on the preconditions as they are: a change must not ask more of callers unless a change request
   says so. The public functions keep their names and signatures unless a change request says otherwise.
8. The crate builds and proves with `bazel build //build/exp/zbytes/baseline:bytes`, and its public tests pass with
   `bazel test //build/exp/zbytes/baseline:bytes_test`.
