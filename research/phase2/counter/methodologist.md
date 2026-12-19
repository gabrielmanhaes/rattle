# Counter-report: methodologist

Critic angle: confounds and measurement validity in the Phase II workflow campaign, plus the parts of §1/§3/§8 that
rest on it. Every number below comes from `experiment/runs/*/*/log.jsonl` (36 cells), `orchestrator.py`,
`economics.py`, `analyze.py`, `hidden/`, `PROGRESS.md`. Both scripts reproduce `TABLES.md` and `ECONOMICS_TABLES.md`
byte for byte, so the issues below come from what the tables measure, not from arithmetic errors in them.

---

## 1. The economics crossover (§1.4, §7, H4) depends on a post-hoc choice of F

**Claim attacked.** "D beats A once a shipped defect costs more than ~31 agent minutes … C never beats A or B";
H4 "Supported conditionally for D".

**(a) Alternative explanation.** D's lower F comes from *how long* defects stayed in the code, not from *how many* it
introduced. `economics.py` counts F as "events with a failing scored test" (`events_failing`). Hidden tests never feed
back to participants, so a defect introduced at event 2 counts 4 times and one introduced at event 5 counts once.
`ECONOMICS.md` ("written before the campaign's numbers") defines F as "scored hidden acceptance tests that fail after
the event, **and wrong approvals**". The script uses neither of those.

**(b) Evidence.** Using `evaluation.results` (scored names only), I counted root-cause defects: newly failing tests,
with dedup `keeps_zero_in_order` at e5 merged into the e3 order loss.

| F definition | A | B | C | D | D vs A, f* at m = 1 / 0.1 / 0 | D vs B |
|---|---|---|---|---|---|---|
| failing events (report) | 12 | 8 | 13 | 7 | 116 / 40 / 31 | 552 / 180 / 139 |
| failing scored tests (ECONOMICS.md §terms) | 15 | 11 | 24 | 18 | **never** | **never** |
| tests + wrong approvals (ECONOMICS.md literal) | 25 | 17 | 34 | 22 | 194 / 66 / 52 | **never** |
| root-cause defects | 4 | 3 | 5 | 4 | **never** | **never** |
| root-cause defects, excluding the 2 common-mode ones | 2 | 1 | 3 | 2 | **never** | **never** |
| events introducing a new failing test | 4 | 3 | 6 | 5 | **never** | **never** |

The defect lists, from `evaluation.results`:
- A: dedup-zeros e2, search e4, select e3, stock e2.
- B: dedup-zeros e2, search e4, select e3.
- C: dedup-zeros e2, dedup-order e3, search e4, select e3, stock e2.
- D: dedup-zeros e2, dedup-order e3, search e4, parse e1.

D's whole dE = −5 against A is persistence: A's select defect runs e3–e5 (3 events) and its stock defect e2–e5
(4 events), against D's extra dedup e5 and parse e1. 7 − 2 = 5.

ECONOMICS.md also promises a "proofs stay expensive" scenario, which splits I+P by a proxy. `economics.py` does not
implement it. With the report's own edit-count proxy as the proof share (C/D 199 proof vs 47–66 code edits, about
75–81%; A/B 32–42 vs 40–58, about 36–51%) and proofs held fixed, D vs A at m = 0 needs f > ~100–109 min, not 31
[INFERENCE: proxy-based].

**(c) Change.**
- Report f* under the preregistered F (failing tests, plus wrong approvals) and under root-cause defects.
- State that under both, D is never cheaper than B, and under failing tests or root-cause defects never cheaper than A.
- Label "failing events" as exposure-weighted, and as a deviation from ECONOMICS.md.
- Replace "a shipped defect" in §1.4 with "an event-of-exposure to a defect".
- Add the proofs-fixed scenario.
- H4 → "not supported for C; for D, depends on how failures are counted (crossover only under exposure-weighted
  counting)".

**(d) Confidence:** high.

---

## 2. The review gate is inert, and the wrong-approval and wrong-rejection labels mismeasure reviewers

**Claim attacked.** "Wrong approvals: A 10, B 6, C 10, D 4" offered as a safety result for D (§1.3, H3, §5). The
phrase "events that **shipped** a failing hidden test".

