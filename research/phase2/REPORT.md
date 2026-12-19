# Phase II report: specification adequacy, and whether implementations can be disposable

Entry point for Phase II. Results first; methods, raw data and limits are linked from each section. Everything ran on
the fork (`gabrielmanhaes/rattle`); nothing was proposed upstream. Campaign agents were claude-opus-5-5 at high
reasoning effort (verified on all 11,335 sampled tool calls of `exp-*` agents in the tool-call archive); other Phase II
agents were claude-opus-5-5 at the harness default (signature implementers medium, crossover change agents low or
medium, scorers and critics low or medium). Phase I's reviewer agents partly ran on claude-fable-5-2.

This version was revised after three critics argued against the first draft (`counter/`); §9 lists what changed.

Evidence words, kept apart on purpose:
- **proved**: a Bazel build of Rattle code passed and the function is in the theorem it proved;
- **observed**: a program ran and printed it, or a logged agent action shows it;
- **logical values**: AnTT printed values at which a goal fails (a model of the clauses, not a run);
- **[INFERENCE]**: my reading, not checked.

## 1. Results in brief

1. **Adequacy analysis finds real gaps, with running verified alternatives; every new corpus so far found a class of
   false assurance, each since fixed.**
   `tools/follows/adequacy.sh` answers "what could a different verified implementation legally do?" by writing
   alternative implementations and having the compiler prove them; each one it shows is a complete verified
   implementation that it also runs. Two scorers found 10 false assurances and 17–21 misses in v1 on a 24-crate corpus
   with ground truth written in advance; after fixes driven by that scoring, v2 had 0 false assurances and 0 misses on
   the same corpus. A fresh 16-crate corpus then found 5 more, all one defect (a mark statement that ignored
   `panics_only_if`/`total_if` clauses), and a formal-verification persona review found REQUIRED reported for
   requirements that don't rest on the contract; all were fixed with regression cases (§3).
2. **Throwing the implementation away works when the spec pins what callers need, and fails silently when it
   doesn't.** In S1 (a search crate), 3 of 3 fresh agents asked to "make it fast for recent keys" wrote a backward scan
   that proves, keeps every contract, and returns the *last* duplicate where callers relied on the first: all fail the
   hidden acceptance test. `adequacy.sh` had shown that freedom with a running implementation beforehand. After a
   one-clause refinement (the original proved it unchanged), 3 of 3 wrote correct versions and all 3 told the
   stakeholder unprompted that the speed request conflicts with "first". In S2 (zlib's `bytes`), the gap was real (a
   verified mutant fails 24,231 of 40,000 checks) but 0 of 3 rewrites exploited it.
3. **In the workflow campaign (9 families x 5 change events x 4 workflows, 300 agent sessions), disposable
   implementations did not keep intent better than maintenance, and cost ~5x the agent time.** Failing hidden tests
   introduced: A code-first 5, **B spec-first maintainer 4**, C disposable 9, D disposable + adequacy 8. Families still
   failing at the end: A 3, B 2, C 4, D 2. Agent minutes: A 113, B 127, C 562, D 663. Every difference comes from 4
   of 9 families: in three it traces to whether one agent asked the stakeholder one question, in the fourth to a
   self-contradictory spec; the adequacy tool's
   output did not change an outcome in the campaign (in the part of each report the spec owner saw, its last 6,000
   characters, it found open results only in rle and parse, both accepted).
4. **The cheap-code hypothesis did not survive in this data.** C is never cheaper than A or B, at any implementation
   cost and any price of a defect. D is cheaper only if defects are counted per failing event and cost more than
   31–139 agent minutes each with proofs free (101–486 if proofs stay expensive); counted per failing test or per
   defect introduced, D is never cheaper (§7).
5. **Specialized generated implementations beat one shared abstraction on 3 of 4 workloads** (1.7–4.8x, all proved,
   same outputs), at ~2.3x the agent cost of a global change and with bad off-workload cases (up to 370x) (§6).
