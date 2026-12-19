# Phase II requirements (condensed from the assignment, by section)

1. Recover Phase I: read PR, tool, research branch, experiments, limitations, adversarial tests, demos; reproduce tests;
   record baseline commit. Re-examine conclusions (F5 review result does not settle whether a different model reduces
   review needed).
2. Thesis: specs durable, implementations replaceable; investigate advantage and failure. Don't assume specs/proofs
   cheap, specs complete, properties expressible, unspecified = bad, review eliminable, AI proofs trustworthy,
   verified = intended, generation saving = total saving.
3. Missing primitive: specification adequacy — "what could a different verified implementation legally do that I might
   not expect?" (central design objective).
4. II-A prior art (completeness, adequacy, spec/contract mutation, spec debugging, vacuity, inconsistency, under/over-
   constrained, determinacy, relational verification, hyperproperties, observational equivalence, CEGIS-refinement,
   spec mining/inference, model finding, countermodels, symbolic execution, PBT, metamorphic, distinguishing impls,
   synthesis of undesirable-but-satisfying programs, test gen from specs, requirements validation, verifying AI code,
   evaluating LLM specs; systems Dafny F* Lean Rocq Isabelle Why3 SPARK Frama-C Verus Alloy TLA+ QuickCheck Hypothesis).
   Per result: established/what dev provides/detected/undetectable/formal vs heuristic/false positives/executable
   witnesses/replacement intended/Rattle application. Classify math / tooling / Rattle / new application / combination
   / unresolved novelty.
5. II-B precise model: 5.1 satisfiability (impossible pre, impossible post for admitted input, intended partiality,
   divergence, panic, unresolved obligation); 5.2 determinacy P∧Q(x,y1)∧Q(x,y2)→y1=y2, witnesses (x,y1,y2), levels
   proven-unique / proven-multiple / concrete verified impls differ / bounded / unknown; generalize to mutation,
   ownership, effects; 5.3 observable dims (returns, arg mutation, external state, memory, ordering, duplicates, errors,
   panic, termination, external interactions, resources) — implement only what Rattle semantics justify, report
   unsupported; 5.4 intent-relative: formal facts vs declared requirements vs candidate missing reqs vs intended
   variability vs unknown; lightweight declaration of must-stay-stable vs intentional freedom, reuse Rattle constructs.
6. II-C implement (real specs, real proof machinery; standalone + integrated with replacement): 6.1 satisfiability,
   consistency, vacuity, determinacy, alternative outputs, unconstrained state, failure/termination freedom, developer
   property implication, adequacy change across revisions; audit existing vacuity/pins probes first; prefer AnTT
   obligations; external solvers only with documented trust boundary. 6.2 candidate properties R: required /
   prohibited / both permitted / no admissible behavior / unknown, with evidence; per-execution vs relational.
   6.3 witnesses: logical; concrete I/O; executable alternatives; independently verified alternatives (keep distinct).
   6.4 counterimplementations (templates, mutation, bounded synthesis, algorithm search, agents as hypotheses only; tool
   must not depend on LLM). 6.5 spec mutation testing — measure; include only if actionable. 6.6 output: concise,
   source locations, clauses, evidence type, witnesses, unknown/unsupported, detail, JSON; no % scores; no "complete".
7. Integrate: (1) obligations preserved? (2) freedom left by old spec? (3) which behaviors changed within it
   (observed differences old vs new, both satisfying contract). Proven vs observed vs unresolved. Accepted freedom
   represented and preserved across replacements; old implementation = evidence, not intent.
8. II-D evaluation corpus (deterministic, intentionally nondeterministic, accidentally incomplete, inconsistent,
   vacuous, impossible, overconstrained, incorrect-but-deterministic, mutating, partial, state-dependent, helper defs,
   changed transitive deps, unsupported constructs); held-out cases by independent agents; real Rattle examples;
   independent expected results. Measure correct/incorrect findings, missed gaps, false positives, unknown,
   unsupported, witness validity, executable witnesses, time, overhead, usefulness. Adversarial round 4 on Phase I
   follows + adversarial review of adequacy (vacuity, inconsistent assumptions, types, changed defs, quantification,
   aliasing, stale artifacts, solver results, timeouts, witness validation, reachability, possible vs realizable).
   False formal assurance = critical; keep reproducers + regression tests.