**(a) Alternative explanation.** The reviewer's decision changes nothing. In `event_ab`/`event_cd`
(`orchestrator.py` ~l.455–470 and 545–553), `evaluate()` runs on the snapshot whatever the decision, and the next event
starts from that snapshot. Two consequences:
- "Shipped" includes rejected events: A 2, B 2, C 3 and D 3 rejected events still count as failing.
- `analyze.py` l.81–86 calls an approval "wrong" whenever *any* scored test fails, including failures inherited from
  an earlier event that this reviewer's diff never touched.

**(b) Evidence** (my recount from `review.result.decision` and `evaluation.results`):
- Wrong approvals where the failure is **new in that event**: A 3, B 2, C 5, **D 3**. The rest are inherited: A 7,
  B 4, C 5, D 1. On reviewer error at the moment a defect enters, D ties A.
- Total reviewer errors (wrong approvals + wrong rejections): A 14, B 10, C 13, **D 14**. D swaps wrong approvals for
  wrong rejections; it is no more accurate.
- Some "wrong rejections" were correct. dedup A1, B1 and C1 rejected code with 2 failing `undisclosed_` tests, and
  select D3 had 1. The label counts them as errors because undisclosed tests aren't scored.
- D *approved* 3 events with undisclosed failures (select D4, D5; dedup D1 approved with 2), and those are not
  counted.
- Several correct rejections of defects as they entered still count as shipped failures: A/B select e3, D parse e1,
  C/D dedup e3. If those rejections had taken effect, the persistence counts in §1 would change.
- Median review time is 15–19 s in every workflow (`review.seconds`), so "review burden" measured in package lines
  describes the orchestrator's packaging, not reviewer effort.
- "Implementation lines reviewers opened = 0" for C/D holds by construction: packages contain no implementation
  (`event_cd` parts). Reads are self-reported in the reviewer's reply, not taken from tool logs.

**(c) Change.**
- Say explicitly that review decisions did not gate shipping.
- Rename the outcome "events whose code failed a hidden test (whether or not approved)".
- Report wrong approvals on newly introduced defects (3/2/5/3) and total reviewer errors (14/10/13/14).
- Drop "fewest wrong approvals" as a D safety result.
- Treat undisclosed failures as a reason that can justify a rejection, not as noise.
- H3: the "reads less implementation code" leg is tautological, and should be marked so.

**(d) Confidence:** high.

---

## 3. The campaign has no instance of adequacy output causing a better outcome (H2 in the campaign, §1.3 "favors adding adequacy")

**Claim attacked.** "Favors adding adequacy, weakly"; H2 "Campaign: D best on failing events (7 vs 13 for C)".

**(a) Alternative explanation.** In every one of the 12 discriminating cells (select, stock and dedup × A–D), the
outcome is fully explained by whether *that one agent asked the stakeholder one question*. That depends on the role
prompt and on chance. The D spec-owner prompt alone tells the agent to "find missing requirements: refine the spec,
add a requirement, accept a freedom, **or ask the stakeholder**" (`prompt_spec_owner`, D branch). C's prompt does not.
D vs C therefore varies the tool, the requirements crate and a gap-hunting instruction together.

**(b) Evidence.**
- **select:** only D asked about ties (`clarification` 08:50, turn 1, before any tool output), and only D passes. The
  pilot select/D also asked the same question at 08:18 (`runs-pilot/select/D`), again before usable tool output (the
  pilot tool was broken, PROTOCOL §9.1). The role reproduces 2/2; A/B/C ask 0/2.
- **stock:** B asked at 08:46 and D at 09:22, both about longer orders, and both pass. D's question came while it read
  change request 2. D's e1 adequacy had found "none of the 62/70 tried proved", nothing about length. A and C did not
  ask about it, and both fail.
- **dedup:** A (08:47) and B (08:48) asked about order and were told "first-occurrence order … at every event". C and D
  never asked, and both lost the order.
- Across D's 39 `tools` records: adequacy showed verified alternatives ("Result: OPEN") only in **parse and rle**,
  where D does no better than anyone (rle tie; parse D is worst). It showed **0 alternatives in select, stock or
  dedup** (e.g. dedup "none of the 158–186 tried proved"; `&mut` functions are not asked Q3). `--behavior` ran on more
  than 0 inputs in 12 of 39 runs and showed a difference in 3 (dedup e3, e4; rle e4), each pre-marked ACCEPTED.
