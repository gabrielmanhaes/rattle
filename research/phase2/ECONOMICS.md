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
(filled in from `analyze.py` output after the campaign)