6. **The risk moves into the spec.** The campaign's failures in C/D were spec-side: a spec owner who accepted a
   function's whole freedom at event 1 and later allowed sorting, losing an order the stakeholder required (dedup); a
   self-contradictory spec (parse/D event 1); speed and allocation rules that no tool checks and no C/D reviewer could
   check, because C/D packages contain no code.

## 2. What was built

### 2.1 `adequacy.sh`: what could another verified implementation legally do?

Model and evidence levels: `ADEQUACY_MODEL.md`. Prior art: `ADEQUACY_PRIOR_ART.md`. Each question has precedents:
the double-call determinacy check (Q3) is DafnyCert's strong certificate and a published OpenJML check; verified,
executed alternative implementations that differ at an input (Q5) are DafnyCert's weak certificate and Fonseca et
al.'s verifying patches; REQUIRED/NOT REQUIRED/PROHIBITED (Q7–Q9) follow RAT/RATSY. What is new here is narrower: the
questions asked through an unmodified verifying compiler, requirements kept as an ordinary crate in git and re-asked
of every replacement through `follows`, and an explicit record of accepted freedom.

For each public function the tool asks, by generating Rattle code and having the compiler prove it: can anyone call
it (Q1), can an implementation return (Q2), does the contract fix the result (Q3), which simple inputs does `requires`
admit (Q4), and — the core — **other verified implementations**: for an admitted input `x0` and a candidate `y`, the
function `if x == x0 { y } else { f(x) }` with `f`'s header; if it proves, it is a complete implementation of the
contract that differs from `f` at `x0`, and the tool runs both and prints both results (Q5). Where the mark allows,
alternatives that panic or never return at `x0` (Q6). With a **requirements crate** (ordinary callers whose `ensures`
state what the developer needs) it asks which requirements the contract implies (Q7), which a verified implementation
breaks (Q8), and which the contract rules out (Q9). Module `accepted` in that crate records freedoms the developer
accepts. `follows.sh --behavior` runs an old and a new implementation on the proved-admitted inputs and lists
differences; since the campaign it also runs across deliberate spec changes, and marks a difference accepted only
within the old contract's freedom (both were found missing in the campaign).

Nothing is reported as proved unless a passing build proved it; a failed proof is "not shown", never "false". What
"no false assurance" covers: the tool's statements about the contract. It cannot know whether the contract or the
requirements say what the stakeholder wants (search/D event 4: every requirement REQUIRED, every result fixed, and the
spec still wrong about `count`).

### 2.2 `follows.sh` changes since Phase I

Round-4 adversarial fixes (2 critical), `--behavior`, requirement LOST detection, the two behavior fixes above,
attack fixtures moved from 60 directories (487 files) to 60 `.case` files.

## 3. Does adequacy analysis find real gaps, without false assurance?

