# Counter-report: spec skeptic

Thesis: in this campaign spec-first did not remove risk; it moved it into the spec owner's decisions, where the tools
saw none of it. Every discriminating outcome for D (both wins and losses) tracks whether the spec owner asked the
stakeholder; none tracks an adequacy finding. Evidence below is from the raw logs (`experiment/runs/FAMILY/WF/log.jsonl`,
"line N" = JSONL line number, 1-based), the hidden material, and `PROGRESS.md`. Both table scripts reproduce the
committed tables byte for byte (`economics.py runs`, `analyze.py runs`), so the problems are in interpretation, not
arithmetic.

## Number and claim checks (mismatches only)

| Report claim | Raw data | Verdict |
|---|---|---|
| §1.6 l.45, §5 l.130: "D's adequacy showed/listed the [dedup order] freedom" | dedup/D tools records lines 7, 17, 27, 37, 47: every adequacy run says `Other verified implementations: none of the N tried proved` (N = 158–187) and `not asked whether the contract fixes it` (`&mut`). No alternative, at any event, shows an order change | **False** |
| §1.6 l.44: A/B "kept it by inertia"; "nobody had written down" | dedup/A line 13 and dedup/B line 13: both maintainers *asked* "may `dedup` return a different order?" and got "No" (FAQ Q-order). B then turned the contract into an equality (dedup/B e3 maintainer). `public/dedup/requirements.md` req. 1: "It keeps the first occurrence of each value"; CR3: "Nothing else about `dedup` should change"; `hidden/dedup/intent.md` B2 is labelled *discoverable* | **False** |
| §1.1 l.21: v2 "C 86/99 and 113/127; the rest correct-but-weaker" | `score_v2_scorer1.md` Totals: C 86, CW 11, **I 2**; scorer 2: C 113, CW 14 + **6 extra INCORRECT rows** (`PROGRESS.md` "Corpus v2 scored") | Wrong: 2 and 6 items are INCORRECT, not CW |
| §2.1 l.64: `--behavior` marks differences accepted "only within the old contract's freedom" | Campaign tool did not: `PROGRESS.md` (rle/D e4 entry) records ACCEPTED on a difference the new function was not shown to keep (decode `[0,0]`: old None, new Some(0)); fix "deferred to campaign end" | Describes the post-campaign tool, not the one that produced §5 |
| §7 / ECONOMICS: F defined as "scored hidden acceptance tests that fail after the event, and wrong approvals" | `economics.py` prices **failing events** only (lines 54–56, 94–97); with failing **tests** D 18 > A 15 > B 11 | Model does not use its own definition (see Attack 9) |
| §10 l.193: speed/alloc/"no vectors" "rested on review" | PROTOCOL §4: C/D packages contain no implementation; 25 of 45 D reviews say they could not see it or check speed (e.g. dedup/D line 31: "The package does not include the new `dedup` implementation") | They rested on nobody (Attack 6) |
| §5 table "stakeholder questions D 11" counted as D diligence | 3 of D's 7 rounds (parse/D lines 5, 8, 12) are implementers asking how to get around the spec owner's contradictory clause | Overstates owner diligence |
| §5 omits undisclosed results | Undisclosed failures: A/B/C 6, **D 9**; the extra 3 are select/D e3–e5 `undisclosed_best_fit_unsorted_never_too_large`, caused by the D owner's new `requires sorted` | Missing, and it goes against D |

## Attacks

