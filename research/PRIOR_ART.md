# Prior art: contract comparison and replaceable implementations

Merged from `research/notes/prior-art-diff.md` and `prior-art-replace.md`, deduplicated. Questions:
(A) does an old contract follow from a new one, per function, with evidence; (B) can an implementation be replaced
and accepted against a fixed authority. Rattle mechanisms are in `research/SOURCE_INVESTIGATION.md`; the chosen
design is `research/DESIGN_DECISIONS.md`.

Source status:
- **[snippet]** = taken only from search-result snippets or summaries; page not opened.
- **[memory]** = bibliographic detail recalled, not re-fetched.
- `[INFERENCE]` = our reasoning; no source states it.
- Abstracts actually read: Diffo (arXiv 2612.15219), Treude (2611.04383), Bartz-Beielstein (2610.17197).

## 1. Logical core: behavioral subtyping and refinement

| Work | Link | Relevance |
|---|---|---|
| Liskov & Wing, "A Behavioral Notion of Subtyping", TOPLAS 16(6), 1994 | https://doi.org/10.1145/197320.197383 | `pre_old ⇒ pre_new`, `pre_old ∧ post_new ⇒ post_old`, plus invariant/history rules. Exactly the pair A checks. |
| America, REX workshop, LNCS 489, 1991 | [memory] | Same pre/post rule earlier. Cite with Liskov–Wing. |
| Dhara & Leavens, ICSE 1996 | https://dl.acm.org/doi/10.5555/227726.227772 | Specification inheritance (JML `also`): the effective spec is old ∧ new, so subtyping holds by construction. An alternative to checking. |
| Leavens & Naumann, TOPLAS 37(4), 2015 | https://dl.acm.org/doi/10.1145/2766446 | Behavioral subtyping ⇔ soundness of supertype-based modular reasoning. Justifies "callers' proofs stay valid". The pair is sufficient, not necessary. |
| Findler & Felleisen, OOPSLA 2001; Findler, Latendresse & Felleisen, ESEC/FSE 2001 | https://dl.acm.org/doi/10.1145/504282.504283 ; https://dl.acm.org/doi/10.1145/503271.503240 | Runtime contracts with blame under inheritance. Dynamic counterexample oracle; blame vocabulary (stronger pre blames callee author toward callers). |
| Refinement calculus: Back 1978; Back & von Wright 1998; Morgan, *Programming from Specifications* 1994 | https://www.cs.ox.ac.uk/publications/books/PfS/ | `S ⊑ T` iff `wp(S,Q) ⇒ wp(T,Q)`; for spec statements this reduces to the same pair. Monotone, which justifies modular body replacement. |
| Data refinement: Hoare 1972; de Roever & Engelhardt 1998; Reynolds 1983; Mitchell 1986 | [memory] | Representation changes need a simulation relation, not contract implication. |
| Eiffel `require else`/`ensure then`; JML/OpenJML; Spec#; Ada `Pre'Class`/`Post'Class` | https://www.cs.ucf.edu/~leavens/JML/ ; https://www.openjml.org/ | Language-level enforcement of the rule for overriders. |

Verdict: the implication pair is textbook (30+ years). Rattle already contains it as `Restating.follows` and
`Follows`, with a soundness proof (`rattle/logic/statements/src/Proofs/Refinement.antt:74-78,354-364`).

## 2. Comparing code across versions (relational verification)

