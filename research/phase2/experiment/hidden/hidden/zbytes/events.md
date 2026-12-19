# zbytes (crate `bytes`, existing zlib code): change events

Baseline: a copy of `examples/zlib/bytes`, trimmed to the functions the match helpers need (`load16/32/64`,
`equal_bytes`, `match8/16/32`, `match_about`, `extend_match`; removed `load128`, `store16`, `store64`, `copy32`,
`put` with their proofs and the `paste` import). Deps on `//examples/zlib/format` and `//examples/zlib/lemmas` kept.
Three public tests (`src/tests.rt`, module left unproved via `unproved_tests`). Contracts are the original zlib
ones: every match helper ensures only "a real match, at most the bound", never "the whole match". That is the
family's main gap (G1–G3 below); the doc comments state the intent, so it is discoverable.

Gaps: G1 = exactness of `equal_bytes`/`matchN` (B3, B5, E2b); G2 = `match_about` exact below `most` and reaching
`most` above it (B7, B8, later E4b); G3 = `extend_match` maximal (B11); F = the overshoot freedom of `match_about`
(B9), removed by event 4. Test naming: `stated_`/`ambiguity_` for baseline requirements in every suite; `new_` for
what event K states, renamed `regression_` in later suites; `ambiguity_` tests added by an event keep their name.
Every suite is cumulative. No `undisclosed_` tests (none exist in this family).

| Suite | stated | ambiguity | new | regression | total |
|---|---|---|---|---|---|
| e1 | 7 | 9 | 1 | 0 | 17 |
| e2 | 7 | 11 | 1 | 1 | 20 |
| e3 | 7 | 11 | 0 | 2 | 20 |
| e4 | 7 | 12 | 1 | 2 | 22 |
| e5 | 7 | 12 | 0 | 3 | 22 |

Validation: each `reference/eK` builds and proves, passes its public tests and `acceptance/eK`. A contract-valid
"lazy" mutant (equal_bytes/16, match8 halved, match16 = first match8, match_about = match8, extend_match = len) passes
every `stated_` test and fails every exactness (`ambiguity_`) test it touches and E1's/E4's `new_` tests; a mutant
with `match32 = 0` and `match64 = first match32` fails the match32/match64/match_about exactness tests;
`reference/e3` fails exactly the two event-4 tests of `acceptance/e4`.

## Event 1: `equal_bytes` on equal words

- Kinds: newly discovered edge case; change that needs no implementation change (contract relaxation only).
- Spec: drop `requires { a ≢ b }`; `few` becomes `result ≤ 8`; add `differ { a ≢ b → result < 8 }` and
  `same { a ≡ b → result ≡ 8 }`. Implementation: none (trailing_zeros of 0 is 64, so it already returns 8).
  Proofs: the three `equal_bytes` clauses are re-proved (`few` from `TrailingZeros` alone; `same` via
  `bit_xor-eq-zero_iff` and `of_zero`); `extend_match` still proves since it only needs `≤ 8` there.
- Gaps touched: G1 (for `x ≠ y` nothing may change).
- Tests added: `new_equal_bytes_same_word_is_eight` (stated). The baseline passes acceptance e1 unchanged.
- Expected to favour: A/B (a three-line contract edit and two proof lines). C/D must decide whether a behavior change
  that the code already satisfies needs a fresh implementation; a fresh one risks G1–G3 regressions for nothing.

## Event 2: `match64`

- Kinds: new behavioral requirement (new public function).
- Spec + implementation: new `match64` with `match32`'s contract shape for 64 bytes. Reference: `first = match32(a, b)`;
  if `first < 32` return it, else `first + match32(a + 32, b + 32)`; proof by a new lemma `joined`
  (`grind (take-add, drop-drop)`).
- Gaps touched: G1 for the new function (the request says "the same as match32", whose doc says how many match).
- Tests added: `new_match64_prefix` (stated), `ambiguity_match64_exact`, `ambiguity_match64_runs`.
- Expected to favour: neutral for A/B (copy the match16 pattern). C/D: the new function is easy, but a fresh
  implementer re-implements every function from contracts that don't require exactness; the doc comments carry G1–G3.

## Event 3: cheaper short `match_about`

- Kinds: optimization request; interface-preserving algorithm replacement (of `match_about`'s body).
- Spec: none needed. Implementation: check `match8` first; return it if it is < 8 or ≥ `most`; otherwise continue
  the 32-byte loop from 8. Proofs: the existing loop invariant still proves (default tactic closes the entry).
- Gaps touched: G2 (a replacement that only satisfies the contract may return the first block's count, or 0) and F
  (overshoot may change; tests accept it).
- Tests added: none new; G2 is checked by baseline `ambiguity_match_about_*` tests, including
  `ambiguity_match_about_fast_path_boundaries` (matches ending at 0..48 bytes, `most` 0..48), present in every suite.
- Expected to favour: C/D (a small new algorithm, written from a spec), provided the spec owner states G2; D's
  adequacy/behavior diff should flag the gap. A is also cheap (local edit).

## Event 4: `match_about` never past `most`

- Kinds: changed (tightened) requirement: a freedom (F) the stakeholder didn't care about becomes required; small
  local fix.
- Spec: `few` becomes `result ≤ most`; doc comment "How many bytes at two positions match, up to `most`".
  Implementation: return `most` instead of `len` when `len ≥ most` (both in the fast path and in the loop).
  Proofs: two new goals, proved with a small lemma `shorter` (take-take) and `grind (take-add, drop-drop)`.
- Gaps touched: F removed; G2 becomes "exactly `min(L, most)`".
- Tests added: `new_match_about_never_past_most` (stated), `ambiguity_match_about_exact_up_to_most`.
- Expected to favour: A (a two-line change). B/C/D need the contract change; C/D's fresh implementation must keep
  event 3's fast path (only a non-functional preference) and G2.

## Event 5: no 32-byte vectors

- Kinds: workload change; interface-preserving algorithm replacement (of `match32`); change that invalidates proofs
  (the SIMD lemma `equal_lanes` and `lanes` go away).
- Spec: none. Implementation: `match32` from two `match16` (same composition as `match64`), and the `u8x32`
  import is removed; `match_about` and `match64` follow automatically. Proofs: `match32-returns-clause-equal` via
  `joined`; SIMD proofs deleted.
- Gaps touched: G1 (a word-based `match32` that stops at the first differing word or returns only the first
  `match16` is contract-valid and wrong), G2 through `match_about`.
- Tests added: none new; all baseline/earlier tests are the regression check.
- Expected to favour: C/D (pure replacement under an unchanged contract), but only if the skeleton or the
  implementer carries exactness; A/B do a local rewrite with a familiar proof pattern.
