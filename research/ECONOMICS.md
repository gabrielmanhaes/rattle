# Economic model: what dominates when implementations get cheap

## Model
For one accepted change to a crate (a rewrite, an optimisation, a replacement):

    C = c_impl + c_proof + c_check + c_review + c_spec / N + c_repair

| Variable | Meaning | Measured here |
|---|---|---|
| c_impl | producing the implementation | E3: 41–102 s of agent wall time for both c_impl and c_proof together, 6–9 builds |
| c_proof | loop invariants, lemmas, proof answers | (included above; the default tactic closed every goal once invariants were given) |
| c_check | building, proving, running `follows` | build 1–2 s; `follows` 11–20 s (zlib 18 s) |
| c_review | a reviewer deciding what changed for callers | agent proxy: ~2–3 min per batch of 8–10 changes in every condition (E4); for a 12,718-line diff, 70–450 lines read (E4b) |
| c_spec | writing an adequate specification once | search crate: ~10 min (spec + reference + invariants); zlib: a 500-line reference decoder plus ~20k lines of AnTT across the example (not timed) |
| N | accepted changes per specification | free parameter |
| c_repair | failed attempts, fixing proofs | E3: 0–1 real failures per run |

Units: agent wall-clock minutes for measured terms. No human time was measured, so human rates are parameters below,
never estimates presented as data.

## Scenarios (measured agent values; search crate)
Take c_impl + c_proof = 1.2 min at today's cost (k = 1), c_check = 0.3 min, c_review = 2.5 min, c_spec = 10 min.

| k (implementation cost multiplier) | impl+proof | check | review | spec/N, N = 1 | spec/N, N = 10 | share of impl+proof (N = 10) |
|---|---|---|---|---|---|---|
| 1 (measured) | 1.2 | 0.3 | 2.5 | 10 | 1.0 | 24% |
| 0.5 | 0.6 | 0.3 | 2.5 | 10 | 1.0 | 14% |
| 0.1 | 0.12 | 0.3 | 2.5 | 10 | 1.0 | 3% |
| 0.01 | 0.012 | 0.3 | 2.5 | 10 | 1.0 | 0.3% |
| → 0 | 0 | 0.3 | 2.5 | 10 | 1.0 | 0% |

(The table only scales c_impl+c_proof by k. With these values implementation is already not the dominant term at k = 1.)

## What the measurements say
1. **On this example, implementation and proof were already cheap.** A blind agent wrote and proved a binary search
   from the specification in under a minute. The expensive artifact was the specification, by a factor of ~8 at
   N = 1. As k → 0 the cost of an accepted change is c_check + c_review + c_spec/N; the specification is amortised only
   if it is reused (N > c_spec / c_review ≈ 4 here).
2. **Review is bounded by the contract surface, not the diff.** Rattle already makes callers depend only on contracts;
   agent reviewers of a 12,718-line replacement read ~1–4% of it (E4b). A rewrite's size L hardly enters c_review in
   Rattle; what enters is the number of changed guarantees K and the effort to judge whether the specification is
   adequate. `follows` replaces the judgment of K's direction by a 10–20 s check with machine-checked evidence, but in
   our agent proxy it did not lower c_review (F5).
3. **The bottleneck as k → 0 is specification adequacy.** Every check here is only as strong as the old contract
   (`find`'s contract left the returned index open; `capped`'s left its result open, which the pins probe shows).
   The economically important question becomes "is the authoritative contract strong enough to be the durable
   artifact?", which no tool in this work answers; the pins and vacuity probes only point at where it is weak.
4. **Proof cost is not uniformly cheap.** zlib's three implementations carry ~20k lines of AnTT; the faster
   decoder's proof is a simulation argument. Our agents' easy success is for loop-invariant-sized proofs; we did not
   measure an agent proving a zlib-sized replacement, so the k-scaling above should not be extrapolated to it.

## Crossover (parameterised, not measured)
A workflow that reviews the code diff costs about r_code · L; one that reviews changed guarantees costs
c_check + r_contract · K + c_spec / N. Contract review wins when L > (c_check + r_contract·K + c_spec/N) / r_code.
For Rattle, r_code · L is already capped by the language (callers see contracts only), so the practical comparison is
between reviewing changed contracts by hand (r_contract·K, which E4 shows agents do well) and checking them with
`follows` (c_check, machine-checked). The tool's economic contribution is therefore assurance and automation
(a CI gate for agent-produced changes) rather than reduced review time; we found no evidence for the latter.