| Work | Link | What it checks | Evidence | Fit to a wholesale rewrite |
|---|---|---|---|---|
| Benton, RHL, POPL 2004 | https://dl.acm.org/doi/10.1145/964001.964003 [memory] | `c1 ~ c2 : Φ ⇒ Ψ` | proof | needed only for "same behavior" |
| Barthe, Crespo & Kunz, product programs, FM 2011; Barthe, D'Argenio & Rezk, CSFW 2004 | https://link.springer.com/chapter/10.1007/978-3-642-21437-0_17 | relational → single-program verification | verifier | requires alignment |
| Godlin & Strichman, regression verification (Acta Inf. 2008; DAC 2009; STVR 2013) | https://dl.acm.org/doi/10.1145/1629911.1630034 ; https://onlinelibrary.wiley.com/doi/10.1002/stvr.1472 | partial/total equivalence of similar programs, matched calls as UFs | none (RVT) | poor: needs call mapping |
| Felsing et al., ASE 2014 | [memory] | Horn-clause regression verification | none | poor |
| Lahiri et al., SymDiff, CAV 2012 | https://link.springer.com/chapter/10.1007/978-3-642-31424-7_54 | procedure equivalence on Boogie; two-sided counterexample traces | SMT verdict | partial: needs coupling invariants |
| Lahiri et al., Differential Assertion Checking, ESEC/FSE 2013 | https://www.microsoft.com/en-us/research/wp-content/uploads/2013/03/paper_submitted.pdf | relative correctness: v2 fails where v1 passes | SMT verdict | partial |
| Gyori, Lahiri & Partush, ISSTA 2017 | https://arxiv.org/abs/1609.08734 | semantic change-impact via equivalence | — | — |

Take from these: modular comparison with unchanged callees abstract (the spec analogue: compare one contract given
the same callee contracts), two-sided counterexamples. B should compare against the spec, not the old code, because
rewrites break call matching.

## 3. Translation validation and untrusted producers

| Work | Link | Lesson |
|---|---|---|
| Pnueli, Siegel & Singerman, TACAS 1998 | https://link.springer.com/chapter/10.1007/BFb0054170 | Validate each output, not the producer. B is this with an AI agent as producer. |
| Necula, PLDI 2000 | https://people.eecs.berkeley.edu/~necula/Papers/tv_pldi00.pdf | Simulation relations per run. |
| Necula, Proof-carrying code, POPL 1997; Appel, Foundational PCC, LICS 2001 | https://doi.org/10.1145/263699.263712 | Consumer owns the policy; small checker. The principled answer to spec authority. |
| Tristan & Leroy, POPL 2008; CompCert | https://compcert.org/ | Verified validators. [memory] |
| Lopes et al., Alive2, PLDI 2021 | https://dl.acm.org/doi/10.1145/3453483.3454030 | Refinement, not equivalence, under UB; bounded; reports "couldn't prove" apart from "doesn't verify" + counterexample. Rattle's panics/non-termination play UB's role [INFERENCE]. |
| STOKE, ASPLOS 2013; Souper | https://doi.org/10.1145/2451116.2451150 | Untrusted search + trusted validator: the template for LLM-as-search. |
| SMT proof certificates (Z3, cvc5 Alethe/LFSC, Carcara) | [memory] | Make UNSAT verdicts re-checkable. AnTT proof terms already are. |

## 4. Interface/implementation separation (B within one version)

