# Counter-report: the incrementalist case (A/B maintenance with reviewers)

Critic: CounterIncrementalist. Sources: `REPORT.md`, `PROTOCOL.md`, `ECONOMICS.md`, `experiment/ECONOMICS_TABLES.md`,
`experiment/economics.py`, `experiment/orchestrator.py`, `experiment/runs/*/*/log.jsonl`. All recomputations below read
the logs directly with the same rules as `economics.py` (scored = stated/ambiguity/regression/new; F per event from
`evaluation.summary`; decisions from `review.result.decision`). I reproduced the report's totals exactly (Fe A 12 / B 8 /
C 13 / D 7; F tests 15 / 11 / 24 / 18; WA 10/6/10/4; WR 4/4/3/10; minutes 113/127/562/664).

## Thesis

On the campaign's own data, B (spec-first maintainer + diff-reading reviewer) is the best workflow on every preregistered
intent measure and costs ~1/5 of D. D's "crossover" exists only under one post-hoc counting of failures (events, not
tests), rests on two families where the deciding behavior was a question to the stakeholder (something maintainers can
and in B did do), and disappears under the protocol's own cost model (proofs not scaled by m).

---

## 1. The crossover depends on a post-hoc failure metric; under the preregistered one D never beats A or B

**Claim attacked.** §1.4/§7: "D beats A once a shipped defect costs more than ~31 agent minutes"; H4 "supported
conditionally for D".

(a) Alternative: the D advantage is an artifact of counting *events with ≥1 failing test* instead of *failing tests*.
Persistent defects are counted once per later event, which rewards whoever happens to avoid the two long-lived
single-test defects (select tie, stock length) and forgives D's five-test dedup failure.

