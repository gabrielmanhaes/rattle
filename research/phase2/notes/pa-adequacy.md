# Prior art: specification adequacy, vacuity, spec mutation, spec testing, LLM-spec evaluation

Scope: Phase II question "what could a different verified implementation legally do that I might not expect?"
Evidence tags: **[R]** relevant sections of full text read; **[D]** official docs / repo README read; **[A]** abstract or
landing page only; **[C]** known only through a citation in another paper, not opened. [INFERENCE] marks my reasoning.

Notation: precondition P(x), postcondition Q(x,y). Questions of Phase II: satisfiable P; consistent/vacuous contract;
determinacy ∀x,y1,y2. P(x)∧Q(x,y1)∧Q(x,y2) → y1=y2; candidate property R is required (P∧Q⇒R), prohibited (P∧Q⇒¬R),
both permitted (P∧Q∧R and P∧Q∧¬R both satisfiable), none (P∧Q unsat), unknown.

## 1. Closest prior art (full entries)

### 1.1 DafnyCert — certificates of specification strength/weakness (Silva, Amaral, Martins, Mendes, arXiv 2611.15548, Nov 2026) [R]
https://arxiv.org/abs/2611.15548
- **Established.** Defines strong (X_P≠∅, |A_S(x)|=1 for all admissible x), weak (some |A_S(x)|>1), vacuous
  (X_P=∅), infeasible (some A_S(x)=∅) (§2.1, Def. 2.1). *Strong certificate*: a harness calling M twice on equal
  inputs and asserting equal outputs (returns **and** modifies-frame post-state); since Dafny sees calls only through
  the contract, verifying it proves exactly the determinacy formula (§2.2, VC(S), Prop. 2.4). *Weak certificate*: a
  MutDafny mutant M′ that verifies against the unchanged contract plus a Hypothesis-found input x0 with M(x0)≠M′(x0),
  confirmed by `dafny run`. Validator rejects `assume`, `{:axiom}`, `{:verify false}`, checks template byte-identity,
  appends `assert false` as non-vacuity probe (V1–V7). 91.3% of 3,910 benchmark methods certified; labels disagree with
  the benchmarks' human labels for 16.3%.
- **Developer provides.** Nothing beyond the verified method; optional ghost proof augmentation Π for the harness.
- **Detects.** Output non-determinacy of the contract (including frame state), with an executable divergence.
- **Undetectable.** Deliberate non-determinism (assumes M deterministic; randomized algorithms out of scope, §2.1);
  whether the unique output is the *intended* one (a strong wrong spec passes); weakness not reachable by the 40+9
  mutation operators; vacuity only "detected, not ruled out" (solver incompleteness, §2.2).
- **Formal vs heuristic.** Both certificate kinds are re-checkable by Dafny; the search (mutation, PBT) is heuristic;
  fallback mutation score is explicitly heuristic.
- **False positives.** Excluded by construction: a weak certificate is a verified M′ plus a concrete run. Uncertified
  methods stay uncertified, never mislabeled.
- **Executable witnesses.** Yes (x0, M(x0), M′(x0)) and the alternative M′ itself.
- **Replacement intended?** No — benchmark labelling. But a weak certificate *is* a verified replacement that differs.
- **Rattle.** Phase I fork's `follows --probe pins` (`rattle/tools/follows/src/restate.rt:197-199`: two calls,
  `prove! { first ≡ second }`) is the same harness, and `--probe requires|returns` (`prove! { ⊥ }`) is V5. Gaps vs
  DafnyCert: `pins` only for "repeatable" signatures (no `&mut`, `inventory.rt:323-353`), so post-state determinacy is
  missing; no weakness certificate (no M′, no executed divergence).

### 1.2 IronSpec (Goldweber, Yu, Vakil Ghahani, Kapritsos, OSDI 2024) [R]
https://www.usenix.org/conference/osdi24/presentation/goldweber
- **Established.** Three techniques for Dafny specs. (a) *Automatic Sanity Checker*: AST-only flags — HIGH: no
  postcondition depends on any input / constrains any output; MED: only part of the output constrained; LOW: only part
  of the input used (Table 1). (b) *Spec-Testing Proofs*: lemmas over concrete values — Usefulness (expected-valid
  input satisfies P), Correctness (expected-invalid output violates Q), Provability, and Counterexample STPs; a failing
  STP is first negated, and a proof of the negation is a confirmed spec bug (§4.2). (c) *Automatic Spec Mutation
  Testing*: mutate the spec (AOR, LOR, ROR, …, set/heap operators), discard mutants the verifier proves equivalent or
  weaker (`IsAtLeastAsWeak` lemma, at top-level predicate, not sub-expression), discard mutants that make the spec
  vacuous along the full call path, re-run the full proof; survivors ("alive") are *stronger* specs that the existing
  implementation also meets; survivors ordered in a strength DAG, only roots shown (§4.3). Ten spec bugs in six
  real-world verified systems.
