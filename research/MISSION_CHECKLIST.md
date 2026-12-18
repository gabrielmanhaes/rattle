# Mission requirements (condensed from the original assignment, section by section)

1. Premise/question: which PL/SE design decisions become preferable as implementation cost → 0 while correctness/
   understanding cost stays significant? Hypothesis: specification becomes the durable unit; implementations
   replaceable. Treat as hypothesis to test, not assume.
2. Two contributions, one coherent workflow: (A) Semantic Diff — understand changes in semantic guarantees
   independently of implementation changes; (B) Disposable Implementations — replace implementations without losing
   the authority of the original spec or silently weakening guarantees. Central demo question: "If an AI agent
   rewrites an entire implementation, what does the human actually need to review?" — must be materially better
   than reading every modified line for at least one realistic class of programs.
3. Repo etiquette: inspect repo, README, license, contribution policy, AGENTS.md; record exact upstream commit;
   work in user's fork, dedicated branch (e.g. research/semantic-review); never push to Anthropic; focused commits;
   PR only against own fork; separate research artifacts from minimal production contribution.
4. Phase I deep source investigation (frontend, AnTT, compiler/MIR semantics, examples incl. zlib/exprc/ray tracer,
   build/test workflow with measured build times, failures, resource needs). Output: concise source investigation
   report with architecture map, files/symbols, commit refs, end-to-end traces, existing/missing capabilities,
   extension points, TCB, limitations, recommended boundaries. Every assertion grounded in repo evidence.
   Must keep distinct: equal specs, equal proof obligations, preserved guarantees, behavioral refinement,
   observational equivalence, identical executable behavior.
5. Phase II prior art (semantic differencing, relational verification, SymDiff, Alive2, API compat tools,
   refinement/behavioral subtyping, Dafny/F*/Lean/Coq/Isabelle/Why3/SPARK/Frama-C/Verus/Kani/Prusti/Creusot/
   LiquidHaskell/Eiffel/JML, replaceable implementations, synthesis, PCC, AI-assisted verification). Primary sources;
   per-item analysis; classify established / applied / poor-ergonomics / novel combination / novel research /
   unresolved. No novelty overclaims.
6. Phase III design review with separate agents (for, against, simplest, native compiler, strongest alternative,
   unsoundness, maintainer objections); answer the 10 questions; consider strategies A–F; document decision.
7. Contribution A: working semantic diff on real Rattle programs/contracts/artifacts. Distinguish implementation-only,
   contract-preserving, equivalent, stronger/weaker guarantees, relaxed/strengthened preconditions, added/removed
   assumptions, effects, termination, failure behavior, added/removed public decls, incompatible interfaces,
   unresolved obligations, unknown. Mathematically justified obligations generalized to Rattle's real logic
   (mutable state, ownership, effects, termination, etc.). Equivalence needs both directions; one-way vs strict;
   timeout ≠ counterexample; syntactic ≠ semantic; unchanged contract ≠ behavioral equivalence. Assurance levels;
   independently checkable evidence; never present heuristics/tests/LLM judgments as proofs; never silently downgrade
   failures. Transitive dependency sensitivity (helpers, imports, types, constants, axioms, config, trusted decls) or
   explicit unknown. Counterexamples where practical, logical witness vs reachable execution distinguished. Output
   designed around what is truthfully established; machine-readable output; stable exit codes.
8. Contribution B: authoritative spec retains authority across replacement; workflow steps 1–9 (establish spec,
   associate impl, verify, introduce different impl, check against original spec, detect silent spec change, inspect
   assumptions/unresolved obligations, select/adopt, retain/restore). Reject weakened guarantees, strengthened caller
   obligations, new axioms, changed trusted assumptions, unsupported reasoning, missing proofs, failed checks,
   incompatible interfaces, extra effects, termination changes. No new escape hatch; dry-run; failed replacement
   leaves original intact. Multiple algorithmically different implementations of one spec, with measured benefit.
   Real AI-assisted replacement: one blind agent (spec only), one optimizer agent (with original); record attempts,
   failed obligations, repair iterations, generation/verification time, human intervention, assumption changes,
   final assurance. Tool provider-independent.
9. Integrate A and B into one workflow; reuse infrastructure.
10. Demonstrations Cases A–I: complete rewrite (flagship), almost-invisible breaking change, improved guarantees,
    restricted inputs, hidden semantic change via referenced definition, underspecified behavior (limits),
    changed assumptions, failed verification, existing substantial example (zlib first).
11. Testing & adversarial evaluation: unit/integration/E2E/positive/negative/regression/cross-revision/dependency/
    unsupported/diagnostic/exit-code/determinism tests; 20-row correctness matrix; independent adversarial agents;
    any incorrect certification → reproducer, root cause, fix, regression test. Run upstream regression suites.
12. Experimental evaluation vs competent baselines (ordinary review, existing verification, competent manual
    workflow, new workflow); measured quantities (effort, times, review surface, accuracy, unknown rate, incorrect
    certification rate...); blinded agent review experiment (source diff vs +verification vs +semantic review);
    economic model across implementation-cost levels with crossover; report negative results.
13. Engineering quality: maintainer-style review; small, non-invasive; separate experimental infra; stacked commits.
14. Flagship one-minute demo, reproducible, real outputs only; text demo for PR.
15. PR: curiosity-but-accurate title, 150–250 word first-person description, one example, what is formally
    established, one limitation, reproduction; reviewed by 4 persona agents; 1 recommended + 2 alternative titles;
    push to fork & open PR there (not upstream).
16. Deliverables: implementation + tests + docs; SOURCE_INVESTIGATION, PRIOR_ART, DESIGN_DECISIONS, ASSURANCE_MODEL,
    EXPERIMENTS, RESULTS, LIMITATIONS; demo; PR package; executive summary with recommendation.
17. Standards: real source, real builds, real verification, real inference, primary sources, record failures, no
    fabrication, no untrusted shortcuts, test ≠ proof, preserved contract ≠ identical behavior, failed search ≠
    counterexample, no unsupported novelty claims, don't stop at first demo, don't abandon either capability.
