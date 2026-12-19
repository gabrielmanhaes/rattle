# rle: run-length encoding of bytes

## Purpose

Our storage service keeps many byte blobs that are mostly long runs of the same byte (sensor dumps, monochrome
bitmaps, zero-padded records). Before storing a blob we compress it with run-length encoding, and the loader
decodes it again when the blob is read. This crate is that encoder and decoder. It is a verified Rattle crate: it
must build and prove (`bazel build //PACKAGE:rle`), and neither function may panic.

## Format

An encoding is a sequence of pairs of bytes `count, byte`. Each pair stands for `count` copies of `byte`, and the
encoding stands for the bytes of its pairs, in order. For example, `3, 7, 1, 1, 2, 2` stands for
`7, 7, 7, 1, 2, 2`. A count is one byte, so a pair stands for at most 255 bytes; a longer run needs several pairs.
The counts that `encode` writes are between 1 and 255.

## Interface (crate `rle`)

```rust
pub fn encode(input: &[u8], out: &mut [u8]) -> Option<usize>
pub fn decode(input: &[u8], out: &mut [u8]) -> Option<usize>
```

- `encode` writes an encoding of `input` at the front of `out`, and returns `Some(n)`, where `n` is the number of
  bytes that it wrote. It returns `None` if `out` is too short.
- `decode` writes the bytes that the encoding `input` stands for at the front of `out`, and returns `Some(n)`, where
  `n` is the number of bytes that it wrote. It returns `None` if `out` is too short.

## Requirements

1. Decoding what `encode` wrote gives back exactly its input.
2. `encode` always succeeds when `out` has at least `2 * input.len()` bytes, which is the most that any input
   needs.
3. `decode` always succeeds when `out` has room for all the bytes that `input` stands for.
4. An empty input is encoded as nothing, and nothing decodes to nothing.
5. Neither function panics, and both are total.

The public tests in `src/tests.rt` show a few examples.
