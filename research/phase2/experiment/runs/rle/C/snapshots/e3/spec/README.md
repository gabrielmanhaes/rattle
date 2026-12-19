# rle: what the contracts can't say

## Performance of `decode`

Most calls to `decode` fail. The loader first tries a small buffer on the stack, and only when that fails does it
allocate one that is large enough and call again. A failing call must be cheap, and a successful one must not get
noticeably slower.

- **Check first, then write.** `decode` first makes one pass over `input`, reading only the pairs' counts. That pass
  checks that the input is well formed (even length, no count of 0) and adds up the counts. If the input is malformed,
  or the total is more than `out.len()`, it returns `None` right away. The `untouched` clause requires that a `None`
  leaves `out` unchanged.
- **A failing call costs at most one read of `input`**, at O(1) per pair. It must not write to `out`, and it must not do
  any work per output byte. It may stop at the first pair that makes the total exceed `out.len()`. Stopping there also
  keeps the running total at most `out.len()` + 255, so it can't overflow.
- **A successful call** costs no more than before plus that one pass over `input`. That pass is small next to writing
  the output, since each pair stands for 1 to 255 output bytes. Write each pair's run as a block (for example, a slice
  `fill`), not one checked byte at a time. Once the check has passed, the writing pass needs no "out of room" checks.
- No allocation, and stack use that doesn't depend on the input.
