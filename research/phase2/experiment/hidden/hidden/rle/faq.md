# rle: the stakeholder's answers

- Q-out-tail: `encode` and `decode` must not change any byte of `out` after the `n` bytes that they report writing. The rest of the buffer often holds other data of ours.
- Q-encode-none: `encode` should return `None` only when its encoding really doesn't fit in `out`. `2 * input.len()` is just a size that is always enough; a shorter buffer that still has room for the encoding must work (10 equal bytes fit in 2 bytes).
- Q-decode-none: `decode` returns `None` only when the bytes don't fit in `out` (and, from change request 1 on, when the input is malformed).
- Q-empty-input: an empty input is valid. `encode` and `decode` both return `Some(0)` for it, even with an empty `out`.
- Q-max-count: counts go up to 255, the whole range of a byte. Count 0 is never written by `encode`.
- Q-decode-noncanonical: `decode` must accept any well-formed encoding, also ones that `encode` would never write, such as `2,7,3,7` or `1,0,1,0`. Only `encode`'s output has to be canonical.
- Q-check-order: if an input is both malformed and too large for `out`, `decode` returns `None`; we don't care which problem it notices first.
- Q-malformed-definition (change 1): malformed means an odd number of bytes, or any pair (at an even position, counting from 0) whose count is 0. The byte of such a pair doesn't matter.
- Q-run-split (change 2): a run longer than 255 is written as as many pairs of 255 as fit, and then one pair with the remainder: 300 copies of `a` are `255,a,45,a`, and 600 are `255,a,255,a,90,a`. Not two pairs of 150, and not the remainder first. A run of exactly 510 is `255,a,255,a`.
- Q-canonical-definition (change 2): each maximal run of equal bytes is encoded on its own, so neighbouring pairs have different bytes unless the first one has count 255. `1,1,2,1,1` encodes as `2,1,1,2,2,1`.
- Q-encode-change (change 2): if `encode` already behaves this way, it needn't change. We want the guarantee, not new code.
- Q-speed (change 3): we have no exact target. A failing call should cost a small fraction of a successful one (it shouldn't decode the whole run before noticing), and successful calls shouldn't get more than a little slower.
- Q-algorithm (change 3): any algorithm is fine as long as the results stay the same.
- Q-zero-pairs (change 4): zero-count pairs may appear anywhere, with any byte, any number of times, and stand for nothing. They need no room in `out`: `0,7` decodes to nothing, `Some(0)`, even into an empty `out`.
- Q-odd-still-rejected (change 4): yes, an odd number of bytes is still corrupt, with or without zero-count pairs.
- Q-decoded_len-validity (change 5): `decoded_len` rejects exactly what `decode` rejects as malformed, which after change 4 is only an odd length. Zero-count pairs count 0.
- Q-decoded_len-overflow (change 5): a total too big for `usize` can't happen with real blobs; return `None` or anything that doesn't panic.
- Q-decoded_len-buffer (change 5): `decoded_len` doesn't look at any buffer; `decode` succeeds exactly when its `out` has at least that many bytes.