9–10. II-E main experiment: whole workflows A (conventional incremental), B (conventional verified Rattle, no new
   tools), C (disposable + follows; implementers don't see old impl; review = spec changes, assumptions, failures,
   residual risks), D (C + adequacy, counterimpls, accepted freedom, refinement, behavior witnesses); optional E hybrid.
11. Tasks: A search/selection, B transformation, C parsing/encoding, D stateful, E optimization/specialization,
   F existing Rattle code (zlib or a smaller verified component). Include tasks favoring conventional.
12. Longitudinal: change sequences (15 kinds listed); target ≥8 programs × ≥5 changes × 4 workflows, repetitions if
   possible; pilot; predeclare tasks, repetitions, budget, stopping; document shortfall.
13. Hidden intent per task (separate role): public reqs, hidden legit acceptance criteria, deliberately unspecified,
   permissible alternatives, later changes, executable acceptance tests, properties, performance. Discoverability
   labels. Outcome categories 1–7. Standardized stakeholder clarification role with same answers/costs across
   workflows. Acceptance evaluator separate.
14. Signature experiment "throw the implementation away": steps 1–12; multiple agents/strategies; then inadequate spec;
   show contract-only permits bad replacement, adequacy detects, refine once, later impls keep it. Failure causes.
15. Architecture crossover: shared abstraction vs independently generated specialized impls; few/many variants;
   local/global/mixed changes; structural algorithmic differences; strongest shared baseline; report no crossover if so.
16. Controls: real subagent inference; separate contexts; no access to other solutions/future changes/hidden tests;
   comparable budgets/models; randomize; separate roles; logs; contamination; record previous-impl inspection;
   coordinator interventions; independence; predeclared primary metrics; paired comparisons; failed/censored runs.
17. Metrics: correctness, development effort, review effort, operational, replaceability (lists). No global score;
   measured vs proxy; agent time ≠ human time; lines ≠ cognition; no invented money.
18. Economics: cost model with generation multiplier (1, .5, .1, .01, ~0); proof cheapening/expensive; spec cheaper;
   verification expensive; review/clarification dominate; high regression cost; break-evens (replacements, variants,
   horizon, generation cost), sensitivities; regions; Pareto/symbolic if needed.
19. Hypotheses H1–H7 with predeclared support/contradiction/confounders/minimum evidence/inconclusive conditions;
   classify after.
20. Counterargument group with access to results; revise if right.
21. PR engineering: measure prod/test/fixture/docs size; shrink fixtures without losing coverage or readability;
   choose A/B/C PR structure; no compiler changes/new deps; small TCB; full relevant regression after refactor.
22. Flagship demo, three acts (complete rewrite; tiny consequential change; insufficient spec → witness → refinement
   → replacement); recording + text from real output; < 90 s.
23. Update PR #1 (commits, push to feature branch, title, description, research branch, links; dependent PR only if
   needed). No upstream PR, no contacting Anthropic, no merge, no destructive history rewriting.
24. Title: choose among the given options per final implementation.
25. Description: rewrite, first person, 150–220 words main text; premise, bet, why Rattle, what's implemented, demo,
   main limitation, links; keep fork/contribution-policy statement; no overclaims.
26. Five reviewer personas (compiler maintainer, FV researcher, PL designer, skeptical engineer, agent-heavy dev);
   10 questions; address findings; verify rendered PR (branches, markdown, links, file count, artifacts,
   reproducibility, accuracy).
27. Deliverables (engineering, research incl. single entry-point report, publication) and final response answering
   questions 1–13.
28. Optimize for a credible answer, not appearance.
