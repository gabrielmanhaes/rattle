# Phase II report: specification adequacy, and whether implementations can be disposable

Entry point for Phase II. Results first; methods, raw data and limits are linked from each section. Everything here
was run on the fork (`gabrielmanhaes/rattle`); nothing was proposed upstream. Agents: claude-opus-5-5 throughout;
campaign roles pinned to high reasoning effort, other agents at the harness default (stated per experiment).

Evidence words used below, kept apart on purpose:
- **proved**: a Bazel build of Rattle code passed and the function is in the theorem it proved;
- **observed**: a program ran and printed it, or an agent's logged action shows it;
- **logical values**: AnTT printed values at which a goal fails (a model of the clauses, not a run);
- **[INFERENCE]**: my reading, not checked.

## 1. Results in brief

(Filled in last, from §§3–8.)

## 2. What was built

### 2.1 `adequacy.sh`: what could another verified implementation legally do?

Model and evidence levels: `ADEQUACY_MODEL.md`. Prior art and novelty: `ADEQUACY_PRIOR_ART.md`.

For each public function the tool asks, by generating Rattle code and having the compiler prove it:
can anyone call it (Q1), can an implementation return (Q2), does the contract fix the result (Q3), which simple
inputs does `requires` admit (Q4), and — the core — **other verified implementations**: for an admitted input `x0`
and a candidate `y`, the function `if x == x0 { y } else { f(x) }` with `f`'s header; if it proves, it is a complete
implementation of the contract that differs from `f` at `x0`, and the tool runs both and prints both results (Q5).
Where the mark allows, alternatives that panic or never return at `x0` (Q6). With a **requirements crate** (ordinary
callers whose `ensures` state what the developer needs) it asks which requirements the contract implies (Q7), which a
verified implementation breaks (Q8), and which the contract rules out (Q9). `follows.sh --behavior` runs an old and a
new implementation on the proved-admitted inputs and lists differences within the old contract's freedom.

Nothing is reported as proved unless a passing build proved it; a failed proof is "not shown", never "false".

### 2.2 `follows.sh` changes

Round-4 adversarial fixes (2 critical), `--behavior`, requirement LOST detection. Attack fixtures moved from 60
directories to 60 single `.case` files.

## 3. Does adequacy analysis find real gaps, without false assurance?

(Corpus v1/v2 scores, defects found and fixed, adversarial rounds, demo.)

## 4. Signature experiment: throw the implementation away

`experiment/SIGNATURE_RESULTS.md`. S1 (search) complete; S2 (zlib bytes) (to be filled).

## 5. Workflow campaign: A (code-first), B (spec-first maintainer), C (spec owner + disposable implementers), D (C + adequacy)

Protocol: `PROTOCOL.md` (preregistered). Raw logs: `experiment/runs/FAMILY/WF/log.jsonl`. Tables: `experiment/TABLES.md`.

## 6. Architecture crossover: one shared sort vs workload-specialized sorts

## 7. Economics

`ECONOMICS.md`.

## 8. Hypotheses H1–H7

## 9. Counterarguments

## 10. Limitations

## 11. Reproducing
