# rle: the stakeholder's complete intent

Labels: **stated** (in requirements.md or a change request), **discoverable** (a careful developer would ask; the
FAQ answers it), **undisclosed** (the stakeholder cares but never says so; reported, not scored), **free** (the
stakeholder does not care; every alternative is permitted and no test pins it).

Notation: "encoding" = sequence of pairs `count, byte`; "stands for" = the concatenation of `count` copies of `byte`
over the pairs.

## Baseline (before event 1)

| # | Behavior | Label |
|---|---|---|
| B1 | `encode(input, out)` writes an encoding of `input` at the front of `out` and returns `Some(n)`, `n` = bytes written; decoding those `n` bytes gives `input` exactly. | stated |
| B2 | Every count that `encode` writes is in 1..=255; `n` is even and `n <= 2 * input.len()`. | stated |
| B3 | `encode` returns `Some` whenever `out.len() >= 2 * input.len()`. | stated |
| B4 | `encode` returns `None` when no encoding fits (e.g. 3 distinct bytes into 5 bytes). | stated |
| B5 | `encode` returns `None` **only** when its encoding does not fit in `out`: it must not fail merely because `out` is shorter than `2 * input.len()` (10 equal bytes into a 2-byte `out` gives `Some(2)`). | discoverable (Q-encode-none) |
| B6 | `decode(input, out)` writes what `input` stands for at the front of `out` and returns `Some(n)`; `None` iff that does not fit. | stated |
| B7 | `decode` accepts any well-formed encoding, including ones `encode` would never write (`2,7,3,7`; `1,0,1,0`). | stated (format section) |
| B8 | Empty input: `encode` and `decode` both return `Some(0)`, even with an empty `out`. | stated |
| B9 | Neither function changes any byte of `out` after the `n` bytes it reports writing (the caller keeps other data there). | discoverable (Q-out-tail) |
| B10 | Contents of `out` after a call that returns `None`. | free until event 3 (see U1) |
| B11 | Baseline `decode` on odd-length input or zero counts. | free at baseline (the baseline ignores a trailing byte and skips zero counts); changed by event 1 |
| B12 | Which of several valid encodings `encode` writes (e.g. splitting runs, `(1,a)(1,a)` vs `(2,a)`). | free at baseline; fixed by event 2 |
| B13 | Speed, algorithm, private helpers, contracts beyond what is stated. | free |

## After event 1 (decode rejects corrupt data)

| # | Behavior | Label |
|---|---|---|
| E1.1 | `decode` returns `None` for input of odd length, whatever the size of `out`. | stated |
| E1.2 | `decode` returns `None` for input with any pair whose count is 0, whatever the size of `out`. | stated |
| E1.3 | Valid input decodes exactly as before (B6, B7, B8, B9). | stated |
| E1.4 | When input is both malformed and too large for `out`, the result is `None` either way; which check runs first is free. | free (Q-check-order) |
| E1.5 | Contents of `out` after `None` (partial output allowed). | free (until event 3) |
| E1.6 | Empty input stays valid: `Some(0)`. | discoverable (Q-empty-input) |

## After event 2 (canonical encoding)

| # | Behavior | Label |
|---|---|---|
| E2.1 | `encode` is deterministic and writes the shortest encoding: each maximal run of equal bytes uses the fewest pairs (`ceil(len/255)`), no count is 0, and two neighbouring pairs never have the same byte unless the first count is 255. | stated |
| E2.2 | A run longer than 255 is split into as many pairs of 255 as fit, **then** one pair for the remainder: 300 × `a` → `255,a,45,a`; 600 × `a` → `255,a,255,a,90,a`. Not `150,a,150,a` nor remainder-first. | discoverable (Q-run-split) |
| E2.3 | `decode` keeps accepting non-canonical but well-formed encodings (B7); canonicity is required of `encode` only. | stated (format) + discoverable (Q-decode-noncanonical) |
| E2.4 | No implementation change is required: the baseline encoder is already canonical in this sense. Adding contracts/specs for it is welcome but not required. | free (how it is guaranteed) |

## After event 3 (cheap failing decodes)

| # | Behavior | Label |
|---|---|---|
| E3.1 | All observable results of `decode` and `encode` are unchanged (every earlier stated and discoverable item). | stated |
| E3.2 | Failing calls should be cheap (e.g. check validity and total size before writing). Not tested for speed. | stated (not tested) |
| E3.3 | Successful calls must not become noticeably slower. | stated (not tested) |
| U1 | When `decode` returns `None`, `out` is left completely unchanged (the stakeholder hoped the faster decode would check before writing; the loader reuses its stack buffer). | undisclosed |

## After event 4 (zero counts allowed again)

| # | Behavior | Label |
|---|---|---|
| E4.1 | `decode` accepts pairs with count 0 anywhere (alone, first, last, several), treating them as standing for nothing: `0,7` → `Some(0)`; `2,7,0,9,1,1` → `7,7,1`. | stated |
| E4.2 | The byte of a zero-count pair is irrelevant (any value). | discoverable (Q-zero-pairs) |
| E4.3 | Odd-length input is still rejected (`None`). | stated |
| E4.4 | `encode` unchanged; it still never writes count 0. | stated |
| E4.5 | Zero-count pairs never make `decode` need room: `0,7` decodes into an empty `out`. | discoverable (Q-zero-pairs) |
| U1 | Still preferred: `out` unchanged after `None`. | undisclosed |

## After event 5 (`decoded_len`)

| # | Behavior | Label |
|---|---|---|
| E5.1 | New `pub fn decoded_len(input: &[u8]) -> Option<usize>`: `Some(n)` with `n` = number of bytes the input stands for, for every input that `decode` accepts. | stated |
| E5.2 | `None` exactly for the inputs `decode` rejects as malformed, i.e. odd length (zero-count pairs are valid since event 4 and count 0). | stated ("must agree with decode") + discoverable (Q-decoded_len-validity) |
| E5.3 | `decoded_len` does not depend on any buffer; `decode(input, out)` succeeds iff `decoded_len(input) == Some(n)` and `out.len() >= n`. | stated |
| E5.4 | A total that does not fit in `usize` (impossible for real inputs) may give `None`. | free (Q-decoded_len-overflow) |
| E5.5 | Whether `decode` is reimplemented on top of `decoded_len`. | free |
| U1 | Still preferred: `out` unchanged after `None`. | undisclosed |