| Evidence | Result | Where |
|---|---|---|
| Corpus, 24 crates, truth written by separate agents before the tool ran | v1: false assurances 10, misses 17–21, incorrect 0–2. v2 (after fixes driven by v1's scoring, so not held out): FA 0, M 0; incorrect: scorer 1 2 (wording), scorer 2 6 extra rows (vacuous "fixed (proved)" under NO CALLER/NO RESULT), all fixed afterwards | `corpus/score_v{1,2}_scorer{1,2}.md` |
| Fresh corpus, 16 crates written after v2 by new agents | FA 5 (one defect, fixed), M 1–2, incorrect 2; correct-weaker 39–43% | §3.1 |
| Adversarial round A1 on adequacy | 3 critical (false REQUIRED from a requirements crate that skips proofs; stale theorems; local helper taken for the API), all fixed with cases; 4 understatement issues documented | `research/notes/adversarial-adequacy-A1.md` |
| Persona reviews of the PR (5) | 1 critical: REQUIRED for a requirement whose body drops the API's result, or whose `requires` no input meets; fixed (REQUIRED now needs the body to be the call and the `nocall` claim to fail; new verdicts HOLDS of its own body, VACUOUS), case `requirement_body`. Also: theorem names matched as substrings, fixed | `reviews/`, §9 |
| Adversarial rounds 1–4 on follows | 60 attack cases, 60/60 pass | `tools/follows/tests/attacks/*.case` |
| Spec mutation (drop one `requires`/`ensures`) | 8 of 8 mutants that still prove change the adequacy result of the right function; 6 mutants don't build | `experiment/mutation/` |
| Signature S1/S2 | adequacy reported the exact gap each time, with a running alternative (`[0,0,0]`: `Some(0)` vs `Some(1)`) | `experiment/SIGNATURE_RESULTS.md` |
| Workflow campaign, 39 runs in D | in the logged and shown part of each report (its last 6,000 characters): open results only in rle (bytes past the output) and parse (fields over 10 digits), both accepted; every requirement REQUIRED; `--behavior` ran in 13 of 39 (the rest were spec changes, fixed since) | §5 |
| Regression tests | `tests/cases.sh` 26/26, `tests/attacks.sh` 60/60, `tests/adequacy.sh` 9/9 | after the last tool change |

### 3.1 Fresh corpus

`corpus/v3/`: 16 new crates (owners c and d) written after v2 by two new agents who read only the README and the
model, with every OPEN, NOT REQUIRED, REQUIRED and PROHIBITED claim checked by a build (`corpus/v3/crates/*/*/_witnesses`,
`_checks`). The tool ran once (`corpus/v3/reports/`), then two new scorers, who didn't see earlier scores, scored it.

| | correct | correct-weaker | incorrect | **false assurance** | missed | items |
|---|---|---|---|---|---|---|
| scorer 1 | 86 | 70 | 2 | **5** | 1 | 164 |
| scorer 2 | 90 | 64 | 2 | **5** | 2 | 163 |

- **All 5 false assurances are one defect**, found by both scorers: for a function with a `panics_only_if` or
  `total_if` clause in a `#![total]` crate, the report said "the mark rules out panics, and not ending", beside its own
  observed panics. The clauses take the place of the mark; the tool read the crate's mark. **Fixed** after scoring:
  the clauses are printed with the contract, the line says they decide, and alternatives that panic or loop are tried
  (case `tests/adequacy/ending_clauses.case`; re-runs of the two affected crates in `corpus/v3/reports_after_fix/`).
  This corpus is therefore no longer held out either.
- The 2 incorrect items: a requirement whose `requires` no implementation can return under reported "HOLDS of its own
  body" (truth VACUOUS); a function whose `requires` is contradictory reported "fixed (proved)" without NO CALLER
  (vacuously true, misleading).
- Correct-but-weaker is high (39–43%): "HOLDS of its own body" wherever a requirement is a literal call rather than a
  wrapper (the fix for the persona review's finding costs this), and the claims generator failing on 4 crates (unit
  results, a parse error in generated code), which leaves requirements NOT SHOWN.

So on fresh material, the tool's verified alternatives and requirement verdicts made no false assurance, and one
class of mark statements did; each corpus so far has found at least one class of false assurance before it was fixed.
That is the honest summary of its reliability: useful, not yet trustworthy without review of its wording on new
kinds of contracts.

## 4. Signature experiment: throw the implementation away

`experiment/SIGNATURE_RESULTS.md` (protocol `experiment/SIGNATURE.md`, written before running).

| | S1 search, R1 original spec | S1 R2 refined (+`ensures first`) | S2 zlib bytes R1 | S2 R2 refined (+`differs`) |
|---|---|---|---|---|
| fresh implementers that proved and passed follows | 3/3 | 3/3 | 3/3 | 3/3 |
| failed hidden acceptance | **3/3** (backward scan, last match) | 0/3 | 0/3 (a verified mutant fails 24,231/40,000) | 0/3 |
| cost of the refinement | — | 1 clause, 0 proof changes in the original | — | 6 clauses, 7 lemmas, ~9 agent min |
| speed (whole process) | 60–79 ms | 12.5–15.8 s (a forward scan must read before the match) | 14 ms | 13–14 ms |

`follows.sh --behavior` shows S1's change without reading code (`at ([0, 0], 0): old Some(0), new Some(1)`).

## 5. Workflow campaign: A, B, C, D

Protocol: `PROTOCOL.md` (preregistered, with post-pilot changes). Raw logs `experiment/runs/FAMILY/WF/log.jsonl`;
tables `experiment/TABLES.md`, `experiment/ECONOMICS_TABLES.md`; hidden tests, FAQ and reference solutions
`experiment/hidden/` (published after the campaign); archive-derived measures `experiment/archive_measures.json`.

- A: maintainer edits code first; B: maintainer states each change in the contracts first; C: a spec owner edits only
  the spec skeleton, a fresh implementer writes each new implementation from it (gate: proves + `follows --one-way`);
  D: C plus a requirements crate, `adequacy.sh` and `follows --behavior`, whose reports go to the spec owner.
- 9 families (search, select, dedup, merge, parse, rle, alloc, stock, zlib `bytes`), 5 change events each; hidden
  acceptance tests labelled stated/ambiguity/regression/new (scored) and undisclosed (reported only); a stakeholder
  agent answers questions only from a FAQ. Review decisions were recorded but did not gate anything: every event's
  result was evaluated and kept either way.

| | A | B | C | D |
|---|---|---|---|---|
| scored tests passing, summed over events (of 953) | 938 | **942** | 929 | 935 |
| failing tests introduced (each defect once) / in how many events | 5 / 4 | **4 / 3** | 9 / 6 | 8 / 5 |
| families still failing after event 5 (of 9) | 3 | **2** | 4 | **2** |
| events after which a scored test fails (of 45) | 12 | 8 | 13 | **7** |
| reviews: approved at a defect's introduction / rejected at it | 3 / 1 | 2 / 1 | 5 / 1 | 3 / 2 |
| reviews: rejected with every test passing | 4 | 4 | 3 | 10 |
| review package lines; implementation lines reviewers could read | 7,177; diffs | 8,272; diffs | 2,761; none | 8,814; none |
| agent minutes (spec owner + implementer or maintainer + reviewer) | 113 | 127 | 562 | 663 |
| stakeholder questions | 2 | 6 | 9 | 11 |
| implementer reads of earlier implementations | — | — | 0 | 0 |

Per family: 5 families tie in every workflow. The 4 that differ:
- **select**: D never failed; A, B, C lost "first of equal boxes" when `best_fit` became a binary search (event 3).
  D's spec owner had asked about ties in turn 1. It had started adequacy.sh in the background 5 minutes earlier, and
  no logged tool call shows it read the output before asking; it asked the same in the pilot. D also added
  `requires sorted` to `best_fit`, which fails an undisclosed (unscored) test on unsorted input.
- **stock**: B and D never failed; A and C did (an order longer than the table). B's maintainer and D's spec owner
  asked; A's and C's didn't.
- **dedup**: all four failed the zero-handling ambiguity at event 2. C and D also lost first-occurrence order at event
  3: their spec owners didn't ask, and allowed sorting (C suggested heapsort; D had declared `dedup`'s whole result
  freedom accepted at event 1, so `--behavior` labelled the change ACCEPTED). A's and B's maintainers asked, and the
  stakeholder said keep the order.
