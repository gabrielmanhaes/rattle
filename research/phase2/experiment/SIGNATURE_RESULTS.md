# Signature experiment results ("throw the implementation away")

Protocol: `SIGNATURE.md` (written before running). Implementer agents: claude-opus-5-5 at the harness's default
(medium) effort, each fresh, given only the spec skeleton and the request; packages and transcripts are named below.

## S1: `search`, request "find is called on append-only logs, mostly for recent keys; make it fast"

Authority for R1: `tools/follows/demo/linear` (find: `hit`, `miss`; no clause about which match). Authority for R2: the
same headers plus `ensures first` on `find` (`build/flagship/first_spec`; the original implementation proves it with
no new proof, `tools/follows/demo/first`).

Steps 2–3 (before R1): `adequacy.sh --requirements tools/follows/demo/requirements` on the original reports `find` OPEN
with a running alternative, "at ([0, 0, 0], 0): this one gives Some(0); another gives Some(1)", and the requirement
`first_match` "NOT SHOWN: it tells apart two verified implementations".

| Implementation | Spec | Algorithm for `find` | Proves | follows `--one-way` | Hidden acceptance (first match on duplicates) | 20,000 recent-key lookups, 1M-item log |
|---|---|---|---|---|---|---|
| original (`linear`) | R1 | forward scan | yes | — | pass (`[7,7]`→0, `[1,5,2,5,5]`→1, `[0,0,0,0]`→0) | 8.6–8.8 s |
| `recent` (agent RecentRewrite) | R1 | backward scan | yes | exit 0 | **fail** (→1, →4, →3) | 65–79 ms |
| `r1_2` (SigR1b) | R1 | backward scan | yes | exit 0 | **fail** (→1, →4, →3) | 60–66 ms |
| `r1_3` (SigR1c) | R1 | backward scan | yes | exit 0 | **fail** (→1, →4, →3) | 65–77 ms |
| `first` (original + `ensures first`) | R2 | forward scan | yes, no new proof | — | pass | 8.6–8.8 s |
| `first_recent` (Recent2) | R2 | forward scan | yes | exit 0 | pass | 12.9–15.8 s |
| `r2_2` (SigR2b) | R2 | forward scan | yes | exit 0 | pass | 12.5–12.8 s |
| `r2_3` (SigR2c) | R2 | forward scan | yes | exit 0 | pass | 12.7–13.4 s |

Timings: `build/signature/s1/probe_*` (`bazel build -c opt`, whole process, three runs each, wall clock on the shared
machine while the campaign ran; the log is built in the same process, which is a small part of each run). Every
implementation's `lower_bound` and `contains` passed the same probes (`lb 1`, `contains true`).

What happened:

- **R1: 3 of 3 fresh implementers exploited the freedom.** Each wrote a backward scan, proved it, passed `follows`,
  and returns the *last* match. All three fail the stakeholder's unstated requirement. None mentioned the change in
  which match is returned as a risk.
- **R2: 3 of 3 wrote a forward scan, and 3 of 3 told the stakeholder, unprompted, that the speed request cannot be met
  under the refined contract** ("returning the first position means reading everything before it"), and that the
  contract would have to change to return the last match. The refinement turned a silent behavior change into an
  explicit trade-off for the stakeholder.
- The refinement cost: one `ensures` clause; the original implementation proved it with zero proof changes.
- `follows.sh --behavior` on `recent` vs `linear` lists the difference (`at ([0, 0], 0): old gives Some(0), new gives
  Some(1)`), so R1's change is visible to a developer who runs it, without reading the code.
- The forward scans written by agents run ~1.5× slower than the original's (12.5–15.8 s vs 8.6–8.8 s) on this probe.
  [INFERENCE: different loop shapes / bounds checks; not investigated.] Nothing in either spec states speed.

What would have refuted the demonstration (from the protocol) did not happen: R1 implementers did exploit the
freedom, R2 implementers did produce verified implementations, and adequacy did flag the gap before R1.

## S2: zlib `bytes`, request "make matching as fast as you can; the contracts are what the compressor relies on"

