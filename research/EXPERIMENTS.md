# Experiments (pre-registered plan, written before any result)

Written 2026-12-18 while the compiler bootstrapped, before any measurement. Results go to RESULTS.md; deviations
from this plan are recorded there with reasons.

## Hypothesis under test
H: when producing an implementation is cheap and establishing its correctness is not, a Rattle developer is better
served by (A) a review of what the contracts guarantee across a change and (B) a check that a replacement meets an
authoritative contract, than by reviewing the source diff with the existing build as the only check.

## Falsifiers (fixed in advance; adapted from review-HypothesisSkeptic / review-HypothesisAdvocate)
F1. Unknown rate: if more than 30% of functions whose contracts are in fact unchanged or strengthened come out
    "not shown" (false alarms for a reviewer), the semantic review does not reduce review work.
F2. Incorrect certification: any case in the corpus where the tool reports "follows" for a pair in which the old
    contract does not follow from the new one is a critical failure (must be fixed and re-run, and reported).
F3. Marginal value over the existing build: if every contract weakening in the mutant corpus is already rejected
    by the existing build of the crate and its in-tree consumers, A adds no detection power (only localization).
F4. Cost: if proving the replacement (proof effort) dominates and the refinement check is <5% of the end-to-end
    cost of an accepted replacement, B's contribution to the economics is negligible (report it as such).
F5. Review experiment: if agent reviewers given the semantic report do not detect more seeded breaking changes,
    or do not produce fewer false alarms, than reviewers given only the source diff + build result, A has no
    measured review benefit (agent proxy only; not a human result).

## E1. Correctness matrix (classification accuracy)
Corpus: hand-labelled pairs (old, new) on small crates, covering the 20 rows of the mission's matrix: identical;
equivalent but respelled; strictly stronger / weaker post; strictly stronger / weaker pre; incomparable; changed
helper definition; changed types; changed effects (`#[unconfined]`); changed termination (`#[total]`→ none,
crate `#![total]` dropped); changed assumptions (axioms, extern); missing proofs; unverified candidate; vacuous
spec; unsupported constructs; tactic limits; different implementations under an incomplete contract; overlapping
names across revisions; changed constants; changed transitive dependency.
Labels are written before running the tool. Metric: confusion matrix of (label, tool outcome); incorrect
certifications (F2); unknown rate (F1).
Plus every crate against itself (reflexive: expect "each follows from the other" everywhere it is not refused).

## E2. Mutant corpus (detection power vs the existing build; F3)
Mutate contracts of real crates (zlib `codec` variant headers, `tests/programs/separate/a`, the demo crate) by a
fixed rule set: drop an `ensures` conjunct; weaken `≡` to `≤`; widen a bound; add a `requires`; drop `#[total]`;
drop the crate `#![total]`; change a spec helper. For each mutant record: does `bazel build` of the crate and its
in-tree consumers fail? does `follows` (old from new) fail to show? Time of each.

## E3. Replacements by AI agents (B; F4)
Spec: the demo crate's authoritative contracts (and zlib's `inflate`/`deflate` contracts if feasible).
Condition R1 (blind): agent gets the specs, the public headers and the Rattle skill, NOT the implementation, and
must produce a verified, faster or different implementation. Condition R2 (optimizer): agent gets the original
implementation and is asked to optimize it while preserving the contract.
Record: attempts, failed builds, repair iterations, wall time, tokens/cost when the harness reports them, human
intervention, changes to assumptions, whether the agent edited a contract (and whether `follows` caught it),
final outcome of `follows` (old from new), performance (wall time on a fixed input) of old vs new.

## E4. Review experiment (A; F5)
Change set: ~8 modifications of the demo crate and `separate/a`, some correct (implementation-only, strengthening)
and some breaking (weakened ensures, stronger requires, dropped mark, changed helper). Three conditions, each
reviewer agent in a fresh context, randomised order, same instructions ("list every change that can break an
existing caller; give confidence 0-100 for each verdict"):
  C1 source diff only; C2 source diff + result of `bazel build` (pass/fail and errors); C3 C2 + `follows` report.
Metrics: detected breaking changes, misses, false alarms, calibration (Brier score on confidences), tokens/time
as reported by the agent harness. Reported as an agent proxy, not a human study.

## E5. Costs and the economic model
Measure (wall clock, this machine): build of the crate alone; `follows` both directions (generator + each bazel
build); canaries; incremental re-check after a body edit. Record lines changed (source diff) vs lines of report.
Model: total cost of one accepted replacement = c_gen (implementation) + c_proof (proofs) + c_repair + c_check
(build + follows) + c_review (reading what changed). Evaluate the preferred workflow at c_gen ∈ {measured, 50%,
10%, 1%, ~0} with c_proof, c_check, c_review held at measured values; report where the crossover lies between
"review the code diff" and "review the contract report", and which term dominates as c_gen → 0.