### 1. "D's adequacy showed the freedom; its spec owner accepted it without asking" (l.45, l.130)
(a) Adequacy never showed the order freedom. The owner wrote a blanket waiver at event 1, before any freedom was
reported. At event 3 the waiver turned a visible order change into an automatic ACCEPTED that reviewers deferred to.
(b) dedup/D line 3 (e1 owner): "`accepted::dedup` and `accepted::dedup_sorted`: any result the contract allows is fine".
Tools lines 7–47: no alternative at any event. Line 27 (e3 `--behavior`): "dedup: 18 of 40 inputs give different results
… ACCEPTED"; only 5 are listed, all tail-only. Line 28 (owner): "Every listed difference is in the returned slice past
`n`; the returned count and `items[..n]` are the same". That generalizes from 5 listed differences to all 18.
[INFERENCE] 40 inputs is exactly every list over {0,1,2} of length ≤ 3 (ADEQUACY_MODEL §6 input rule). Seven of those
(`[2,1]`, `[2,1,0]`, …) expose a sorted-order output, so the unlisted 13 very likely included order changes.
Reviewers saw the risk and still deferred to `accepted`: line 31 (e3): "the new one may sort … callers who relied on
first-seen order should be told"; line 41 (e4, approve): "They might also reorder `items[..n]`, but that order was
already left open and the `accepted` module still allows it".
(c) Replace with: "adequacy found no alternative for `dedup` (`&mut` blocks Q3; none of ~160 candidates proved). The
spec owner had waived every freedom of `dedup` at event 1. At event 3 `--behavior` flagged 18 differing inputs, all
auto-labelled ACCEPTED, and showed 5. Owner and reviewers treated the label as settling the question." Add to §10:
`accepted` is per-function and all-or-nothing (ADEQUACY_MODEL §4), so it waives future freedoms in advance.
(d) High.

### 2. The dedup loss is a spec-owner decision, not "tacit knowledge" or "a fresh implementer sorted" (l.44, l.130, H1)
(a) The C and D spec owners each read a written requirement narrowly, did not ask, and told implementers to sort. The
maintainers asked and kept the order.
(b) C owner e3 (dedup/C, README): "Suggested approach: an in-place heapsort … then one linear pass"; "The README now
also says the order of `items[..n]` is unspecified". In its notes it says the order change was not confirmed. D owner
e3 (dedup/D line 23): "sorting `items` in place and then collapsing runs is allowed". Neither asked. A and B asked
(clarifications above). The C reviewer rejected e3 *for the order* (dedup/C line 25). The D reviewer, with the
adequacy package in hand, rejected it only for speed (line 31).
(c) §1.6 and H1: say "the failure mode is spec owners narrowing a written requirement without asking". Drop
"tacit" and "inertia". H1 should count dedup as contradicted by a spec decision. The implementers followed the spec.
(d) High.

### 3. In the campaign, adequacy contributed nothing that changed any spec or outcome (H2, §1.3, §7)
(a) D's edge comes from the D owner role asking questions (as B's maintainer also did), not from tool output.
(b) Over all 39 D adequacy runs: requirement verdicts were 436 REQUIRED, 0 NOT REQUIRED / NOT SHOWN / PROHIBITED.
Alternative search: 81 "none of N tried proved", 11 "not tried" (`&mut [bool]`, alloc), and 13 OPEN. All 13 OPEN are
scratch-output freedoms (parse `used[0]` after None; rle bytes of `out` past the written prefix), which the FAQs call
irrelevant. 54 of 140 function results were "not asked" because of `&mut`. Over 45 events there was 1 spec refinement
(parse e2), and the owner says the tool missed what prompted it: "The tools only try small inputs, so they couldn't
catch it" (parse/D line 24). D's wins: select (question in turn 1, before output; conceded in §5) and stock
(clarification stock/D line 13, from the owner's own reading, before any `reserve_order` adequacy run; B's
maintainer asked the same, stock/B line 8). D's losses (search count, dedup, parse e1) were all invisible to the tool.
Without select, D has 7 failing events and B has 5.
(c) H2's campaign line: "adequacy produced no finding that led to a spec change. D's differences track whether the
spec owner asked." In §1.3 and §7, attribute the D crossover to "the D role" and not to "adding adequacy".
(d) High.

### 4. Wrong specs pass every gate before implementation (parse/D e1)
(a) The D pipeline never checks whether a skeleton is satisfiable. Unsatisfiable specs reach implementers, who burn
attempts and stakeholder questions, and the owner is never told within the event.
(b) parse/D line 3: the owner added `empty` (b"" → None) while `reads` still forced `Some 0`. It "ran adequacy only
against the old implementation". Line 4: `check spec_compiles: true`. Lines 6, 10, 13: all three implementers
diagnosed the contradiction ("no total function can meet both"). Two of them edited the public header to get through.
Clarifications on lines 5, 8, 12 came from implementers. Agent time was 406.6 s + 603.3 s + one untimed attempt.
Line 15: `refinements: 0`, `accepted: null`, so the old implementation shipped and the event fails `new_empty_rejected`.
Q1/Q2 (NO ADMISSIBLE BEHAVIOUR) exist for exactly this case, but D runs adequacy only on accepted implementations.
(c) §5: state that D runs no satisfiability check on the skeleton; that implementer failures are not routed back to the
owner; and that 1 of D's 7 failing events and 3 of its 7 question rounds come from this one spec error. Fairness: this
is 1 of 90 C/D owner events. No other implementer reported a contradictory spec.
(d) Medium-high (one case, but it shows a design gap).