- **Developer provides.** STPs (manual); intent as final oracle for alive mutants.
- **Detects.** Spec weaker than the current implementation (alive stronger mutant); unconstrained outputs/fields (MED
  flags found bugs where unconstrained sub-fields let "a different implementation update the remaining unspecified
  fields arbitrarily", §5); vacuity introduced by mutations.
- **Undetectable.** Weakness not expressible by one syntactic mutation; cases where implementation and spec are wrong
  together; anything the existing implementation doesn't already do better.
- **Formal vs heuristic.** Filtering and alive-ness are proofs; the meaning of "alive" is a hint. Authors: "human
  intuition is always the final oracle".
- **False positives.** Reported and discussed: ghost state, "spec bloat", and intended abstraction produce alive
  mutants that are not bugs (§5.3).
- **Executable witnesses.** No; STPs are proofs over concrete values; counterexample implementations written by hand.
- **Replacement intended?** Partly: motivation explicitly includes "a too-weak spec could allow for a buggy update to
  the implementation" (§3).
- **Rattle.** Mutate `ensures` clauses, discard by AnTT-proved implication (exactly Phase I's follows question run
  between spec variants), re-prove the impl. "Alive mutant" = a strengthening the current implementation satisfies =
  a candidate *accepted-freedom declaration or missing requirement*. ASC flags are syntactic and cheap over Rattle
  clause ASTs (which result fields/`x.new` never appear in any clause).

### 1.3 Lahiri, symbolic testing of specifications (FMCAD 2024) [R]
https://arxiv.org/abs/2406.09757
- **Established.** Given I/O tests T, a postcondition φ is *correct* if the verifier proves
  `{true} x:=i; y:=o {φ}` for each test, and *complete* (graded) as the fraction of output mutations o′≠o (5 per
  input) for which that triple fails. Matches human STRONG/WEAK labels on MBPP-DFY; found specs labelled STRONG that
  are weaker than the precise one (SharedElements: `==>` instead of `<==>`). Appendix B rejects the determinacy
  variant `{x==i ∧ φ(x,y)} skip {y==o}` because it scores imprecise-but-strong specs 0 and wrongly penalises specs
  that legitimately admit several outputs ({[4,5],[5,4]}).
- **Developer provides.** Validation tests (intent proxy).
- **Detects.** Outputs permitted at tested inputs that the tests say are wrong.
- **Undetectable.** Anything outside tested inputs; mutants not generated; quantifier-heavy specs where verifier fails.
- **Formal vs heuristic.** Per-triple proofs; failure is treated as refutation only because the passing sibling
  triple differs by one constant (stated as a conjecture).
- **False positives.** Mutant output that is also correct (permitted non-determinism) counts against completeness.
- **Executable witnesses.** The (i, o′) pair is concrete; no implementation.
- **Replacement intended?** No.
- **Rattle.** Directly adoptable as a *candidate-property* oracle: emit `prove!` goals of Q at closed (x,y) and
  evaluate by `refl`/`antt nf`. Appendix B is the clearest published warning that determinacy must be paired with a
  declaration of intended freedom (Phase II §5.4).

### 1.4 nl2postcond (Endres, Fakhoury, Chakraborty, Lahiri, FSE 2024) [R, sections 1–3]
https://arxiv.org/abs/2310.01831
- **Established.** Test-set correctness plus *bug-completeness-score*: fraction of LLM-generated code mutants (kept
  only if they fail some test, deduplicated by failing-test set) on which the postcondition evaluates false on some
  test input (§2.1.2). Generated postconditions caught 64 historical Defects4J bugs.
- **Undetectable / caveats.** Requires executable postconditions and a test suite; "killed" is relative to test inputs.
- **Replacement intended?** No; but mutants = plausible wrong replacements.
- **Rattle.** Mutants that verify against the Rattle contract but fail a hidden test are counterimplementations with
  executable divergence; Rattle can additionally *prove* the mutant against the contract, which nl2postcond cannot.

### 1.5 Implementation-mutation spec assessment: MutDafny (arXiv 2511.15403) [A]; verus-spec-check [D]
https://arxiv.org/abs/2511.15403 · https://github.com/verus-lang/verus-spec-check
- MutDafny: 40 operators (30 adapted, 10 from Dafny bug-fix commits); a mutant that still verifies "may indicate a
  weakness"; 794 programs, five weak real-world specs found after manual triage. DafnyCert reports many equivalent
  mutants (§7) [R in DafnyCert].
- verus-spec-check (Verus project, active Dec 2026): `#[vcheck]` turns Verus functions, assertions, axioms and
  `assume_specification` into proptest / libFuzzer (Bolero) / Kani harnesses; `#[vcheck_cov_mutate]` mutates the body
  and reports which mutants the contract kills; `#[vcheck_cov_fuzz]` reports implementation branches unreachable under
  the precondition. Stated uses: testing soundness of assumed specs/axioms, completeness of top-level specs, concrete
  counterexamples to VCs before proving.
- **Formal vs heuristic.** Both are testing over executable spec fragments; a "surviving" mutant is not proved to
  verify (verus-spec-check) [INFERENCE from README: kill is checked by running the contract].
- **Rattle.** Closest tooling in a Rust-dialect verifier; the difference available to Rattle is that survival can be
  *proved* (re-run the compiler's goals on the mutant), as MutDafny/DafnyCert do for Dafny.

### 1.6 Deductive vacuity / inconsistency detectors
| Tool | Mechanism | Detects | Completeness | Source |
|---|---|---|---|---|
| Dafny 4.4 proof dependencies [D] | SMT unsat cores per goal | goal proved without using the goal (contradictory assumptions / unreachable); `requires`/`assume` never used; statements unused by any proof ("unconstrained by verification") | Cores not minimal ⇒ may miss cases; ~30% overhead | https://dafny.org/blog/2023/10/27/proof-dependencies/ |
| Frama-C/WP smoke tests (TAP 2024) [A + manual snippet] | try to prove `false` at requires / loop entries / paths | inconsistent requirements, dead code; "False if reachable" status | "not complete and is similar to testing" | https://link.springer.com/chapter/10.1007/978-3-031-72044-4_4 |
| GNATprove `--proof-warnings=on` [D] | prover per potential warning (~1 s each) | precondition/postcondition/`pragma Assume` always False; unreachable branch/code | "not guaranteed to be complete" | https://docs.adacore.com/spark2014-docs/pdf/spark2014_ug.pdf (§7, warnings table) |
| Doomed program points (Hoenicke, Leino, Podelski, Schäf, Wies, FM 2009) [A] | prove that every execution through a point fails | inconsistent code/specs | abstract (snippet): fully automatic, without false alarms | https://jochen-hoenicke.de/docs/hlpsw09-fm.pdf |
- **Rattle.** Phase I `--probe requires|returns` is the smoke test. Missing: per-clause *redundancy* (which
  `requires` clause or helper lemma no proof used) — AnTT has no unsat cores [INFERENCE: none reported in
  `research/notes/src-antt.md`]; approximation: drop one clause, re-prove (k extra builds). Redundant `requires` =
  freedom the caller gives that the implementation never needs = a *candidate over-constraint*.

### 1.7 Counterexample validation and proof-failure classification
- **Why3 giant-step RAC** (Becker, Belo Lourenço, Marché, F-IDE 2021) [D: `Check_ce` API] —
  https://arxiv.org/abs/2108.02967 , https://why3.org/api/Check_ce.html . Runs the solver model under normal RAC and
  *giant-step* RAC (callees and loops replaced by their contracts, values from the model). Verdicts: `NC`
  (non-conformity: program violates its annotation), `SW` (sub-contract weakness: some callee/loop contract too
  weak), `NC_SW`, `BAD_CE`, `INCOMPLETE`.
- **StaDy / Frama-C** (Petiot, Kosmatov, Botella, Giorgetti, Julliand, TAP 2016 / FAoC 2018) [A] —
  https://arxiv.org/abs/1508.01691 . Test generation (PathCrawler) classifies proof failures into non-compliance,
  contract weakness of a callee or loop, or prover incapacity, with a concrete counterexample.
- **SPARK counterexamples** [D] — GNATprove checks cvc5 counterexamples by RAC by default
  (`--check-counterexamples=on`), drops those that don't point to a real problem, may substitute fuzzed extreme
  values; `--ce-steps` makes them deterministic (UG §7.2.8).
- **Relevance.** These are the established answer to "is this witness real?" — exactly the distinction Phase II
  needs between *logical* witness, *concrete I/O*, and *executable* witness. **SW is the per-callee version of
  adequacy**: the caller's proof fails because a callee's contract permits behaviour its implementation doesn't have —
  in replacement terms, a future verified callee could legally do it.
- **Rattle.** AnTT already grades its witnesses (`src-antt.md` §3.3): `grind` values are kernel-checked closed values
  for the posed goal (opaque calls free), `omega` values are over atoms and may be spurious, `grind_qf` relative to
  unknowns, `BoundMet` is not a refutation. Missing is the second, *execution* check: decode the values, run the
  Rust function (or `antt nf` the spec function) and classify NC / SW / spurious. Giant-step = evaluate with callee
  results chosen from their `ensures`, which is what a counterimplementation of the callee would return.

### 1.8 Required / permitted classification: RAT (Bloem, Cavada, Pill, Roveri, Tchaltsev; CAV 2007; FBK/TU Graz) [D]
https://es.fbk.eu/index.php/tools/rat/ · RATSY (CAV 2010) https://dl.acm.org/doi/10.1007/978-3-642-14295-6_37 [A]
- **Established.** For PSL requirement set R: *assertions* A (should be entailed by R — "strict enough") and
  *possibilities* P (should be compatible with R — "permissive enough"); plus realizability (an implementation exists
  for all environment behaviours) and interactive inspection of satisfying traces.
- **Mapping.** Assertion ⇒ Phase II "required"; possibility ⇒ "permitted"; an assertion that fails *and* whose
  negation is a possibility ⇒ "both permitted" (the gap). Realizability ⇒ "no admissible behaviour" detection.
  This is the direct ancestor of Phase II §6.2; it is for temporal hardware requirements, not code contracts.
- **Rattle.** Developer writes `assert`-style candidate R as a spec function; tool emits two goals `P∧Q⇒R` and
  `P∧Q⇒¬R` per function; refutations give witnesses of the other side.

### 1.9 Model-checking vacuity and coverage (formal, finite-state)
- Beer, Ben-David, Eisner, Rodeh, *Efficient detection of vacuity in temporal model checking*, FMSD 2001 [A] —
  https://doi.org/10.1023/A:1008779610539 ; Kupferman & Vardi, *Vacuity detection in temporal model checking*, STTT
  2003 [A] — https://link.springer.com/article/10.1007/s100090100062 : a passing formula is vacuous if some
  subformula can be replaced (by ⊥/⊤) without changing the result; produce "interesting witnesses".
- Chockler, Kupferman, Vardi, *Coverage metrics for temporal logic model checking*, FMSD 2006 [A] —
  https://link.springer.com/article/10.1007/s10703-006-0001-6 : a state/signal is covered if mutating the *design*
  there makes the property fail — implementation mutation as specification completeness, two decades before
  MutDafny.
- Kupferman, Li, Seshia, *A theory of mutations with applications to vacuity, coverage, and fault tolerance*, FMCAD
  2008 [R abstract+intro] — https://sites.bu.edu/depend/files/2017/02/mutations-fmcad08.pdf : vacuity = spec
  mutation, coverage = implementation mutation, unified with orders on mutations (cf. IronSpec's strength DAG).
- Black, Okun, Yesha, *Mutation operators for specifications*, ASE 2000 [A] —
  https://www.nist.gov/publications/mutation-operators-specifications .
- **Rattle.** Clause-level vacuity: replace each `ensures` clause (or conjunct) by `true`, re-prove callers; a clause
  whose removal breaks no dependent proof is unused *by current dependents* (not "unneeded"). Replacing a `requires`
  conjunct by `true` and re-proving the implementation finds over-constraining preconditions (the analogue of
  Dafny's redundant-assumption warning).

### 1.10 Requirements vacuity and rt-inconsistency: Hanfor / Ultimate (Freiburg, Bosch)
- Post & Hoenicke et al., *Vacuous real-time requirements*, RE 2011 [R def.] —
  https://test.jochen-hoenicke.de/docs/php11-re.pdf : a requirement is vacuous in a set if equivalent to a simpler
  requirement in the context of the others ("if A then B" with "not A").
- Langenfeld et al., *Scalable analysis of real-time requirements*, RE 2019 [A] —
  https://swt.informatik.uni-freiburg.de/staff/langenfeld/resources/langenfeld-dietsch-westphal-hoenicke-scalable-analysis-of-realtime-requirements.pdf ;
  Hanfor docs https://ultimate-pa.github.io/hanfor/introduction/index.html [D]: consistency, rt-consistency
  (a set can be consistent yet force a future violation), vacuity, redundancy.
- **Rattle.** "Vacuous in context" is the precise notion for a clause made trivial by *another* clause (e.g. a
  `requires` that makes an `ensures` implication's antecedent false). rt-inconsistency is the analogue of a `requires`
  that a caller can meet but after which `ensures` is unsatisfiable (Phase I `returns` probe).

### 1.11 Model finders and PBT inside provers
| System | What it gives | Witness kind | Notes |
|---|---|---|---|
| Isabelle Nitpick (Blanchette & Nipkow, ITP 2010) [R abstract] https://www.tcs.ifi.lmu.de/staff/jasmin-blanchette/itp2010-nitpick.pdf | finite models (Kodkod/SAT) for HOL conjectures incl. (co)inductive types | genuine vs potentially spurious (approximates infinite types; has unsound mode) | standard way to test a conjecture before proving it |
| Isabelle Quickcheck (Bulwahn, CPP 2012) [A] https://link.springer.com/chapter/10.1007/978-3-642-35308-6_10 | random, exhaustive, symbolic testing via code generation | concrete | "uncovers faulty specifications and invalid conjectures" |
| Rocq QuickChick [D] https://softwarefoundations.cis.upenn.edu/qc-current/QuickChickTool.html | PBT; `(*! *)` / `(*!! name *)` **mutants** of definitions to check that properties catch planted bugs | concrete | mutation testing of *properties* by mutating the implementation |
| Lean Plausible [D] https://github.com/leanprover-community/plausible | `plausible` tactic: random counterexamples with shrinking | concrete | VERINA uses it for spec evaluation, with "unknown" when neither decide nor PBT settles |
| Alloy; Torlak, Chang, Jackson FM 2008 [R abstract] https://groups.csail.mit.edu/sdg/pubs/2008/mincore-fm08.pdf | bounded instances (`run`), counterexamples (`check`), minimal unsat cores | bounded instance | cores diagnose "inadvertently overconstrained axioms and underconstrained conjectures" |
| TLA+ TLC coverage [D] https://github.com/tlaplus/tlaplus/blob/master/docs/module-coverage-statistics.md | per-action/per-conjunct counts; `Dec … 0:9` = action evaluated, never produced a state | none (statistics) | detects dead disjuncts / never-enabled actions (vacuity of behaviour) |
| E-ACSL [D] https://frama-c.com/fc-plugins/e-acsl.html | compiles ACSL annotations into runtime checks | concrete execution | turns spec into oracle for any implementation |
| CodePeer [D slides] https://public-training.adacore.com/2022/01/E2/codepeer.pdf | deduces preconditions and checks callers against them | static | inferred-vs-declared contract comparison is possible; not an adequacy tool |
| F* | none found specific to spec adequacy; only general proof debugging | — | — |
- **Rattle.** AnTT has no model finder; its witnesses come from failed decision procedures. Bounded evaluation via
  `antt nf` is kernel-confirmed (`src-antt.md` §3.5) and is the Rattle counterpart of exhaustive Quickcheck/TLC at
  small sizes; a concrete witness can be stated as a theorem `cex : ¬ (…)` and kernel-checked.

### 1.12 LLM-generated specification evaluation
| Work | Adequacy signal | Formal? | Witnesses | Link |
|---|---|---|---|---|
| Clover (Sun, Sheng, Padon, Barrett, SAIV 2024) [R §3] | six reconstruction checks among docstring/annotations/code; **Anno→Code**: LLM regenerates code from annotations, checked equivalent to original by pointwise sampling; annotations "complete" if so | LLM + Dafny + sampling | none | https://arxiv.org/abs/2310.17807 |
| CLEVER (Thakur et al., 2025) [R grep] | proof that generated Lean spec is *isomorphic* to hidden non-computable ground truth; avoids specs that leak implementation or allow vacuous solutions | formal | none | https://arxiv.org/abs/2505.13938 |
| "Isomorphism is not enough" (Sosso, Arora, Spitters, 2026) [A] | audit finds arguably erroneous reference specs in 80/161 CLEVER entries; isomorphism fails when readings differ yet are defensible | manual/agentic | — | https://arxiv.org/abs/2605.23772 |
| VERINA (Ye et al., 2025) [R §4, App.] | spec soundness/completeness vs ground-truth spec: prove relation, else `decide`/Plausible on positive and negative tests; reports lower/upper bounds treating unknown both ways | formal-then-testing | concrete tests | https://arxiv.org/abs/2505.23135 |
| VeriEquivBench (ICLR 2026) [A] | ground-truth-free "equivalence score" (harness proving spec determines output, per DafnyCert §7) | formal one-sided | none | https://arxiv.org/abs/2510.06296 |
| VerusEval (2026) [A] | six dimensions incl. Verus-native triviality checks, validated I/O suites, contract equivalence; 42.3% of accepted artifacts pass all three semantic checks; 36 candidate defects in 61 reference contracts | mixed | I/O | https://arxiv.org/abs/2610.26464 |
| SpecRL (2026) [A] | reward = fraction of "spectests" (implementation-impossible I/O pairs) the spec rejects | test-based | negative I/O | https://arxiv.org/abs/2604.05820 |
| Phase-separated completeness auditing (Agrawal, 2026) [A] | LLM searches for programs that satisfy the contract but violate intent; "certified witnesses"; correctness feedback suppresses them | mixed | programs | https://arxiv.org/abs/2610.20676 |
| SpecGen (ICSE 2025) [A]; AutoSpec (CAV 2024) [A] | success = generated JML/ACSL *verifies* | verifiability only | none | https://arxiv.org/abs/2401.08807 · https://arxiv.org/abs/2404.00762 |
| AlphaVerus (2024) [R grep] | "critique" models filter misaligned specs to prevent reward hacking by trivial programs | heuristic (LLM) | none | https://arxiv.org/abs/2412.06176 |
| Verified but Vacuous (2026) [A] | 99.1% verifier acceptance vs 1.9% with a certificate bound to a spec predicate; 11–15% of fully verified samples fail hidden tests | syntactic gate + tests | tests | https://arxiv.org/abs/2611.05590 |
| Lahiri, Intent formalization (2026) [A] | names spec validation as central bottleneck; lists "compositionality over changes" as open | position | — | https://arxiv.org/abs/2603.17150 |
- Pattern: every benchmark needs either a reference spec, tests, or an LLM judge as intent proxy; only DafnyCert
  gives intent-free, re-checkable evidence, and only for determinacy. None tracks adequacy across *revisions*.

### 1.13 Practice in verified systems
- **seL4** (Klein et al., SOSP 2009) [R §4] — https://www.sigops.org/s/conferences/sosp/2009/papers/klein-sosp09.pdf :
  the abstract spec is *intentionally* non-deterministic ("If there are multiple correct results … the
  implementation is free to pick any one"; scheduler = `select` any runnable thread); the executable spec is
  deterministic. Spec validation by proving security properties (integrity, confidentiality, availability) over the
  spec, which then transfer to code — https://sel4.systems/Verification/proofs [D]. Implication: determinacy findings
  must be filterable by declared freedom; validation by *proving consequences of the spec* is the Rattle-native form.
- **Fonseca et al., EuroSys 2017** [R §5] — https://www.cs.purdue.edu/homes/pfonseca/papers/eurosys2017-dsbugs.pdf :
  two spec bugs, e.g. IronFleet's high-level spec did not give exactly-once semantics; developers added a comment
  clarifying it. A canonical "permitted-but-unexpected" behaviour of every future implementation.
- **Cedar** (Disselkoen et al., FSE 2024 industry) [A] — https://arxiv.org/abs/2407.01688 ,
  https://github.com/cedar-policy/cedar-spec [D]: executable Lean model is the oracle for differential random testing
  of the production Rust implementation; this is replacement-by-reimplementation checked against a *deterministic*
  executable spec, not adequacy of a relational one.
- **Polikarpova, Furia, Meyer, VSTTE 2010** [R §1,3] — https://arxiv.org/abs/1003.5777 : model-based contracts with a
  formal *completeness* notion — a postcondition is complete if it fully defines the effect on the abstract model
  (determinacy relative to a declared model). This is the right granularity for Rattle types with `T.decode`.
- **APR overfitting** (Smith, Barr, Le Goues, Brun, FSE 2015) [A] — https://dl.acm.org/doi/10.1145/2786805.2786825 :
  patches that satisfy the (test) spec but are wrong — counterimplementations under weak specs, at scale.

## 2. What Rattle can reuse (concrete encodings)
| Phase II check | Rattle/AnTT encoding | Evidence grade on success / failure | Prior art |
|---|---|---|---|
| P satisfiable | Phase I `--probe requires` (`prove! { ⊥ }` under `requires`) | proved ⇒ VACUOUS; `grind` refutation ⇒ kernel-checked satisfying input; `omega` ⇒ candidate; `BoundMet` ⇒ unknown | WP smoke, SPARK proof-warnings, DafnyCert V5 |
| Q satisfiable under P | `--probe returns` | same | rt-inconsistency, DafnyCert "infeasible" |
| Determinacy | `--probe pins` | proved ⇒ proven-unique (with V5); refuted ⇒ logical (x,y1,y2) | DafnyCert / VEB-Check harness |
| Verified alternative from (x0,y1,y2) | **patch construction** [INFERENCE]: `fn alt(x) { if x == x0 { y2 } else { orig(x) } }`, proved against the same contract (then-branch is a closed goal, else-branch is orig's `ensures`) | verified, executable, differs at x0 | DafnyCert uses mutation+PBT instead |
| Required/prohibited/both | two goals P∧Q⇒R, P∧Q⇒¬R per candidate R | each side proved / refuted-with-values / unknown | RAT assertions/possibilities; Alloy check/run |
| Clause vacuity / redundancy | replace one clause by `true`, re-prove impl / dependents | heuristic attribution, formal per run | Kupferman–Vardi; Dafny redundant assumptions |
| Spec mutation (stronger mutants) | mutate `ensures`; discard if AnTT proves equivalent/weaker; re-prove impl | alive = impl does more than spec says | IronSpec ASMT |
| Witness validation | decode values; `antt nf`/`refl` the spec at closed values; run the Rust function | NC / SW / spurious | Why3 Check_ce, StaDy, SPARK |
| Unconstrained outputs | syntactic: result fields, `x.new` of `&mut` params, `io` never named in any clause | flag only | IronSpec ASC |

Caveats specific to Rattle [INFERENCE]: (1) a logical witness may be spurious when spec functions are opaque to the
tactic (`grind` "where nothing but the type is known of …"); re-check by `nf` before calling it realizable. (2) The
patch construction needs decidable equality on arguments, a Rust literal for y2, and no effects/`&mut`/global state;
otherwise only a logical witness is available. (3) Distinct logical results may decode to equal observable values
(through `T.decode`), so "differs" must be stated at the observable level, as Polikarpova's model completeness does.
(4) `pins` currently excludes `&mut`, so post-state freedom is unreported — DafnyCert's harness includes the frame.

## 3. Classification

**Known mathematical techniques.** Determinacy as a two-copy (self-composition) VC; vacuity as satisfiability of the
antecedent / replacing subformulas by ⊥/⊤ (Beer 2001; Kupferman–Vardi 2003); vacuity in context (Post–Hoenicke
2011); coverage as implementation mutation (Chockler et al. 2006); spec/implementation mutation orders (Kupferman–Li–
Seshia 2008); entailment vs compatibility of properties (RAT); realizability; unsat cores (Torlak 2008); proof
dependencies; giant-step vs small-step execution of counterexamples (Becker et al. 2021); the patch construction from
a choice of two admissible outputs (elementary; it is the proof that weak ⇔ two implementations differ).

**Existing developer tooling.** Dafny proof dependencies; DafnyCert; MutDafny; IronSpec; Frama-C/WP smoke tests,
StaDy, E-ACSL; SPARK `--proof-warnings`, checked counterexamples; Why3 `Check_ce`; Nitpick, Quickcheck, QuickChick
(with mutants), Plausible; Alloy cores; TLC coverage; verus-spec-check (PBT, fuzz, Kani, mutation coverage, branch
coverage); RAT/RATSY; Hanfor.

**Existing Rattle functionality.** Upstream Rattle: no vacuity, adequacy, or spec-testing command found
(`research/SOURCE_INVESTIGATION.md` item 6: "No vacuity check"); AnTT supplies graded witnesses (`grind`, `omega`,
`grind_qf`), JSON `antt report`, kernel-confirmed `antt nf`; the threat model tells authors to pin `main`'s claim by
`refl` and to test library contracts by writing a caller with their own `ensures` (i.e., hand-written STPs). Phase I
research fork (not upstream): `follows --probe requires|returns|pins` and the VACUOUS verdict. Anything beyond that:
unknown.

**New engineering applications (to Rattle).** Clause-level redundancy without unsat cores (drop-and-reprove);
IronSpec-style spec mutation filtered by AnTT implication proofs; RAT-style required/permitted classification of
developer candidate properties over Rattle spec functions; Why3/StaDy-style classification of AnTT witnesses into
realizable / spurious / sub-contract weakness using Rattle's decoders and `antt nf`; post-state determinacy for `&mut`
(`x.new`) as DafnyCert does for frames.

**Potentially novel combinations** (no prior work found doing these; searches were not exhaustive).
1. Adequacy *across revisions*: report how the freedom set {x : |A_S(x)|>1} and candidate-property verdicts change
   between old and new spec, alongside Phase I's "old follows from new". DafnyCert, IronSpec, VERINA, VerusEval are
   single-version; Lahiri 2026 lists change-compositionality as open.
2. Turning a prover's refutation of the determinacy goal directly into an *independently verified* counter-
   implementation (patch construction) instead of mutation search; and then *executing both* to show an observable
   difference. DafnyCert gets the same artifact by mutation + PBT.
3. Declared accepted freedom carried with the contract and re-checked on every replacement (seL4 shows intended
   non-determinism is real; Lahiri App. B shows naive determinacy penalises it); no tool found that records "this
   freedom is intended" as a checked artifact preserved across implementations.
4. Comparing two verified implementations *within* the spec's freedom (old impl = evidence, not intent): Cedar does
   differential testing against a deterministic model; nothing found that restricts differences to inputs where the
   spec is proven non-determinate.

**Unresolved novelty claims.** Whether (2) appears in synthesis/CEGIS literature for contracts (plausible; not
searched beyond the above). Whether Agrawal 2026 "certified witnesses" or VerusEval's "semantic triviality" checks
already include determinacy or proved counterimplementations (abstracts only). Whether verus-spec-check's mutation
coverage proves surviving mutants or only tests them (README read, USAGE.md not read). Whether ProofPulse and Le-Cong
et al. (JML mutation completeness) overlap (cited in DafnyCert §7, not opened [C]). Whether any Verus/Lean project
tracks adequacy across versions (none found).

## 4. Directly adoptable techniques (ordered by cost)
1. IronSpec ASC syntactic flags on Rattle clauses (outputs/`&mut` post-states/inputs never mentioned). No prover.
2. Keep Phase I `requires`/`returns`/`pins` probes; extend `pins` to `&mut` post-state (`x.new`) and to `io` where
   Rattle semantics define equality; report proven-unique only with a passing non-vacuity probe (DafnyCert V5).
3. Patch-construction counterimplementation from a `grind` refutation of `pins`; prove it with the ordinary build;
   run both at x0 (DafnyCert V6–V7 discipline: same inputs, independent storage, observable inequality).
4. RAT-style candidate properties: two goals per property; verdict table required / prohibited / both / none /
   unknown with evidence grade.
5. Lahiri-style symbolic tests: concrete (x,y) goals at closed values, discharged by `refl`/`antt nf`; output
   mutation for completeness only where freedom is not declared.
6. Why3/SPARK discipline for witnesses: never show an unvalidated model as a counterexample; classify as realizable
   (executed), logical-only, spurious, or sub-contract weakness.
7. IronSpec mutation with AnTT-proved weaker/equivalent filtering and strength-DAG roots only — measure before
   shipping (IronSpec and DafnyCert both report false positives / equivalent mutants and heavy triage).
8. Drop-one-clause redundancy for `requires` (Dafny `--warn-redundant-assumptions` analogue), reported as
   "unused by this implementation", never "unnecessary".