- After tool output the spec owner refined only once in 45 events (`event-implementation.refinements`, parse e2). Its
  own summary says "a gap they [the tools] missed".
- After dedup e2–e5 and search e4, all of which fail hidden tests, D's owner wrote "nothing the stakeholder needs is
  left open" or "the contracts leave nothing open". This is in-campaign false reassurance.
- The D owner received the adequacy report cut to its last 6,000 characters (`adequacy[-6000:]`, l.525–531). All 5
  zbytes reports hit that cap.

**(c) Change.**
- H2 campaign verdict → "no campaign evidence that the tool's output changed an outcome; D's advantage traces to
  stakeholder questions asked before or without tool findings".
- §1.3 → "favors the D *role*", not "adding adequacy".
- Generalise the select caveat in §5 to all three discriminating families.
- Report the tool-output counts above.
- Disclose the prompt asymmetry and the 6,000-character cut.

**(d) Confidence:** high.

---

## 4. Factual statements the raw data contradict

| Report text | Data | Fix |
|---|---|---|
| §1.6 "the maintainers kept it [first-occurrence order] **by inertia**" | dedup A `clarification` 08:47 and dedup B 08:48 asked exactly this, and the stakeholder answered "must keep … order of first occurrence … at every event" | "the maintainers asked the stakeholder at event 1; C/D did not ask" |
| §1.6 / §5 "D's adequacy **listed the order as a freedom**, and its owner put it in `accepted` without asking" | `accepted::dedup` is already present in D's e1 tools record, before any order change. Adequacy never showed an order alternative in e1–e5. Only `follows --behavior` at e3/e4 showed differences, already labelled ACCEPTED because of the e1 entry | "the owner accepted any result for `dedup` at e1; the tool then labelled the e3 regression ACCEPTED" (the `accepted` mechanism suppressed the signal) |
| §5 "ties in **6** families" | Full ties: alloc, merge, rle, search, zbytes = **5** (parse is D 4/5) | 5 |
| §1.3 / §8 / ECONOMICS "differences come from **3** of 9 families" | Parse is a 4th, against D (`new_empty_rejected` e1; ECONOMICS_TABLES per-family parse D = 1) | "4 families; one of them against D" |
| §10 "16 replies arrived while it was down and are counted without times" | 2 of the 16 `recovered` records (alloc D e1, rle C e1 implementers) duplicate replies already logged with time before the crash. 14 are untimed (A 2, B 4, C 4, D 4) | "14 untimed (estimated by role medians: A ~4, B ~9, C ~54, D ~38 min)". This moves D vs C dI from +15 to about −2 min, so the D-vs-C f* row is unreliable |
| §5 stakeholder questions vs economics Q | Q (rounds) misses 2 rounds that have `clarification` records: dedup A e1, parse D | Q: A 2, D 8 |
| H6 "**199** proof-file edits" for C and D alike | No script or data in the repo produces this. ECONOMICS.md says "199 edits **each**" (an identical count for C and D) | Publish the query and per-workflow counts, or drop the number |

