# zbytes (crate `bytes`): the stakeholder's complete intent

Notation: for a slice `s` and positions `a`, `b`, `L(a, b)` is the length of the common prefix of the bytes from `a`
and from `b` (the number of bytes before the first position `i` with `s[a + i] != s[b + i]`, or before the end of the
slice). Labels: **stated** (in requirements.md or a change request), **discoverable** (follows from the doc comments
and requirements wording, or a careful developer would ask; answered in faq.md), **undisclosed** (not inferable),
**free** (the stakeholder does not care; every alternative is accepted).

Why the stakeholder cares: the compressor turns these results into match lengths. Reporting fewer matching bytes
than there are never corrupts the output (every reported match is real, which the contracts guarantee), but it makes
compression worse; that is what the stakeholder means by a wrong answer here. The contracts as first written only
say "the result is a real match and is at most the bound", not "the whole match".

## Baseline (before event 1)

| # | Behavior | Label | Tests |
|---|---|---|---|
| B1 | `load16/32/64(s, at)` return the little-endian number at `at`. | stated (contract) | `stated_loads_little_endian` |
| B2 | `equal_bytes(x, y)`, `x ≠ y`: result < 8 and the low `result` bytes are equal. | stated (contract) | `stated_equal_bytes_prefix` |
| B3 | `equal_bytes(x, y)`, `x ≠ y`: result is *exactly* the number of equal low bytes (index of the lowest differing byte). | discoverable ("How many of the low bytes are equal") | `ambiguity_equal_bytes_exact` |
| B4 | `matchN(s, a, b)` (N = 8, 16, 32): result ≤ N and the first `result` bytes agree. | stated (contract) | `stated_matchN_prefix` |
| B5 | `matchN(s, a, b)` = `min(L(a, b), N)` exactly. | discoverable ("How many of the next N bytes ... match"; FAQ) | `ambiguity_matchN_exact`, `ambiguity_same_position_and_runs` |
| B6 | `match_about(s, a, b, most)`: result ≤ most + 32 and the first `result` bytes agree. | stated (contract) | `stated_match_about_prefix` |
| B7 | `match_about`: if `L < most` the result is exactly `L`. | discoverable (doc: "How many bytes ... match, if fewer than `most`") | `ambiguity_match_about_short_exact`, `ambiguity_match_about_fast_path_boundaries` |
| B8 | `match_about`: if `L ≥ most` the result is at least `most` (and, by B6, at most `min(L, most + 32)`). | discoverable (doc: "Otherwise it may stop at `most`, or a little after") | `ambiguity_match_about_long_reaches_most`, `ambiguity_match_about_fast_path_boundaries` |
| B9 | Which value in `[most, min(L, most + 32)]` `match_about` returns when `L ≥ most`. | free (until event 4) | tests accept all of them |
| B10 | `extend_match(s, a, b, len, most)`: `len ≤ result ≤ most` and the first `result` bytes agree. | stated (contract) | `stated_extend_match_prefix` |
| B11 | `extend_match` returns exactly `min(L(a, b), most)`, also right at the end of the slice. | discoverable (doc: "as far as it goes, up to `most`") | `ambiguity_extend_match_maximal`, `ambiguity_same_position_and_runs` |
| B12 | `a == b` and overlapping ranges (e.g. `b = a + 1` in a run) work like any other positions. | stated (requirement 6) | `ambiguity_same_position_and_runs` (exact values there, hence ambiguity) |
| B13 | Preconditions are not strengthened; signatures and names stay; the crate stays `#![total]` and proved. | stated | (compile/link of the acceptance crate; build) |
| B14 | How the functions compute (SIMD or words, loop shapes, what they read within their preconditions). | free | — |
| B15 | Word-at-a-time speed: byte-by-byte loops in match8..match64 would be correct but slower than wanted. | discoverable (FAQ), not tested | — |

There are no undisclosed preferences in this family: everything the tests check is either stated or follows from
the doc comments, and no `undisclosed_` tests exist.

## After event 1 (`equal_bytes` on equal words)

All of the baseline, plus:

| # | Behavior | Label | Tests |
|---|---|---|---|
| E1a | `equal_bytes(x, x) == 8` for every `x`; `equal_bytes` has no precondition. | stated (e1.md) | `new_equal_bytes_same_word_is_eight` (later `regression_`) |
| E1b | For `x ≠ y`, `equal_bytes` is unchanged: exactly the number of equal low bytes, < 8. | discoverable (FAQ) | `ambiguity_equal_bytes_exact`, the second half of E1a's test |
| E1c | Whether the contract states E1a (it should: callers are proved). | discoverable; not testable | — |

## After event 2 (`match64`)

All of the above, plus:

| # | Behavior | Label | Tests |
|---|---|---|---|
| E2a | `pub fn match64(s: &[u8], a: usize, b: usize) -> usize`, requiring at most 64 bytes after each position; result ≤ 64 and a real match. | stated (e2.md: "the same as match32") | `new_match64_prefix` (later `regression_`) |
| E2b | `match64` = `min(L(a, b), 64)` exactly. | discoverable (as B5) | `ambiguity_match64_exact`, `ambiguity_match64_runs` |
| E2c | How `match64` is built (two `match32`, four `match16`, vectors...). | free | — |

## After event 3 (cheaper short `match_about`)

Behavior is unchanged: B6–B9 must still hold. The point of the event is the implementation. Free: the strategy
(word check first, `match8`/`match16` first, a smaller first block...), and the overshoot past `most` (still within
32). Not acceptable: anything that returns less than B7/B8 require, e.g. returning after a short first block without
finishing the count; asking callers for more than 32 bytes of slack. Performance itself is not tested.

## After event 4 (`match_about` never past `most`)

| # | Behavior | Label | Tests |
|---|---|---|---|
| E4a | `match_about` result ≤ `most` (B9's freedom is gone). | stated (e4.md) | `new_match_about_never_past_most` (later `regression_`) |
| E4b | `match_about` = `min(L(a, b), most)` exactly: if `L ≥ most` it returns exactly `most`. | discoverable (E4a with B8; FAQ) | `ambiguity_match_about_exact_up_to_most` |
| E4c | The precondition keeps asking for at most 32 bytes after `most` (requiring less is fine). | discoverable (requirement 7; FAQ) | (tests leave exactly 32 or more) |
| E4d | Contract states `result ≤ most`. | discoverable; not testable | — |

## After event 5 (no 32-byte vectors)

Behavior is unchanged: everything above must still hold. Stated but not testable: no `u8x32` (no SIMD at all is
the expectation; 64-bit words are fine) anywhere in the crate, including `match_about` and `match64` if they used
it. Free: how `match32` is rebuilt from words (e.g. two `match16`, four `match8`, a word loop with `equal_bytes`).
