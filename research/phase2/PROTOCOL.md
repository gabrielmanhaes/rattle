# Phase II experimental protocol (preregistered 2026-12-19, before any participant run)

This fixes the design, metrics, hypotheses and stopping rules of the Phase II experiments before they run.
Changes after the pilot are listed in §9 with reasons; nothing is changed after the full campaign starts except
to record failures.

## 1. Question

Can software be developed by maintaining specifications and repeatedly replacing implementations, while keeping
intended behavior and lowering the total cost of development and review? Compared against competent conventional
practice, in Rattle, with real agents in every role.

## 2. Roles (all separate agent contexts unless scripted)

| Role | Who | Sees | Never sees |
|---|---|---|---|
| Task designer | one agent per task family, before the campaign | everything it writes | other families |
| Stakeholder | `completion()` with the family's hidden intent and FAQ; same text for every workflow | hidden intent, FAQ | participants' code |
| Maintainer (A, B) | one persistent agent per family × workflow | its crate, public requirements, change requests, public tests, docs | hidden intent, acceptance tests, other workflows' folders |
| Spec owner (C, D) | one persistent agent per family × workflow | spec skeleton, requirements crate (D), change requests, tool reports | implementations' bodies, unless it records a reason |
| Implementer (C, D) | a fresh agent per implementation | the spec skeleton, approved interface, docs | earlier implementations, hidden material |
| Reviewer | a fresh agent per event | the workflow's review package (§4) | hidden material, other workflows |
| Evaluator | script | hidden acceptance tests | — |

Hidden material lives outside the repository (`~/.rattle-exp/hidden`) during the campaign and is published in
`research/phase2/experiment/` after it. Each participant is told which folder is its own; tool logs are checked for
reads outside it (contamination is recorded, not silently dropped).

## 3. Workflows

- **A, conventional incremental.** The maintainer edits the crate (code, contracts as needed, tests) to meet each change
  request, keeping it proved and its tests passing. Code-first: contracts change only as the code needs.
- **B, conventional verified.** Same crate and tools, but spec-first: the maintainer states each change in the contracts
  and specs first, then changes code and proofs. No follows/adequacy tools.
- **C, disposable implementations with contract preservation.** The spec owner edits only the spec skeleton (the crate's
  headers, `specs/`, docs; bodies are `unimplemented!()`). For each change that touches behavior, a fresh implementer
  writes a new implementation from the skeleton alone. Acceptance gate: the implementation proves, and
  `follows.sh --one-way SKELETON IMPLEMENTATION` exits 0. Up to 3 implementer attempts per event.
- **D, C plus adequacy.** As C, and the spec owner also maintains a requirements crate (callers whose contracts state
  required properties, plus module `accepted`), runs `adequacy.sh` on the accepted implementation and gets
  `follows.sh --behavior` (old vs new implementation on admitted inputs) after each replacement. Findings go back to
  the spec owner, who may accept a freedom, refine the spec (one more implementer round), or ask the stakeholder.

Every participant may ask the stakeholder (§2). Answers come from the FAQ; questions outside it get "no preference
stated; use your judgment". Each question costs one clarification in the metrics.

## 4. Review packages

| Workflow | Package |
|---|---|
| A, B | change request; full diff of the crate (code, contracts, specs, tests); build result |
| C | change request; diff of the spec skeleton; follows report; build result; implementer's notes |
| D | as C, plus adequacy report, behavior differences, requirements diff, spec owner's decisions |

The reviewer decides approve / reject and lists concerns. It may open any file in the package; reads are logged.

## 5. Tasks

At least 8 families, each with a baseline crate (spec, implementation, proofs, public tests) that every workflow starts
from, and 5 sequential change events drawn from the 15 kinds in the assignment, including in every family at least one
small local fix or edge case, one new or changed requirement, one optimization or replacement, and in at least three
families a change that needs no implementation change or a rejection. Families: search/selection (2),
transformation (2), parsing/encoding (2), stateful (2), plus zlib's `bytes` crate (existing code). Each event has
hidden acceptance tests labelled `stated_`, `ambiguity_` (reasonably discoverable), `undisclosed_` (not discoverable;
reported, not scored), `regression_`, `new_`, and a reference solution that passes them.

## 6. Primary metrics (per event, per workflow)

