# Economics of disposable implementations: model (written before the campaign's numbers; filled in after)

## Cost terms, per family, summed over its 5 change events

All terms are measured in the experiment's own units; none is converted to money.

| Term | Symbol | Measured as |
|---|---|---|
| Spec authoring and evolution | S | spec-owner agent minutes (C, D); for A/B the share of maintainer time spent on contracts is not separable, so S is folded into M |
| Implementation production | I | implementer agent minutes (C, D), maintainer minutes (A, B) — this is the term the generation multiplier scales |
| Proof production and repair | P | not separable from I in agent logs; reported jointly as I+P, with build attempts and failed attempts as proxies |
| Review | R | reviewer minutes and lines in the review package; implementation lines the reviewer opened |
| Clarification | Q | stakeholder questions |
| Tooling | T | wall time of follows.sh / adequacy.sh runs (machine time, reported separately) |
| Residual failures | F | scored hidden acceptance tests that fail after the event, and wrong approvals |

## The counterfactual

Let `m` be the multiplier on implementation production cost (1, 0.5, 0.1, 0.01, ~0). The modelled cost of a workflow
over a horizon of `n` events is

    C_w(m) = S_w + m · I_w + R_w + q · Q_w + f · F_w

with `q` and `f` the (unknown) prices of a clarification and of a residual failure in the same unit as S and R. Where
a single valuation would be arbitrary, the comparison is reported as conditions: workflow X is cheaper than Y iff

    (S_X − S_Y) + m · (I_X − I_Y) + (R_X − R_Y) + q (Q_X − Q_Y) + f (F_X − F_Y) < 0

and the break-even multiplier is

    m* = − [(S_X − S_Y) + (R_X − R_Y) + q (Q_X − Q_Y) + f (F_X − F_Y)] / (I_X − I_Y)

when `I_X ≠ I_Y`. Proof cost is scaled with `m` in one scenario ("proofs get cheaper too") and held fixed in another
("proofs stay expensive"), by splitting I+P with the proxy share of failed proof builds.

## Results

Tables: `experiment/ECONOMICS_TABLES.md` (from `experiment/economics.py runs`). One repetition per cell, 9 families x
5 events x 4 workflows, 300 agent sessions; agent minutes are wall-clock on one shared machine whose Bazel server
serializes builds, so a minute here is a unit of this campaign, not of human work. Revised after the counterargument
group (`counter/`): the first version priced only one way of counting defects, and scaled proof work with m although
§"The counterfactual" above promised a scenario where it doesn't.

| | A code-first | B spec-first maintainer | C spec owner + disposable impls | D = C + adequacy |
|---|---|---|---|---|
| S spec-owner minutes | (in I) | (in I) | 38 | 121 |
| I implementer / maintainer minutes | 100 | 111 | 509 | 524 |
| R reviewer minutes | 12.7 | 15.8 | 15.4 | 18.3 |
| T orchestrator check minutes (machine) | — | — | 114 | 93 |
| clarification rounds | 1 | 4 | 6 | 7 |
| failing scored tests, summed over the 5 events | 15 | **11** | 24 | 18 |
| events after which a scored test fails (of 45) | 12 | 8 | 13 | **7** |
| failing tests introduced (each defect counted once) | 5 | **4** | 9 | 8 |
| families still failing after event 5 (of 9) | 3 | **2** | 4 | **2** |

What the numbers say:

1. **Today (m = 1) disposable implementations cost ~5x the agent time of maintaining one** (C 562, D 663 minutes vs
   A 113, B 127). The difference is implementer time: 40–41 of 45 C/D events wrote and proved a whole new
   implementation, where a maintainer edits a few lines and proofs.
2. **No workflow beats B on defects except by one measure.** B introduced the fewest defects (4 failing tests, 3
   events) and ends with the fewest. D introduced more than A and B (8 tests in 5 events) but fewer of them persisted:
   it has the fewest events with a failing test (7) only because its defects appeared late or were fixed (parse/D
   event 1) and because select and stock never broke.
3. **The break-even depends on how defects are counted.** Priced per failing event, D is cheaper than A above 116 /
   40 / 31 agent minutes per defect (m = 1 / 0.1 / 0) and than B above 552 / 180 / 139. Priced per failing test or per
   defect introduced, **D is never cheaper than A or B at any m**. C is never cheaper than A or B under any count.
4. **If proofs stay expensive, cheaper code barely helps.** Proof work is ~75–81% of C/D implementer edits (archive
   proxy, `experiment/archive_measures.json`) vs ~42–44% for maintainers. Holding proof cost fixed, D vs A per failing
   event needs 116 / 103 / 101 minutes per defect, and D vs B 552 / 492 / 486: m hardly moves the answer.
5. **The m model flatters A and B in one way and C/D in another.** It scales A/B's intent work (inside I) with m; and
   it ignores that C/D reviewers never see code, so their speed and allocation requirements were checked by nobody
   (`counter/spec_skeptic.md`).

Conclusion for H4: **not supported.** In this data, making implementations free does not make spec-first disposable
implementations cheaper than maintaining one, unless defects are counted per failing event and priced above ~30–140
agent minutes each, with proofs also free.