| System | Link | Replace? | Cross-version spec check? | Notes |
|---|---|---|---|---|
| Parnas, CACM 1972; Liskov & Zilles 1974 | https://doi.org/10.1145/361598.361623 | yes (idea) | — | "Hide the decision likely to change". Replaceable modules are not novel. |
| Dafny abstract modules / `refines` | https://dafny.org/latest/DafnyRef/DafnyRef#sec-module-refinement | yes | no | Refining module may add, not weaken. The abstract module is frozen only by convention. `dafny audit` lists `{:axiom}`, `assume`, `{:extern}`, bodiless functions. |
| Dafny proof dependencies (v4.4) | https://dafny.org/blog/2023/10/27/proof-dependencies/ | — | no | Per-proof used assumptions, contradictory/redundant-assumption warnings (vacuity). |
| Ada/SPARK `.ads`/`.adb` | https://docs.adacore.com/spark2014-docs/html/ug/ | yes (since Ada 83) | no | `Global`/`Depends` effect contracts; `SPARK_Mode => Off` bodies trusted. |
| Why3 `clone`, module refinement, sessions | https://www.why3.org/doc/ ; Bobot et al., VSTTE 2013, http://tertium.org/papers/vstte-13.pdf | yes | equal/different only | Clone substitutions generate obligations; an un-instantiated axiom silently stays an assumption. Sessions pair goals by name and shape hash for proof reuse. |
| GNATprove sessions/replay | https://docs.adacore.com/spark2014-docs/html/ug/en/source/how_to_run_gnatprove.html | yes | no | per-check results, replay |
| Frama-C WP | https://frama-c.com/fc-plugins/wp.html | yes | no | Report plugin: "valid under hypotheses" consolidated status (per version). |
| F* `.fsti`/`.fst`; EverCrypt (Protzenko et al., S&P 2020) | https://fstar-lang.org/tutorial/ ; https://doi.org/10.1109/SP40000.2020.00114 | yes | no | Several implementations, one spec, chosen by CPU features. Closest to zlib variants / `asm fn` [INFERENCE]. |
| Coq/Rocq module types; Isabelle locales; Lean opaque defs | https://rocq-prover.org/doc/master/refman/language/core/modules.html ; https://isabelle.in.tum.de/dist/Isabelle/doc/locales.pdf | yes | no | Kernel-checked proofs; `Print Assumptions` / `#print axioms`. |
| Verus `assume_specification`, `external_body`, trait specs | https://verus-lang.github.io/verus/guide/calling-unverified-from-verified.html | trusted | no | Soundness issues at this boundary: https://github.com/verus-lang/verus/issues/3208 , /3163 [snippet]. |
| verus-spec-check | https://github.com/verus-lang/verus-spec-check [snippet] | — | no | Testing/fuzzing/mutation of specs; counterexamples to VCs before proving. |
| Prusti `#[extern_spec]`; Creusot `extern_spec!` | https://viperproject.github.io/prusti-dev/user-guide/verify/external.html [snippet]; https://doc.creusot.rs/ [snippet] | trusted | no | |
| Kani `proof_for_contract` + `stub_verified` | https://model-checking.github.io/kani-verifier-blog/2024/01/29/function-contracts.html | yes | no | Verify against contract, then stub by contract: replace-by-contract gated by a check. |
| Liquid Haskell | https://ucsd-progsys.github.io/liquidhaskell/ | — | no | Refinement subtyping is SMT implication `p ⇒ q`: the same check, within one program. |
| Fiat (POPL 2015); Synquid (PLDI 2016); Leon/Stainless | https://doi.org/10.1145/2676726.2677006 ; https://arxiv.org/abs/1510.08419 ; https://epfl-lara.github.io/stainless/ | yes | no | Many certified implementations of one spec; synthesis/repair. |

Common gap: the spec artifact is mutable, and nothing checks that a revision of it (or of its helper definitions)
still implies the previous one.

## 5. Assumption tracking