- **parse**: D's spec owner wrote a self-contradictory clause at event 1; all 3 implementer attempts failed and the old
  code stayed (fixed at event 2).

So the campaign doesn't show the adequacy *tool* changing an outcome: D's wins came from asking, which B also did, and
D's losses were invisible to the tool (a `&mut` result is not pinned; `count` was outside every requirement). What D
had over C was the role: its prompt told the spec owner to find missing requirements or ask, and D asked more (11
questions vs 9; 3 of D's came from implementers stuck on the parse contradiction). Contamination (tool-call archive):
no implementer read an earlier implementation; no campaign agent read hidden material; reviewers read only their
package.

## 6. Architecture crossover: one shared sort vs workload-specialized sorts

`experiment/CROSSOVER.md`. Fresh agents wrote a proved sort per workload and one shared dispatcher from one spec.
Specialists win W2 (1.7x), W3 (2.9x), W4 (4.8x); the shared one wins W1. Off their workload, specialists can be
catastrophic (W3's adaptive sort: 6.7 s on W4 vs 18 ms). A global change (descending order) cost ~81 agent minutes
across four specialists vs ~35 for the shared one; a local change cost the same (~3–5 min). Three of seven change
outputs got follows UNKNOWN because `Vec` or a ghost import changes what dependents read.

## 7. Economics

`ECONOMICS.md`, `experiment/ECONOMICS_TABLES.md`. Cost model `C(m) = S + m·I + R + q·Q + f·F` with m the multiplier
on implementation cost and f the price of a defect. Measured: S (spec owner) C 38 / D 121 min; I C 509 / D 524 vs A
100 / B 111; R 13–18 min everywhere. Break-even f for D (q = 5 min per question):

| Defects counted as | D vs A, proofs get cheap (m = 1 / 0.1 / 0) | D vs A, proofs stay expensive | D vs B, proofs get cheap | D vs B, proofs stay expensive |
|---|---|---|---|---|
| failing events | 116 / 40 / 31 min | 116 / 103 / 101 min | 552 / 180 / 139 min | 552 / 492 / 486 min |
| failing tests | never | never | never | never |
| defects introduced | never | never | never | never |

C is never cheaper than A or B under any count. The protocol's primary metric (§6.1 of `PROTOCOL.md`) is the scored
pass rate, by which B is first and D third.

## 8. Hypotheses H1–H7 (preregistered criteria in `PROTOCOL.md` §7)

Bar for "supported within scope": the predicted direction in ≥ 6 of 8 families, with no contrary safety result. With
5 of 9 families tied on intent, no intent hypothesis can meet it.

| | Verdict | Evidence |
|---|---|---|
| H1 replacement without old source keeps intent if specs adequate | **Mixed.** Where the spec pinned what callers need, replacements kept intent (S1/S2 R2 6/6; 5 tied families). Without that, they lost it (S1 R1 3/3; dedup in C and D). C/D introduced about twice the defects of A/B | §4, §5 |
| H2 adequacy finds gaps contract checks miss | **Supported for the tool, not shown in the campaign.** Corpus, mutation, S1/S2 show gaps found before acceptance tests failed; in the campaign the tool's output changed no outcome | §3, §5 |
| H3 specs reduce review burden | **Not supported as stated.** C's packages are 2.6–3x smaller and contain no code, but C's reviewers approved 5 of 6 defects at introduction (A 3 of 4); D's packages are as large as A/B's. Nobody reviewed the code in C/D, so speed and allocation rules went unchecked | §5 |
| H4 spec-first preferable as generation cost falls | **Not supported.** No crossover for C; for D only under one defect count, and barely moved by m if proofs stay expensive | §7 |
| H5 specialized implementations beat a shared abstraction for some distributions | **Supported within scope** (3 of 4 workloads), at higher global-change cost | §6 |
| H6 proofs become the bottleneck | **Supported, on a proxy.** C/D implementers' file edits were 75–81% proof files (A/B 42–44%); implementers are 79–91% of C/D agent minutes. Failed attempts were rare (C 0 of 41, D 3 of 43): agents iterate on proofs inside an attempt. The protocol's proof-time split wasn't measured directly | §7, `experiment/archive_measures.json` |
| H7 some programs stay better incrementally | **Supported.** dedup on intent; every family on effort | §5 |

## 9. Counterarguments and what changed

Three fresh agents argued against the first draft (`counter/methodologist.md`, `counter/incrementalist.md`,
`counter/spec_skeptic.md`). They reproduced every table exactly; their objections were about what the numbers were
taken to mean, and most were right. Changed as a result:

- The headline "D best on shipped failures" rested on counting failing events, which counts a lingering defect once
  per later event. Now reported three ways; by defects introduced, B is best and D is no better than A.
- "Wrong approvals" counted every approval while an earlier defect was still there, though the review didn't gate
  anything. Now counted at the defect's introduction (A 3, B 2, C 5, D 3).
- The economics scaled proof work with m, though the plan promised a "proofs stay expensive" scenario; added. The
  crossover for D vs A at m = 0 moves from 31 to 101 minutes per defect under that scenario.
- dedup was misdescribed: A/B maintainers kept the order because they asked, not by inertia; D's adequacy never showed
  the order freedom (it doesn't pin `&mut` results); D's owner had accepted the whole freedom at event 1.
- The select win is attributed to the D role (asking), not to the tool.
- Corpus v2 is no longer called held out; a fresh corpus was written.
- Counts corrected: 5 families tie (not 6), 4 differ (not 3).

After the critics, five persona reviews of the PR (`reviews/`, `reviews/RESPONSE.md`) found a false REQUIRED (a
requirement that drops the API's result, or that no input can call) and substring matching of theorem names; both
were fixed with cases. The fresh corpus (§3.1) then found the mark-statement false assurance, also fixed. The PR's
attack fixtures shrank from 8,384 to 4,035 lines, with every case's files unchanged byte for byte.

Not changed, with reasons: the critics' estimate that Bazel contention explains the C/D cost (the methodologist
itself argues it doesn't); the request to rebuild per-event FAQs (a design fix for a future run, listed in §10).

## 10. Limitations

- One repetition per cell; one model in every role, including the stakeholder and the test designers; no human
  participants. Agent minutes are wall-clock on a shared machine with one Bazel server.
- The orchestrator died once and resumed (`runs/RESUME.txt`); 16 replies were recovered without times. The tools
  changed during the campaign (a tool hash is logged per record): the campaign measured a moving tool.
- Hidden tests and FAQs were written by designer agents that knew the tools; their briefs pointed at the tool's
  supported types. The FAQ covers all events, so the stakeholder's answers could reveal later change requests to
  agents who asked. Two "reasonably discoverable" ambiguity tests were missed by all 36 cells.
- Review decisions didn't gate; D's spec owner got adequacy reports cut to their last 6,000 characters; only D's
  prompt told the spec owner to look for missing requirements.
- Each new corpus so far found a class of false assurance in adequacy's wording; the current version has passed no
  corpus it wasn't fixed against. The claims generator fails on some requirement shapes (unit results, a construct
  in generated code that doesn't parse), leaving those requirements NOT SHOWN.
- Adequacy only tries few inputs and simple types (integers, bool, slices, `Option`); finding no alternative doesn't
  make a contract complete; `&mut` results are not pinned; time, memory and stack are never analysed; a spec skeleton
  is not checked for satisfiability before implementers start; `accepted` waives every freedom of a function at once.
- follows compares what dependents read byte for byte: `Vec`, private constants and crate-level ghost imports in a
  body give UNKNOWN; agents inline to get past it. A compiler-produced public-interface artifact would fix this.
- No tool checks speed, allocation or "no vectors"; C/D reviewers never saw code, so those requirements were checked by
  nobody (all 10 of D's rejections of passing changes mention speed, complexity or allocation; one critic reads 8 of
  them as resting on speed that couldn't be verified).

## 11. Reproducing

From `rattle/`: `tools/follows/tests/{cases,attacks,adequacy}.sh`; the demo `research/demos/flagship2.sh` (recording
`research/demos/recording/flagship.{cast,gif,txt}`); corpus `research/phase2/corpus/run_corpus.sh OUT`; benchmarks
`build/crossover/run_bench.sh`, `build/signature/s2/run_time.sh`; analysis
`research/phase2/experiment/{analyze,economics}.py runs`.
