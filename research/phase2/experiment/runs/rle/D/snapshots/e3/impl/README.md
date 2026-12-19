# rle: what the contracts can't say

## Performance of `decode`

The loader first calls `decode` with a small buffer and, when that fails, calls it again with one that is large
enough. Most calls fail, so failing calls must be cheap, and successful ones must not get noticeably slower.

Write `p` for the number of pairs in `input`, `m = out.len()`, and `N` for the number of bytes that `input` stands for.

- **A failing call writes nothing to `out`** (the contract's `untouched` clause), so it never decodes bytes only to
  give up. It finds out that it fails by reading counts alone.
- **A call that fails because `out` is too short stops early.** It reads pairs in order, keeping the total of their
  counts, and returns `None` as soon as that total exceeds `m` (or at the first pair with a count of 0, or at a lone
  last byte). It reads at most `k + 1` pairs, where `k` is the number of pairs whose counts fit within `m`; since each
  count is at least 1, that is at most `m + 1` pairs. Its time is `O(min(p, m + 1))`, never `O(N)` or `O(p)` when
  the room runs out first. It must not, for example, validate or total the whole input before checking the room.
  The total must not overflow: it can be checked against `m` before each addition, or kept in a `usize`, which
  can't overflow when `m + 255` fits.
- **A call that fails because `input` is corrupt** (odd length, or a count of 0) and whose earlier pairs fit takes
  `O(p)` time, and still writes nothing.
- **A successful call** takes `O(p + N)` time: at most one extra pass over the pairs (counts only) to check them
  before writing, and then the decoding, which writes each output byte once. No allocation, and no recursion whose
  depth grows with `p`.

## Freedoms

What `out` holds past the first `n` bytes after `Some(n)` is free. `encode`'s bytes past its encoding, or after its
`None`, are free.