- Lean `#print axioms` / `Lean.collectAxioms`
  (https://leanprover-community.github.io/mathlib4_docs/Lean/Util/CollectAxioms.html) has had under-reporting bugs:
  https://github.com/leanprover/lean4/issues/8840 , /15226 , /17128 (open as of 2026-12), PR /15556. Lesson: compute
  the assumption closure on checked terms, and test mutual and imported definitions.
- Dafny `audit` and proof dependencies, Frama-C consolidated status, Coq `Print Assumptions`, GNATprove summaries:
  all per version. None found that diffs the transitive assumption set between revisions as a review gate (search
  not exhaustive).
- Rattle: project-level `"axioms"` allowlist (`skills/antt/SKILL.md:169`), `.verdict.axioms`, logic stamp `axiom:`
  lines; trust edges `proved = False`, `unproved`, `extern`, `processor`.

## 6. Signature-level compatibility and syntactic diff

| Tool | Link | Establishes | Not |
|---|---|---|---|
| cargo-semver-checks | https://github.com/obi1kenobi/cargo-semver-checks | curated breaking-change lints over rustdoc JSON | behavior; unsound by design |
| rust-semverver (archived 2024-04-05) | https://github.com/rust-lang/rust-semverver | type-level patch/minor/major | behavior |
| japicmp; revapi | https://siom79.github.io/japicmp/ ; https://revapi.org/ | binary/source compatibility; revapi's reviewed "justified break" transforms | behavior |
| Elm `diff`/`bump` | https://github.com/elm/compiler | computed version bump for types | behavior |
| API Extractor | https://api-extractor.com/ | checked-in `*.api.md`; CI fails when stale | classification |
| Difftastic | https://difftastic.wilfred.me.uk/ | AST diff | semantics |
| SemanticMerge | [memory; product site no longer canonical] | declaration-level matching of moved/renamed members | semantics |

UX to borrow: a reviewable report, honest "unknown", explicit acceptance of a deliberate weakening.

## 7. AI-era work

### 7.1 LLM-generated verified code; spec gaming
| Item | Link | Relevance |
|---|---|---|
| Clover, SAIV 2024 | https://arxiv.org/abs/2310.17807 | Consistency among docstring, Dafny annotations, code; LLM-judged parts are not proofs. |
| Misu et al., FSE 2024 | https://doi.org/10.1145/3643763 | A Dafny method with no postcondition verifies trivially; weak specs filtered. |
| DafnyBench, TMLR 2025 | https://arxiv.org/abs/2406.08467 | Rejects `{:verify false}`, `assume false`, altered specs (textual freeze). |
| AutoVerus 2024; AlphaVerus 2024 | https://arxiv.org/abs/2409.13082 ; https://arxiv.org/abs/2412.06176 | Proof generation with specs fixed; AlphaVerus reports models exploiting weak specs. |
| FVAPPS 2025; CLEVER 2025; VERINA 2025; Vericoding 2025 | https://arxiv.org/abs/2502.05714 ; https://arxiv.org/abs/2505.13938 [snippet]; https://arxiv.org/abs/2505.23135 [snippet]; https://arxiv.org/abs/2509.22908 [snippet] | Fixed statements, held-out specs, spec soundness/completeness metrics, scripts that block spec edits. |
| "Verified but Vacuous" | https://arxiv.org/abs/2611.05590 [snippet] | Reports 99.1% acceptance vs 1.9% spec-binding certificates on HumanEval; numbers unconfirmed. |
| Baldur, FSE 2023; Pumpkin Pi, PLDI 2021; PRISM, ITP 2023; Lean Copilot 2024 | https://arxiv.org/abs/2303.04910 ; https://arxiv.org/abs/2010.00774 ; https://drops.dagstuhl.de/entities/document/10.4230/LIPIcs.ITP.2023.26 ; https://arxiv.org/abs/2404.12534 | Proof repair, including across representation changes. |
| de Moura, ETAPS 2026 invited tutorial (lean-zip) | https://leodemoura.github.io/static/etaps2026/ [snippet] | AI writing both implementation and proof of zlib in Lean; details unconfirmed. |

Mechanisms against spec gaming, weakest to strongest: policy text (Rattle `skills/rattle/SKILL.md:24`) → pattern
blacklists → textual spec freeze → structural separation (abstract module, `.ads`, `.fsti`) → held-out specs →
consumer-owned policy + certificate (PCC) → semantic comparison against the old obligations. Only the last is robust
to helper-definition edits; none found does it across revisions for a contract language.

### 7.2 Spec adequacy and comparison
- Endres, Fakhoury, Chakraborty & Lahiri, nl2postcond, FSE 2024, https://arxiv.org/abs/2310.01831 : mutation-based
  postcondition completeness.
- Lahiri, FMCAD 2024, https://arxiv.org/abs/2406.09757 : verifier-checked implications between generated and
  reference Dafny specs ("is S1 stronger than S2"). Closest prior art for proof-backed spec comparison, in a
  one-version evaluation setting.
- Lahiri, "Intent formalization: a grand challenge", 2026, https://arxiv.org/abs/2603.17150 [snippet]: names spec
  evolution ("what should change about behavior and compose with existing specifications") as open.
- Diffo (He, Zhao & Chen), arXiv 2612.15219, https://arxiv.org/abs/2612.15219 (abstract read): when theorems about
  a Lean model transfer to the original code; differential testing found 148 errors in 34 models. Model↔code gap, not
  version↔version; Rattle avoids it by putting contracts on the code [INFERENCE].
- "Execution-Grounded Specification Induction for Compatibility Auditing", arXiv 2612.12648 — not read; check overlap.
- DafnyCert arXiv 2611.15548, MutDafny arXiv 2511.15403, "Verifying Verified Code" arXiv 2107.00723 — spec strength
  and audit; orthogonal to "did the spec get weaker". [snippet]
- Vacuity: Beer et al., FMSD 2001, https://doi.org/10.1023/A:1008779610539 ; Dafny contradictory-assumption
  warnings; Boogie `/smoke`.

### 7.3 Disposable / regenerative implementations
- **Treude, "Disposable Implementations: What Is Software Engineering For?", arXiv 2611.04383 (3 Nov 2026)**,
  https://arxiv.org/abs/2611.04383 (abstract read). Position paper that coins the term: "An implementation is
  disposable when regeneration becomes a routine alternative to maintenance." Preserved artifacts are requirements,
  tests, architectural constraints and operational records; it warns that a regenerated implementation "may pass the
  available tests and still lose behavior that matters", and leaves open "how to establish continuity across
  replacements". Method: exploratory review of practitioner literature. No formal specifications in the abstract.
- **Bartz-Beielstein, "Deleting Code Without Losing Knowledge: Regenerative Software for Python Libraries",
  arXiv 2610.17197v1 (12 Oct 2026)**, https://arxiv.org/abs/2610.17197v1 (abstract read). Applies Fowler's seven
  primitives: knowledge in tracked machine-readable records, a per-unit "regeneration bundle" (architecture, intent,
  decisions, public contract, evaluations, consumers; no implementation); tool `spotregen`; case study on
  `spotforecast2-safe`; results judged by deterministic checks and the maintainer. Later versions are retitled
  "Regenerative Coding: Deleting Code Without Losing Knowledge? A Case Study with babregen and Local Small Language
  Models" (v3, 2 Dec 2026) [snippet: title only]. The "public contract" is informal [INFERENCE from abstract].
- "The Obsolescence of High-Level Code", arXiv 2611.23249 [snippet]; spec-driven development: Manning ch. 2
  https://www.manning.com/preview/spec-driven-development/chapter-2 [snippet], arXiv 2609.00252, 2607.16680
  [snippet]; Monperrus, https://www.monperrus.net/martin/coding-agent-bootstrap [snippet]; MDA/GeneXus.
- Observation: this literature keeps informal specs and tests; formal-verification work assumes specs frozen by a
  benchmark. A formal spec persisting across regenerations, with machine-checked evolution and trust-base diff, is the
  gap Treude names as "continuity across replacements" [INFERENCE].

## 8. Lessons applied (see DESIGN_DECISIONS.md)

- Direction, not equivalence (Liskov–Wing, Alive2): D5 reports per direction and never says "equivalent".
- Three outcomes; "not shown" ≠ refuted (Alive2, cargo-semver-checks honesty): D4.
- Witness must be validated, since solver values over opaque calls can be spurious (SymDiff, Findler–Felleisen;
  `review-SoundnessAdversary.md` S6): D4 labels witnesses as over clause values.
- Vacuity (Dafny, Beer et al.): D6 canaries.
- Spec closure, not clause text (DafnyBench's textual freeze fails here): D3 compares `specs/`, constants, types.
- Trust surface diff (`Print Assumptions`, `dafny audit`, Lean bugs): D7 rejects added axioms, `unproved`,
  `proved = False`, `extern`, `logic`.
- Consumer-owned authority (PCC): D7 authority is a git revision or another crate, not the candidate.
- Reuse the language's own rule (Dafny `refines`, zlib variants): D1 adds no trusted code.

## 9. Classification

### (1) Established techniques — cite, do not claim
- Pre/post refinement and behavioral subtyping (America; Liskov–Wing; Dhara–Leavens; Leavens–Naumann; refinement
  calculus); runtime contracts with blame (Findler–Felleisen).
- Interface/implementation separation and modular verification (Parnas; Ada/SPARK; Dafny `refines`; F* `.fsti`;
  Coq module types; Kani stubs).
- Code equivalence / relative correctness across versions (regression verification, SymDiff, DAC); RHL and product
  programs; data refinement and representation independence.
- Translation validation, PCC, untrusted search + trusted validator (Pnueli; Necula; Alive2; STOKE).
- Proof/obligation replay by goal fingerprint (Why3 sessions, GNATprove, Frama-C WP).
- Per-version assumption reporting (`#print axioms`, `Print Assumptions`, `dafny audit`, proof dependencies).
- Signature-level semver and checked-in API reports; AST diff.
- Benchmark-level spec freezing and proof-bypass blacklists; mutation/test-based spec adequacy.

### (2) Established techniques applied to Rattle — "we implemented X for Rattle"
- Restating A's header over I's code so the compiler's call rule poses the refinement goals (the zlib-variants idiom,
  automated) — Dafny `refines` / Liskov–Wing, per function.
- Re-proving a candidate against a prior revision's contracts (SPARK spec/body, across revisions).
- Diffing BUILD trust attributes and the axiom allowlist (`dafny audit` analogue).
- Vacuity canaries (Dafny contradictory-assumption warnings, Boogie `/smoke`).

### (3) Existing capabilities with poor ergonomics
- Rattle: zlib variants copy headers by hand into 7 places and only the selected variant is built; `Guarantee.antt`
  pins only `main` and only equality; `StaleContracts` is all-or-nothing; "no command prints what a clause resolves
  to" (`rattle/docs/THREAT_MODEL_DETAILS.md:105`).
- Elsewhere: spec freezing by convention or text; assumption reports per version, not diffed; proof-backed spec
  comparison only in research harnesses (Lahiri FMCAD'24).

### (4) Potentially novel combinations
- One check that, per function and per direction, reports which goal kinds (requires, returns, ends,
  effects/panics) follow, using the language's own unchanged compiler and kernel-checked proofs; refuses rather than
  guesses on environment differences (spec trees, constants, marks, `Allows.antt`); separates trust-surface deltas;
  flags vacuity; and gates acceptance of an agent-produced replacement on it. Each piece has precedent; no source
  found does all of them [INFERENCE, limited search].
- Termination, panics and effect limits treated as directed guarantee dimensions beside pre/post in a diff.

### (5) Potentially novel research contributions — state cautiously
- A sound account of how an unchanged clause text changes meaning through its environment (helpers, constants,
  crate marks, module limits, trait ghost members, body-derived parts) and which of these a cross-revision check
  must compare; evidenced on Rattle's ground-truth edits (`variants.sh`).
- Formal-spec continuity across regenerations as an answer to the question Treude (2611.04383) leaves open,
  contrasted with informal regeneration bundles (2610.17197). Requires the experiment in the hypothesis reviews.
- Cross-revision refinement under representation change (simulation relations, Pumpkin-Pi-style transport): not
  addressed by this design.

### (6) Unresolved novelty claims — do not make without more search
- "First semantic diff of contracts": check KeY proof reuse across versions (Beckert & Klebanov, SEFM 2004 [memory]),
  OpenJML spec-inheritance checks, Eiffel/AutoProof.
- Overlap with arXiv 2612.12648 (not read) and with 2026 Dafny/Verus tooling (not checked).
- Whether Treude's full paper or the later versions of 2610.17197 propose machine-checked contracts (only abstracts
  read).
- "First to surface new axioms in AI-generated replacements": unpublished CI greps for `sorry`/`admit`/`axiom` are
  common practice.
- lean-zip / ETAPS 2026 details (snippet only); "Verified but Vacuous" numbers (snippet only).