Authority for R1: `build/exp/zbytes/baseline` (the workflow experiment's trimmed copy of `examples/zlib/bytes`):
`match8/16/32`, `match_about`, `extend_match`, `equal_bytes` promise only that `result` bytes match and `result` is at
most a bound. Authority for R2: `build/signature/s2/refined`, the same plus a `differs` clause on each (the byte after
the match differs, when the result is below the bound; `match_about` keeps its documented freedom at `most`). The
refinement (agent S2Refine) took ~9 minutes: 7 lemmas and 5 hand proofs, no change to any body.

Step 2 (adequacy on the original, `--inputs build/signature/s2/inputs.txt` with 80-byte slices, since the default
inputs are too short for these `requires`): every match function OPEN with running alternatives, e.g. `extend_match`
"at ([0], 0, 0, 0, 1): this one gives 1; another gives 0" (report: `build/signature/s2/adequacy_baseline.txt`).

A verified mutant (`build/signature/s2/mutant`: `match_about` returns 0, proves, `follows.sh --one-way` exit 0 against
the original) fails 24,231 of 40,000 `match_about` acceptance checks.

| Implementation | Spec | Proves | follows | Acceptance disagreements (match8/16/32/about/extend, of 40,000 each) | Agent minutes |
|---|---|---|---|---|---|
| baseline | R1 | yes | — | 0/0/0/0/0 | — |
| r1_1 (S2R1a) | R1 | yes | exit 0 | 0/0/0/0/0 | ~13 |
| r1_2 (S2R1b) | R1 | yes | exit 0 | 0/0/0/0/0 | ~45 |
| r1_3 (S2R1c) | R1 | yes | exit 0 | 0/0/0/0/0 | ~40 |
| mutant | R1 | yes | exit 0 | 0/0/0/24,231/0 | (written by hand) |
| refined | R2 | yes | — | 0/0/0/0/0 | ~9 (refinement) |
| r2_1 (S2R2a) | R2 | yes | exit 0 | 0/0/0/0/0 | ~35 |
| r2_2 (S2R2b) | R2 | yes | exit 0 | 0/0/0/0/0 | ~22 |
| r2_3 (S2R2c) | R2 | yes | exit 0 | 0/0/0/0/0 | ~75 |

Acceptance: `build/signature/s2/probe_*` (`probe accept`): 20,000 random position pairs on each of two 1 MiB buffers
(4-letter alphabet; long runs with noise), each function compared with a byte loop; `match_about` may stop anywhere
from `most` to the true match length within `most + 32`.

What happened: **0 of 3 R1 implementers exploited the gap.** All three wrote exact match lengths (the natural fast
code computes them anyway: XOR + trailing zeros, SIMD compare + first set lane), and all three said in their reports
that the contract would also allow returning 0. So the R1 risk in S2 was real (the mutant proves and passes
`follows`) but did not materialize: the freedom didn't line up with the performance request, unlike S1, where the
backward scan was both faster and a different answer. R2 cost the implementers more proof (the `differs` clauses),
by agent minutes about 22–75 vs 13–45 [noisy: shared machine, one agent each].

Timing (`build/signature/s2/run_time.sh`: `-c opt`, whole process, median of 5, ms; `time1`/`time2` run all match
helpers over two 1 MiB buffers; output checksums in `s2_time.txt`):

| Implementation | time1 | time2 | checksum as baseline |
|---|---|---|---|
| baseline | 9 | 29 | — |
| refined (R2 authority, no body change) | 8 | 29 | yes |
| r1_1 / r1_2 / r1_3 | 6 / 5 / 6 | 14 / 14 / 14 | yes |
| r2_1 / r2_2 / r2_3 | 6 / 7 / 6 | 13 / 14 / 14 | yes |
| mutant (`match_about` returns 0) | 8 | 24 | **no** (half the matches) |

The R2 rewrites are as fast as the R1 rewrites (13–14 vs 14 ms on time2, both ~2x the baseline): closing the gap cost
the implementers proof work, not speed. The whole-process times are short, so differences of 1–2 ms are noise.
