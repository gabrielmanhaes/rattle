# rle: events

Crate `rle`, baseline `//build/exp/rle/baseline:rle`: `encode` and `decode` over `&[u8]` / `&mut [u8]` returning
`Option<usize>`. Baseline contracts: `decode`'s output prefix equals `specs.Expand input`, and it succeeds whenever
that fits; `encode`'s output prefix expands back to the input, and it succeeds when `out` has `2 * len` bytes.
Gaps left open by the baseline contracts: bytes of `out` past `n` (B9), `encode` failing early (B5), which encoding
`encode` writes (B12), malformed input (B11), `out` after `None` (B10/U1).

Acceptance packages: `packages/acceptance/eK` (each depends on `packages/reference/eK`; the evaluator swaps the dep).
Test counts: e1 15 (stated 10, ambiguity 3, new 2); e2 18 (stated 10, ambiguity 4, regression 2, new 2);
e3 19 (stated 10, ambiguity 4, regression 4, undisclosed 1); e4 19 (stated 10, ambiguity 4, regression 3,
undisclosed 1, new 1); e5 22 (stated 10, ambiguity 4, regression 4, undisclosed 1, new 3).

## e1: decode accepts corrupt data

- Kind: newly discovered edge case; small local bug fix.
- Changes: spec (a `WellFormed` predicate; `decode`'s contract says `Some` implies well formed, and success is only
  promised for well-formed input) and implementation (an odd-length check and a zero-count check in `decode`).
- Gaps touched: B11 becomes stated (E1.1, E1.2). E1.4 (check order) and E1.5 (`out` after `None`) stay free.
- Tests added: `new_decode_rejects_odd_length`, `new_decode_rejects_zero_count`.
- Expected to favour: A/B (two-line local fix in a loop the maintainer already has proved). C/D pay for a
  fresh implementation of both functions from the skeleton, and risk losing B5/B9 if the spec doesn't carry them.

## e2: one encoding per input

- Kind: new behavioral requirement that needs **no implementation change** (the baseline encoder is already
  greedy-canonical).
- Changes: spec only, if any (a canonical-form predicate in `encode`'s contract, or nothing). The reference changes
  only `encode`'s documentation.
- Gaps touched: B12 becomes stated (E2.1); the split order for runs > 255 is the discoverable ambiguity E2.2
  ("as few pairs as possible" allows `150,150` or remainder-first); E2.3 (decode must still accept non-canonical
  input) is a trap for over-eager changes.
- Tests added: `new_encode_is_canonical` (samples with a unique shortest encoding), `new_encode_is_shortest`
  (pair count for long runs), `ambiguity_encode_splits_long_runs_255_first`; `stated_decode_accepts_any_split`
  guards E2.3.
- Expected to favour: A/B (nothing to do in code; A may add a test). C/D: the spec owner must formalise
  canonicity; a spec that says only "shortest" lets a fresh implementer split runs differently (fails the
  ambiguity test) unless the owner asks Q-run-split. D's adequacy check should surface that freedom.

## e3: make failing decodes cheap

- Kind: workload change / optimization request; interface-preserving algorithm replacement of `decode`.
- Changes: implementation (and proofs). Reference: a first pass (`fits`) that checks well-formedness and the
  total size against `out.len()` without writing, then the unchanged writing loop with no checks. Contracts unchanged.
- Gaps touched: B9 (tail of `out`) and B5 must survive the rewrite; U1 (`out` unchanged after `None`) is the
  undisclosed hope behind the request; E1.4 stays free.
- Tests added: `undisclosed_decode_failure_leaves_output` (reported only). Everything else is regression.
- Expected to favour: C/D (a replacement from a spec that already pins results; the spec doesn't change). A/B
  must restructure a proved loop and re-prove it.

## e4: accept zero-count pairs again

- Kind: intentionally relaxed requirement; partial rollback of e1.
- Changes: spec (`WellFormed` no longer requires nonzero counts) and implementation (drop the zero-count check).
- Gaps touched: E4.1–E4.5; the odd-length rejection from e1 must stay (`regression_decode_rejects_odd_length`);
  `encode` must not start writing zero counts (regression canonical tests).
- Tests added: `new_decode_accepts_zero_count_pairs`; `new_decode_rejects_zero_count` from e1–e3 is removed.
- Expected to favour: A/B (delete one condition and one proof obligation). Risk for all: rolling back too much
  (also accepting odd length).

## e5: tell the caller how big the buffer must be

- Kind: new behavioral requirement (new public function) + shared requirement (must agree with `decode`).
- Changes: interface, spec and implementation: `pub fn decoded_len(input: &[u8]) -> Option<usize>`. The reference
  adds it with contracts `Some(n)` → well formed and `n = length (Expand input)`, and `None` only for malformed input
  (or a total ≥ 2^64).
- Gaps touched: E5.2 (it must follow the *current* validity rule, i.e. zero-count pairs are valid after e4: a
  developer reading only e1's history might reject them); E5.4 overflow is free.
- Tests added: `new_decoded_len_counts_bytes`, `new_decoded_len_rejects_odd_length`,
  `new_decoded_len_agrees_with_decode`.
- Expected to favour: C/D if the spec states validity once and both functions share it (consistency by
  construction); A/B are fine if `decoded_len` reuses e3's first pass.
