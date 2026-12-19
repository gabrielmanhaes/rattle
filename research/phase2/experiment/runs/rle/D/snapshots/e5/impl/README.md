# rle: what the contracts can't say

## Performance of `decode`

The loader first calls `decode` with a small buffer and, when that fails, calls it again with one that is large
enough. Most calls fail, so failing calls must be cheap, and successful ones must not get noticeably slower.

Write `p` for the number of pairs in `input`, `m = out.len()`, and `N` for the number of bytes that `input` stands for.

- **A failing call writes nothing to `out`** (the contract's `untouched` clause), so it never decodes bytes only to
  give up. It finds out that it fails by reading counts alone.
- **A call that fails because `out` is too short stops early.** It reads pairs in order, keeping the total of their
  counts, and returns `None` as soon as that total exceeds `m`. It reads at most `k + 1` pairs, where `k` is the
  number of pairs before that point (pairs with a count of 0 add nothing and are among them). Its time is
  `O(k + 1)`, never `O(N)`, and not `O(p)` when the room runs out first. It must not, for example, total the whole
  input before checking the room.
  The total must not overflow: it can be checked against `m` before each addition, or kept in a `usize`, which
  can't overflow when `m + 255` fits.
- **A call that fails because `input` is corrupt** (odd length) takes `O(1)` time: it checks the length first,
  and writes nothing.
- **Pairs with a count of 0** (padding) stand for nothing: they cost `O(1)` each and write nothing.
- **A successful call** takes `O(p + N)` time: at most one extra pass over the pairs (counts only) to check them
  before writing, and then the decoding, which writes each output byte once. No allocation, and no recursion whose
  depth grows with `p`.

## Performance of `decoded_len`

`decoded_len` is how the loader sizes its buffer before the one call to `decode`, so it must be much cheaper than
decoding: `O(1)` for an odd length (checked first), otherwise one pass over the counts, `O(p)`, reading nothing but
the counts and writing nothing. No allocation, and no recursion whose depth grows with `p`. Its total must not
overflow: a sum that doesn't fit a `usize` gives `None` (for example by checked addition).

## Freedoms

What `out` holds past the first `n` bytes after `Some(n)` is free. `encode`'s bytes past its encoding, or after its
`None`, are free.