### 5. The behavior check is off exactly when specs change (spec churn)
(a) Lost behavior is most likely at spec changes, and that is where `--behavior` was gated off.
(b) 26 of 39 D tools records ran no comparison (`UNKNOWN: no result counts while something besides the functions
differs`), including dedup e1/e2/e5, parse e5 (owner line 52: "the side-by-side behaviour check produced nothing"),
search e3/e4 and stock e1/e2/e5. The gate is described in PROGRESS ("Post-campaign tool change … nothing is run, so the
spec owner sees no behavior difference"). zbytes/D line 8 printed "the same on all 0 inputs run" for 4 functions, the
same vacuous reassurance PROGRESS later fixed. rle/D e4 printed ACCEPTED for a contract-breaking difference (PROGRESS).
The churn is large: D owners took 84 turns over 45 events. Spec and requirements diffs make up 5,190 of D's 8,814
package lines (59%). C's spec diff is 2,187 of 2,761 (79%). There were two full reversals (parse e5, dedup e5).
(c) §2.2: quantify "found missing" as "no behavior comparison in 26 of 39 D runs, including every reversal". H3: under
PROTOCOL §7 ("Inconclusive if review sizes dominated by spec churn"), C's package is 79% spec diff. H3 is
**Inconclusive** for C by the preregistered rule, not "Partly".
(d) High for the counts; medium for H3's reclassification.

### 6. README requirements were checked by nobody, and they produced D's wrong rejections
(a) Non-functional requirements live outside contracts. In C/D, reviewers could not see the code, so speed claims
rested on the implementer's own notes. D's "fewest wrong approvals" comes bundled with rejecting every optimization it
could not verify.
(b) 8 of D's 10 wrong rejections cite unverifiable speed: search e3 (line 32), select e3 (33), merge e5 (54), rle e3
(31), alloc e3 (33), alloc e5 (49), stock e4 (38), zbytes e3 (32). The other two (merge e1, e4) object to the spec
owner's own edits: deleted public spec definitions, and a README guarantee dropped. D owners flagged unchecked
non-functional requirements in 26 of 45 events. Hidden timing tests exist only for alloc, dedup, search and select
(`*_is_fast`, `*_is_logarithmic`). For parse e4, rle e3, merge e4–5, stock e4 and zbytes e3, nothing checked speed
[INFERENCE from test names]. Owners also invented requirements: stock/D line 3 "constant-time, no-allocation note …
is my inference" (same at line 14), which later fed the stock e4 rejection. select/D e3: the owner added
`requires sorted`; only D then fails the undisclosed unsorted-input test (e3–e5).
(c) Rewrite l.193: "no tool, reviewer or (for 5 families) hidden test checked them; reviewers saw only implementer
notes". In §5/H3, note that 8 of D's 10 wrong rejections are "cannot verify speed". Report undisclosed failures per
workflow (D 9 vs 6).
(d) High.

### 7. Freedoms are routinely settled without asking
(a) Spec-first replaces "the code does X" with "the owner decided X". The decisions are logged but not validated.
(b) search/D lines 34, 39: `count(MAX)` was spotted and the owner decided "that is a separate request". The FAQ says
`count` must return 0, so e4 and e5 fail. dedup/D line 13: `dedup_sorted` keeps 0s ("the README says so"); the FAQ
says both functions drop them (E2b/E2c), so e2–e4 fail. rle/D e2: `accepted::encode` "any valid encoding … I didn't
ask"; the hidden `ambiguity_encode_splits_long_runs_255_first` passed only because implementers chose the canonical
form. Also parse/D line 24 ("settled this myself rather than asking"), alloc/D e5 tie rule, stock/D e5 ("I didn't
ask"). Every `accepted` entry in the campaign is blanket: dedup ×2, parse ×2, rle ×2, zbytes `match_about` (the last
while `--behavior` ran 0 inputs). The rle owner's doc comment narrowed its waiver (rle/D "only the bytes of `out` past
the encoding"), but the tool still reports "any result that its contract allows is accepted".
(c) Add a table of owner decisions taken without asking, with outcomes. State that `accepted` cannot express a partial
freedom.
(d) Medium-high.

### 8. "No false assurance" is about the contract, not intent; the requirements crate restates the spec
(a) The same agent writes the spec and the requirements, and checks them against each other before running the tool,
so REQUIRED is guaranteed by construction. A complete but wrong spec gets the strongest all-clear the tool can give.
(b) Owners built `reqs` against a throwaway copy of the new spec before every tool run (dedup/D line 3, parse/D line 19,
stock/D line 3). Result: 436/436 REQUIRED. search/D line 39 (e4): "all four contracts fix their result … all fifteen
requirements are REQUIRED", yet the spec is wrong on `count`. Corpus: a08 `swap_front` (OPEN, `&mut`, no alternative
found) is scored CW by both scorers. That is the same miss class as dedup in the campaign, and owners read it as
reassurance ("nothing the stakeholder needs is left open", dedup/D lines 18, 28, 38, 48).
(c) §1.1: "0 false assurances *about what the contract says*. It cannot detect a contract that is complete but wrong,
and in the campaign every requirement written by the owner proved". Fix "rest correct-but-weaker" (2 and 6 INCORRECT).
Report the a08 class as a miss that matters in practice.
(d) Medium-high.