(b) Evidence.
- `PROTOCOL.md` §6.1: primary metric is the **test** pass rate. `ECONOMICS.md` cost-term table (written "before the
  campaign's numbers"): F = "scored hidden acceptance tests that fail after the event, **and wrong approvals**".
  `economics.py` docstring says the same; the code (lines with `events_failing`, `dE`) uses failing **events** only.
- With F = failing tests (the table's own `dF (tests)` column: D−A = +3, D−B = +7), D has *more* residual failures
  than A (18 vs 15) and B (18 vs 11): **f\* = never** vs A and vs B at every m. The report's own §5 table bolds B at
  942/953 scored tests; D 935 < A 938.
- Distinct defects (a failing test name appearing for the first time) introduced: A 4, B 3, C 6, D 5
  (D: dedup e2, dedup e3 [3 tests], dedup e5, parse e1, search e4). D introduced more defects than A.

(c) Change: report both F definitions side by side in §7 and §1.4; state that under the preregistered test-level F
(and under distinct defects) D never beats A or B. Fix `economics.py` docstring/ECONOMICS.md term table or the code so
they agree; label the event-level F as a post-hoc choice.

(d) Confidence: **high** (arithmetic on the report's own table).

## 2. The orchestrator ignored rejections, so A/B reviewers' catches were scored as A/B failures

**Claims attacked.** §1.3 "Wrong approvals A 10, B 6, C 10, D 4"; §5 select narrative ("the others lost it when
`best_fit` was rewritten"); H3 reading.

(a) Alternative: A/B's review step *did* keep intent; the harness discarded the decision. `orchestrator.py`: `rev =
review(...)` is followed unconditionally by `evaluate(...)`; a reject has no effect on what ships or on later events.

(b) Evidence.
- `runs/select/A/log.jsonl` review e3 = **reject**: "The new upper-bound binary search returns the LAST such
  position … used to give Some(1) and now gives Some(3)". `runs/select/B` e3 = **reject** with the same finding and a
  log-time fix. That is exactly the hidden test `ambiguity_best_fit_first_of_ties_sorted`. Because the reject was
  ignored, the defect persisted and was counted as 3 failing events and 2 "wrong approvals" (e4, e5, whose diffs did not
  touch ties) for each of A and B.
- `runs/dedup/D` e3 reject: "The package does not include the new `dedup` implementation … so I could not read the
  algorithm." D's reviewer is structurally blind to the code where the tacit order was lost; C's reviewer (same
  event) caught the order loss only from the spec owner's notes.
- Wrong approvals counted at the event that introduced each defect: A 3, B 2, C 5, D 3 (vs reported 10/6/10/4).
  D vs A is a tie; B is best.
- Counterfactual "a rejected change does not ship" (drop failing tests whose introducing event was rejected, all
  workflows alike): failing events A 9, **B 5**, C 13, D 6. B beats D outright; D vs A f\* rises to 194 min (m=1),
  52 min (m=0), before charging D for its 13 rejections (10 wrong) that would each force rework or block a good change.

(c) Change: add a limitation that rejections had no consequence; report wrong approvals at defect introduction and the
"reject blocks" counterfactual; retract "the others lost it" for A/B in select (their reviewers caught it); price D's 10
wrong rejections (in a real process each is rework or a blocked change; the model costs them at 0).

(d) Confidence: **high** for the facts; medium for the counterfactual magnitudes (later events would differ).

## 3. The crossover is two families, and one is credited to the D *role*, not the tool

**Claim attacked.** §1.3–1.4, §8 H2/H4, "ordering D < B < A < C … suggestive".

(a) Alternative: n=1 noise in 2 families plus a prompt/role effect (asking the stakeholder), reproducible by a
maintainer who is told to ask.

(b) Evidence (failing events per family, A/B/C/D): select 3/3/3/0, stock 4/0/4/0, dedup 3/3/4/4, parse 0/0/0/1, search
2/2/2/2, others 0. Family sign counts: **D vs A 2 wins, 2 losses, 5 ties; D vs B 1 win, 2 losses, 6 ties.** The
preregistered bar (≥ 6 of 8 families in the predicted direction, `PROTOCOL.md` §7) is missed by a wide margin, and D vs
B points the *wrong* way. Leave-one-family-out f\* (event metric, m=1 / m=0):

| dropped | D vs A | D vs B |
|---|---|---|
| none (report) | 116 / 31 | 552 / 139 |
| select | 265 / 68 | **never / never** |
| stock | 549 / 143 | 530 / 130 |
| select + stock | **never / never** | **never / never** |

The select win is the one the report itself (§5) says preceded any adequacy output. Stock was won equally by **B**,
a maintainer, by asking the same question. Question counts: A 2, B 6, C 9, D 11 — the discriminating variable is "did
the role ask the stakeholder", which is a prompt property, not a property of disposable implementations.

(c) Change: state in §1.3/§7 that the D-vs-B break-even disappears if select is removed and D-vs-A disappears if select
and stock are removed; give family sign counts; H4 "supported conditionally" → "not supported by the preregistered
bar; one post-hoc reading shows a crossover driven by one family".

(d) Confidence: **high**.

## 4. The m-sweep violates the preregistered model; with proofs held fixed, falling generation cost barely helps D

**Claims attacked.** §7 "if implementation becomes free"; §7 "these thresholds favor A/B"; H4.

(a) Alternative: D's cheapness at m→0 comes from scaling away *proof* work, which the protocol said to keep.

(b) Evidence. `PROTOCOL.md` §8: "implementation production cost is multiplied by m … while spec, **proof**, review
and clarification costs stay measured". `ECONOMICS.md` also promised a "proofs stay expensive" scenario; it is not
reported. `economics.py` multiplies all of I by m. The report's own H6 says proofs dominate C/D implementer work
(199 proof-file edits vs 47–66 code edits; A/B 32–42 vs 40–58). Using those edit shares as the proof fraction of I
(C/D ≈ 0.78, A/B ≈ 0.43) and holding proofs fixed: **D vs A f\* = 116 / 106 / 105 min at m = 1 / 0.1 / 0; D vs B 552 /
505 / 500.** The threshold is flat in m: "as implementation cost approaches zero" does almost nothing. Also m\* at
q = f = 0 is negative for every pair (table column): there is no crossover in m alone, which is the protocol's
"contradicts" condition for H4 ("no crossover for any multiplier ≥ 0.01") unless one adds a defect price, and with a
free defect price any workflow with fewer failures "crosses over" already at m = 1.

The report's claim that the model favors A/B (A/B intent work scaled away) is unmeasured ([INFERENCE] in ECONOMICS.md
item 4) and offset by the unmodelled scaling of C/D proofs, which is measured to be the larger term.

(c) Change: add the proofs-fixed scenario the protocol required; drop "if implementation becomes free" from §1.4 or
qualify it ("only if proofs also become free"); replace "these thresholds favor A/B" with a two-sided statement.

(d) Confidence: **high** on the protocol deviation; medium on the 0.78/0.43 proxy (edit counts, not minutes).

## 5. Cost: A/B win every family, by 2–10x

**Claim attacked.** Framing in §1.3 ("~5x", "C/D ~550–650").

(b) Evidence: total minutes per family (A/B/C/D): alloc 17/12/55/67, dedup 14/15/77/84, merge 17/15/99/116, parse
8/16/42/83, rle 17/15/88/90, search 13/14/34/35, select 8/7/59/55, stock 11/16/33/38, zbytes 8/15/76/97. A or B is
cheapest in 9/9. **Number mismatch:** §1.3 and ECONOMICS.md item 1 say "C/D ~550–650"; D is 663 (5.9x A, 5.2x B).
D's 5 untimed `recovered` replies (table column "replies not timed") make 663 a lower bound.

(c) Change: "C/D ~560–660 (+ untimed replies)"; "5–6x". (d) **high**.

## 6. Keeping intent: tacit behavior is the maintainers' strength, and D's reviewer can't see it

**Claims attacked.** H1 "supported within scope"; §1.6 frames dedup as one contrary family.

(a) Alternative: the general mechanism is that maintainers inherit undocumented behavior by default and their
reviewers read diffs; disposable implementations lose it unless someone thinks to write it down. That is a structural
property, not a dedup quirk.

(b) Evidence: dedup F tests A 6, B 6, C 15, D 15 (2.5x); D's adequacy *showed* the order freedom and the owner
accepted it (§5) — the tool did not prevent the loss. select: the first-of-ties behavior was also tacit; A/B reviewers
caught its loss from the diff (§2 above). D's reviewer packages are as large as A/B's (8,814 lines) yet contain no code
(implementation lines opened: 0). In 4 of 9 families nothing tacit was at stake (all workflows 0 failures), so
"C ≥ A in 8/9 families" is mostly ties.

(c) Change: H1 → "mixed: ties in 5 families, maintainers better where tacit behavior existed (dedup), D better only
where its owner asked (select)"; note that the A/B review mechanism caught one tacit loss that the C/D packages cannot
show. (d) **medium**.

## 7. Model artifact

One model wrote the hidden tests and FAQ, played stakeholder, and ran every role (§10). The "ambiguity" tests are the
ones a designer of *this* model judged discoverable; D's role prompt (maintain a requirements crate) induces the
questions those FAQs answer. The two discriminating outcomes (select, stock) are both "ambiguity_" tests answered by
FAQ entries. With n = 1 per cell and the same model on both sides, D's advantage may reflect prompt-to-FAQ alignment,
not a workflow property. Change: say so explicitly next to the crossover numbers, not only in §10. Confidence: medium.

---

## Ranked demands

1. **Report D's crossover under the preregistered F (failing tests, + wrong approvals)**: D never beats A or B at any m
   (D 18 vs A 15, B 11). Make economics.py's code match its docstring/ECONOMICS.md, or label event-F post hoc.
2. **Disclose that reviewer rejections had no effect** (`orchestrator.py`), and recount: A/B reviewers rejected the
   select tie defect at e3; wrong approvals at introduction A 3 / B 2 / C 5 / D 3; with "reject blocks", B 5 < D 6
   failing events. Price D's 10 wrong rejections.
3. **Run the protocol's own m-model (proofs not scaled)**: D-vs-A threshold 116 → 105 min from m=1 to m=0; remove "if
   implementation becomes free" and the one-sided "favors A/B".
4. **Downgrade H4 and the D ordering**: family sign counts D vs A 2–2, D vs B 1–2; f\* vs B is "never" without select,
   vs A "never" without select+stock; the select win preceded tool output and the stock win was matched by B.
5. **Fix the numbers and the framing of cost and H1**: "C/D ~560–660 min, 5–6x" (D 663, lower bound); A/B cheapest in
   9/9 families; H1 "mixed", with tacit-behavior loss presented as structural, not a single contrary family.