Confidence: high (rows 1–4), medium (row 5's minute estimates), medium (H6 count unverifiable).

---

## 5. The verdict labels break the preregistered bar

**Claim attacked.** §8: H1 and H5 "Supported within scope"; H6 and H7 "Supported".

**(a)** PROTOCOL §7 defines "supported within scope" as "the predicted direction in at least 6 of 8 families …
with no contrary safety result". The report itself says the bar "is **not met** for H1–H4", yet labels H1
"Supported within scope". H1's "C ≥ A in 8/9" counts ties as support. Six or seven families are 5/5 ceilings, where
the tasks could not discriminate.

**(b)** Family sign counts (events fully passing; protocol §7 asks for sign counts, and TABLES.md gives none):

| Comparison | + | − | = |
|---|---|---|---|
| C vs A | 0 | 1 (dedup) | 8 |
| D vs A | 2 (select, stock) | 2 (dedup, parse) | 5 |
| D vs B | 1 | 2 | 6 |
| D vs C | 2 | 1 | 6 |
| B vs A | 1 | 0 | 8 |

H1's own "contradicts" criterion ("markedly lower … failures traced to missing tacit knowledge") is what dedup
shows. H1's "inconclusive if < 4 families with adequate specs" is never checked: the report never says which specs
were adequate.

H6's preregistered measure is "attempts, failures, time". Failed attempts were C 0/41 and D 3/43. The proof/code time
split "is not separable" (ECONOMICS.md). The evidence offered is an unpublished edit count, plus implementer share of
time, which includes the code.

**(c)**
- H1 → "inconclusive (ceiling; 0+/1− for C vs A)".
- H2 (campaign) → see §3.
- H3 → "partly; the C leg contradicted vs B (10 vs 6 wrong approvals)".
- H4 → see §1.
- H6 → "not measured by the preregistered quantities; suggestive".
- Add the sign-count table.

**(d) Confidence:** high.

---

## 6. Tools changed throughout the campaign, against PROTOCOL §9

**(a)** §9 says "nothing is changed after the full campaign starts except to record failures". The D treatment was a
moving target.

**(b)**
- `tool` hashes in `start` and `tools` records: **9 distinct versions** between 08:40 and 11:31 (17d6bb, 3657ba,
  8cb728, e73f87, 7bc6bb, 8b2fe8, f9b150, 5f2edd, 09a7c4). Every D cell saw 3–4 versions (e.g. alloc D: 17d6 → e73f →
  8b2f → f9b1).
- PROGRESS.md logs mid-campaign fixes:
  - the A1 critical fixes, "affects D cells from ~10:05 on";
  - the prune id bug, under which requirements "fall back to NOT SHOWN … since the admits change";
  - the `--behavior` gate, under which "nothing is run" across a deliberate spec change ("deferred").
- C's acceptance gate (`follows.sh --one-way`) changed too, but `implementation` records carry no hash, so C's tool
  version per attempt is unrecoverable.
- Early D events (select e1–e2, stock e1–e2) ran on pre-fix versions.

**(c)** In §10, state this as a protocol deviation, not a footnote. Give the per-event version table, and report D's
outcomes split before and after 10:05. Log a tool hash in C's `implementation` records in future runs.

**(d) Confidence:** high (that the tools changed); low (that it changed outcomes, given §3: tool output rarely
mattered anyway).

---

## 7. Hidden material and test design are tilted toward D, and leaked through the stakeholder

**(a)** The designers knew the tools, and the brief steered the tasks toward the tool's home ground. The stakeholder
also relayed future events, so "no campaign agent read hidden material" understates the exposure.

**(b)**
- `DESIGNER_BRIEF.md` steers designers:
  - gaps of the form "which of several matches, order of equal items … whether unrelated state may change", which is
    exactly adequacy's Q3/Q5 territory;
  - "Prefer parameter and result types **the tools support**";
  - designers point at `tools/follows/demo/linear`;
  - each `events.md` predicts the winning workflow (e.g. dedup: "D may find G3 through adequacy").
- FAQs are cumulative across events (dedup faq l.12–39 "from e4 on…", "e5: …"; alloc faq l.4 "from event 5 on").
  Answers given at e1/e2 previewed later change requests: dedup A at 08:47 got the e3 and e5 rules, alloc C at 08:57
  got "from event 5 on … best fit as described in change request 5". So hidden future requirements reached
  participants in proportion to how much they asked: A 2, B 6, C 9, D 11 questions.
- The stakeholder answered through `completion()` with no pinned model (`stakeholder()`).
- Two `ambiguity_` gaps labelled "reasonably discoverable" were found by **none** of the 36 agents. dedup_sorted
  zeros fails e2–e4 in all 4 workflows; search `count_ignores_deleted_slots` fails e4–e5 in all 4. These common-mode
  failures make up 5 of A's 12, 5 of B's 8, 3 of C's 13 and 3 of D's 7 failing events. The discoverability labels are
  the designer's judgment (same model family) and fail an empirical check.

**(c)**
- Disclose the brief's tool-oriented steering and the designers' predictions, and report how often each prediction
  came true.
- Reclassify ambiguity tests that no workflow discovered, or report them separately.
- Restate the contamination claim: "no participant read hidden files; the stakeholder relayed FAQ entries about
  future events".
- Rebuild FAQs per event in future runs.

**(d) Confidence:** medium for bias toward D (direction plausible, size unknown); high for the leak.

---

## 8. Smaller measurement-validity issues

- **One model, one repetition (§10 disclosed, impact understated).**
  - Section 3 shows that the outcome hinges on whether an agent asks a question, which is a stochastic model
    behaviour. With N = 1 per cell, the D-vs-A family split is 2+/2− and carries no information.
  - PROGRESS.md l.17 says "task/reviewer subagents fall back to claude-fable-5-2 / own model; disclose". No log record
    carries a model field. The §0 claim "All agents were claude-opus-5-5" is therefore unverified [INFERENCE], and
    the report should cite evidence or carry the PROGRESS caveat.
  - Confidence: medium.
- **Bazel contention.** At the midpoint of each maintainer turn, at least 15 cells were active (mean 18). C/D turns ran
  at a mean of 16 / 14 active cells. Implementer seconds do not correlate with concurrency (r = −0.16). So contention
  probably does *not* explain C/D's ~5x, and if anything it inflates A/B. The real issue is that minutes are
  wall-clock of agents polled at 10 s granularity (`converse` sleeps 10 s; spec-owner decision turns cluster at
  10.1 s). Protocol §6.4 metrics (tool calls, build invocations) are missing from the tables. Report them, since
  they don't depend on load. Confidence: low that contention biases the ratio; medium that minutes are a poor unit.
- **Corpus "held-out" (§1.1, §3).** The v1 scoring of the same 24 crates found the 10 false assurances that drove the
  v2 fix ("found by corpus scoring v1 … → requirements_rounds", PROGRESS.md), and wording was fixed again after v2
  scoring. v2's "0 FA, 0 M" is therefore measured on the corpus the tool was tuned on. Further caveats:
  - the scorers ran at "low" effort, with the same model as the ground-truth writers;
  - the two scorers scored different item sets (99 vs 127).

  Drop "held-out" for v2, or score a fresh corpus. Confidence: high.
- **Package lines (H3).** D's packages include adequacy and behavior reports of up to 6,000 characters each, so D's
  "8,814 lines" mostly measures tool verbosity. Confidence: medium.

---

## Ranked demands

1. **Recompute and restate the economics (§1.4, §7, H4).**
   - Report f* under the preregistered F (failing tests + wrong approvals) and under root-cause defects (A 4, B 3,
     C 5, D 4). Under these, D is never cheaper than B, and under failing tests or root-cause defects never cheaper
     than A.
   - Label the "failing events" F as exposure-weighted, and as a deviation from ECONOMICS.md.
   - Add the promised proofs-fixed scenario, where f* at m = 0 is ~100 min, not 31.
   - Downgrade H4.
2. **Disclose that review decisions did not gate shipping, and fix the review metrics.**
   - Wrong approvals on new defects: A 3 / B 2 / C 5 / D 3.
   - Total reviewer errors: 14 / 10 / 13 / 14.
   - Drop D's "fewest wrong approvals" as a safety result.
   - Rename "shipped".
3. **Withdraw the campaign half of H2 and "favors adding adequacy".**
   - All 3 discriminating families are decided by whether one agent asked one stakeholder question. In none of them
     did tool output come before the decision or contain the relevant gap. Adequacy showed 0 alternatives in select,
     stock and dedup. There was 1 refinement in 45 events, and it was not tool-driven.
   - Disclose the D-only "ask the stakeholder / find missing requirements" prompt.
4. **Correct the factual errors.**
   - dedup "by inertia": A and B asked.
   - "adequacy listed the order as a freedom": `accepted::dedup` was set at e1, adequacy never showed the order, and
     behavior pre-labelled it ACCEPTED.
   - "ties in 6 families": 5.
   - "3 of 9 families": 4, with parse against D.
   - "16 untimed": 14.
   - Publish the source of the "199 proof edits", or drop it.
5. **Apply the preregistered §7 bar and report §9 deviations as such.**
   - Relabel H1 inconclusive and H6 not measured, with sign counts (D vs A 2+/2−/5=).
   - State the 9 tool versions mid-campaign, and C's unlogged gate version.
   - State the FAQ leak of future events via the stakeholder.
   - State the tool-steered designer brief.
   - Drop "held-out" for corpus v2.