### 9. The economics headline depends on which failure unit is priced
(a) The ~31-minute break-even assumes a failing event costs the same no matter how many tests it fails. D's losses are
concentrated (dedup: 15 failing tests across 4 events), so pricing per event favors D.
(b) Recomputed from the logs (q = 5 min/round):

| F priced as | D vs A (m = 1 / 0.1 / 0) | D vs B |
|---|---|---|
| failing events (report) | 116 / 40 / 31 | 552 / 180 / 139 |
| failing scored tests (ECONOMICS.md term "scored hidden acceptance tests") | never | never |
| failing tests + wrong approvals (ECONOMICS.md full definition) | 194 / 66 / 52 | never |
| failing events + wrong approvals | 53 / 18 / 14 | 184 / 60 / 46 |

On the primary metric (§6.1, intent kept), D passes 935 of 953 scored tests, A 938 and B 942.
(c) §1.4 and §7: give the test-priced result next to the event-priced one, and say "under the definition of F in
ECONOMICS.md, D never beats B, and never beats A unless wrong approvals are priced too". Drop "driven by fewer residual
failures" unless the unit is stated.
(d) High (numbers are reproducible from `economics.py` inputs).

### 10. Minor
"Every C/D spec owner said so" (l.193): keyword search finds no such statement from the C owners of dedup, parse, rle or
zbytes. Soften to "most D owners, at 26 of 45 events". (Low.)

## Ranked demands

1. **Retract "D's adequacy showed/listed the order freedom" and "maintainers kept it by inertia / nobody wrote it down"**
   (l.44–45, l.130, H1). Adequacy found no alternative. The waiver was a blanket `accepted` written at e1. A/B asked
   and were told "No". The requirement was in `requirements.md` and CR3, and the C/D owners told implementers to sort.
2. **Re-state H2/§1.3: adequacy produced no finding that changed any spec in the campaign** (436/436 REQUIRED, no
   alternative relevant to any hidden test, 1 refinement in 45 events, prompted by the owner). D's wins coincide with
   owner questions, which B's maintainer also asked.
3. **Fix the economics unit**: show that pricing F as failing tests (ECONOMICS.md's own definition) gives "D never
   beats A or B"; the 31-minute figure holds only per failing event.
4. **Rewrite the README/non-functional limit**: these requirements were checked by no tool, no reviewer (no code in
   C/D packages) and, in 5 families, no hidden test. 8 of D's 10 wrong rejections come from this. Report D's extra
   undisclosed failures, which come from a spec-owner `requires`.
5. **Qualify "no false assurance" and add the spec-side failure modes to §10**: the assurance covers the contract, not
   intent; requirements are written by the spec owner; `accepted` is blanket per function. Neither the skeleton's
   satisfiability (parse e1) nor behavior across spec changes (26 of 39 D runs) was checked. Correct the corpus wording
   (2 and 6 INCORRECT items, not "the rest correct-but-weaker").