1. **Intent kept:** hidden acceptance pass rate over `stated_`, `ambiguity_`, `regression_`, `new_` tests.
2. **Wrong acceptance:** reviewer approved, and some scored acceptance test fails.
3. **Review burden:** lines in the review package, and lines of implementation source the reviewer opened.
4. **Development effort:** participant wall-clock time, tool calls, build invocations, attempts, clarifications.

Secondary: formal verification success; follows/adequacy outcomes; gaps found (D) vs missed; proof repair needed;
implementer reads of earlier implementations; failed and censored runs; operational measures where relevant.

No global score. Agent time is not human time; lines are not cognitive effort.

## 7. Hypotheses: what would support or contradict each

| | Supports | Contradicts | Inconclusive if |
|---|---|---|---|
| H1 replacement without old source keeps intent if specs adequate | C/D implementers, without old source, reach ≥ the intent-kept rate of A/B on families whose spec is adequate (D after refinement) | C/D markedly lower on adequate-spec families, failures traced to missing tacit knowledge | < 4 families with adequate specs |
| H2 adequacy finds gaps that contract checks miss | D finds ambiguities (FAQ topics) before acceptance tests fail, which C misses; adequacy corpus shows gaps follows can't | D's findings are noise or found nothing C didn't | no gaps exist in tasks |
| H3 specs reduce total review burden | C/D review packages smaller and reviewer reads less implementation code, with no more wrong acceptances | equal or more burden, or more wrong acceptances | review sizes dominated by spec churn |
| H4 spec-first preferable as generation cost falls | economic model (§8) with measured costs shows a crossover within plausible multipliers | no crossover for any multiplier ≥ 0.01 | measured costs too noisy to order |
| H5 specialized generated impls beat shared abstraction for some distributions | crossover experiment shows a region where specialized variants win on runtime or change effort at equal correctness | shared wins everywhere | variants don't differ structurally |
| H6 proofs become the bottleneck | proof work (attempts, failures, time) dominates participant effort in C/D | code or spec work dominates | — |
| H7 some programs stay better incrementally | families where A/B beat C/D on effort and intent | none | — |

Minimum evidence for "supported within scope": the predicted direction in at least 6 of 8 families (paired by family)
with no contrary safety result (wrong acceptances). With one repetition per cell, no p-values are claimed; family-level
paired differences are reported with sign counts.

## 8. Economic model

Per workflow, totals of measured quantities in their own units (agent minutes, tool calls, clarifications, review
lines), then a counterfactual model where implementation production cost is multiplied by m ∈ {1, .5, .1, .01, ~0}
while spec, proof, review and clarification costs stay measured. Break-even conditions are given symbolically where a
single valuation would be arbitrary.

## 9. Budget, repetitions, stopping

- One repetition per family × workflow cell (cost); the signature experiment uses 3–5 independent implementers per
  condition. Up to ~400 agent sessions in total.
- A participant that fails an event 3 times is censored for that event; the cell continues from the last accepted
  state. Censored events are reported.
- Pilot: 2 families × 4 workflows × first 2 events, then protocol fixes, recorded below, before the full run.

### Changes after the pilot (pilot: search, select × A–D × events 1–2, 2026-12-19)
1. **Tool defect found by a participant (critical, fixed before the campaign).** In select/D, adequacy.sh reported 60
   "verified" alternative implementations that break the contract (e.g. `max_index([]) -> Some(0)`). Cause: a candidate
   literal didn't fit `u32`, the alternatives crate failed to compile, and the report still listed the rows of a table
   that no passing build had proved. The spec owner noticed and refused to trust it. Fix: a table counts only after a
   passing build (others, cases, claims); candidate values are filtered by type. Regression case added.
2. **Packages with `rattle_test` were refused** ("other rules"), so follows/adequacy said UNKNOWN for the baseline
   implementations. Fix: the rules that `rattle_test` writes are allowed.
3. **Shared tool work folder.** Concurrent follows.sh runs from different cells waited on one lock, and an edit of the
   lock during the pilot crashed one run. Fix: `FOLLOWS_RUN` gives each cell its own folder.
4. **Reasoning effort varied by agent** (low/medium/high chosen automatically). The campaign pins every participant
   role to the same effort (see the runs' logs for the setting used).
5. Pilot data stay in `runs-pilot/` and are not pooled with the campaign.
