# parse: reading decimal numbers from protocol fields

## Purpose

Our line-based request protocol carries unsigned numbers as ASCII text: header fields such as
`Content-Length: 1234` or `Retry-After: 120`, and numbers at the start of tokens such as the ranges
`0-499` and `500-999` in a `Range` header. The framing code splits lines and fields; this crate turns the
bytes of a field (or the start of a token) into a number. It must never misread a number: a request whose
length field is read wrongly desynchronises the connection.

The crate is `parse` (Bazel package `build/exp/parse/baseline`, rule `//build/exp/parse/baseline:parse`).
It is a proved Rattle crate: it must keep building and proving with `bazel build`, and its public tests must pass.

## Public API (exact signatures)

```rattle
pub fn parse_u32(text: &[u8]) -> Option<u32>
pub fn parse_prefix(text: &[u8], used: &mut [usize]) -> Option<u32>
```

`parse_prefix` is always called with a one-element `used` buffer (its contract requires `length used.old ≡ 1`).

## Requirements

1. `parse_u32(text)` reads a whole field. The field is a number written in the ASCII digits `0`–`9`, most
   significant digit first. If it is one, the result is `Some(value)`.
2. Leading zeros are allowed and do not change the value: `007` is 7, `0` is 0.
3. Every value of a `u32` must be readable, from `0` to `4294967295`.
4. Only digits make up a number: no sign (`+` or `-`), no spaces, no digit separators (`_`, `,`), no letters,
   no other bytes. A field that contains anything else is rejected with `None`.
5. `parse_prefix(text, used)` reads the number that the digits at the start of `text` spell, as many digits as
   there are, and stops at the first byte that is not a digit (or at the end of `text`). It returns
   `Some(value)` and sets `used[0]` to the number of digits it read, so the caller can continue after them.
   For example `parse_prefix(b"500-999", used)` gives `Some(500)` and `used[0] == 3`.
6. `parse_prefix` returns `None` when `text` does not start with a digit.
7. Both functions are total: they never panic and always return.
