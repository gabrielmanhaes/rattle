# Prior art: semantic differencing, relational/regression verification, contract & API compatibility

Scope: web research only, for (A) semantic diff of two Rattle revisions by contract guarantees and (B) disposable implementations checked against frozen obligations. I did not read Rattle source for this note. Any statement about how Rattle maps onto the prior art is marked [INFERENCE]; check it against the repo notes written by the peer agents.

Source status. Many citations came from synthesized web-search answers. I verified bibliographic data (authors, venue, year, URL) against the listed primary pages, and I read the full abstract only for Diffo. Summaries of other papers' content come from those abstracts, landing pages, and well-known material. Where a detail depends on a paper body I did not read, it is marked [INFERENCE].

---

## 0. TL;DR

1. **The core check for A is textbook.** "New contract is at least as good as the old one" is the Liskov–Wing / America behavioral-subtyping rule: `pre_old ⇒ pre_new` and `pre_old ∧ post_new ⇒ post_old`. Other formulations use `pre_old ∧ old(pre_new) ⇒ …`, or a frame or invariant variant. Dhara & Leavens (ICSE'96) and Leavens & Naumann (TOPLAS 2015) give it a formal treatment and connect it to modular soundness. Findler & Felleisen give the runtime and blame version. Nobody should claim novelty for the implication pair itself.
2. **Comparing *implementations* across versions is well covered.** SymDiff/DAC, regression verification, product programs, and translation validation do this. Their default question is equivalence or relative correctness of *code*. A is a different question: the relationship between *specifications*, which is a logical-implication check between formulas, plus a dependency/assumption analysis. Equivalence checking of code is needed only for things the spec does not cover.
3. **B is the standard "spec as interface, implementation behind it" refinement story.** Examples are Dafny `refines` and abstract modules, Why3 clones, and SPARK spec/body separation. These systems re-verify a new body against an unchanged spec, but they don't *freeze* the spec and detect that someone changed it. Freezing and diffing a spec is mostly left to VCS and code review. Proof-session tools (Why3 sessions, GNATprove sessions, Frama-C WP scripts) track goal identity across edits for *proof reuse*, not for *authority*.
4. **Axiom/assumption tracking is established but per-theorem.** Lean `#print axioms` / `Lean.collectAxioms` reports which axioms a single theorem uses. Dafny proof dependencies (v4.4) report which assumptions and specs a proof used. Lean's implementation has documented under-reporting bugs, so even an "authoritative" assumption tracker needs its own trust story. I found no mainstream tool that diffs the *transitive assumption set* between two revisions and reports it as a first-class review artifact. That is [INFERENCE] from a non-exhaustive search, and it is the most plausibly novel engineering piece.
5. **API/semver tools are syntactic or type-level.** cargo-semver-checks, the archived rust-semverver, japicmp, revapi, `elm diff`/`elm bump`, and api-extractor establish *signature/type* compatibility, never *behavioral* compatibility. Elm's "enforced semver" is enforced only for types. These tools are the UX template for A, not its semantic precedent.
6. **SemanticMerge and Difftastic are syntactic.** They work on structure or the AST and say nothing about behavior.
7. **Plausibly novel:** an integrated, proof-producing, *spec-level* diff that works over (i) requires/ensures, (ii) termination/panic/effect attributes, (iii) the transitive closure of spec definitions and axioms, with a strict three-valued verdict (proved / refuted with counterexample / unknown) and independently checkable certificates. That combination, used as a gate for wholesale reimplementation, is a *combination* claim, not a technique claim.

---

## 1. Behavioral subtyping and spec refinement (the logical core of A)

### 1.1 Liskov & Wing, "A Behavioral Notion of Subtyping", TOPLAS 16(6), 1994
- URL: https://dl.acm.org/doi/10.1145/197320.197383
- Problem: when can a subtype's objects replace a supertype's objects without surprising clients?
- Rule (methods): contravariant precondition (`pre_super ⇒ pre_sub`) and covariant postcondition. The postcondition rule is often stated under the old precondition: `pre_super ∧ post_sub ⇒ post_super`. The paper adds invariant and history (constraint) rules.
- Relation: A's classification (stronger guarantee / relaxed precondition / weaker guarantee) is exactly these two implications plus their converses. "Equivalent" = both directions hold.
- America (1991, "Designing an object-oriented programming language with behavioural subtyping", REX workshop, LNCS 489) predates it with the same pre/post rule. Cite both. [Bibliographic detail from memory, not re-fetched.]

### 1.2 Dhara & Leavens, "Forcing Behavioral Subtyping Through Specification Inheritance", ICSE 1996
- URL: https://dl.acm.org/doi/10.5555/227726.227772 ; tech report: https://www.cs.ucf.edu/~leavens/tech-reports/ISU/TR06-20/TR.pdf (later journal version below)
- Idea: rather than *checking* that an override refines the inherited spec, *construct* the effective spec by joining the inherited and new specs ("specification inheritance", JML `also`). Behavioral subtyping then holds by construction.
- Relation: this gives an alternative design for B. Make the candidate's effective contract `old_spec also new_spec`, so the frozen spec can never be weakened silently. The cost is that the candidate must also verify against the old spec, which is what B wants anyway.

### 1.3 Leavens & Naumann, "Behavioral Subtyping, Specification Inheritance, and Modular Reasoning", TOPLAS 37(4), 2015
- URL: https://dl.acm.org/doi/10.1145/2766446 (TR06-20/TR06-36 at the UCF links above; TR06-36 "Behavioral Subtyping is Equivalent to Modular Reasoning")
- Result: behavioral subtyping, defined as spec *refinement* ("every correct implementation of the sub-spec is a correct implementation of the super-spec"), is *equivalent* to the soundness of supertype-based modular reasoning.
- Relation: this gives the semantic justification for A's "stronger guarantee" verdict. If `new ⊑ old` (new refines old), every client proof made against `old` stays valid. The tool can state this as its guarantee. Refinement in their sense is semantic (on sets of implementations); the pre/post implication pair is a *sufficient* syntactic check for it, not a necessary one. One case where the pair is too strict: the specs differ only in how they constrain outputs on inputs outside `pre_old`. The pair handles that correctly, because it is conditioned on `pre_old`. Two-state postconditions referring to `old(...)` need care. [INFERENCE: exact boundary depends on Rattle's ensures semantics.]

### 1.4 Findler & Felleisen
- "Contract Soundness for Object-Oriented Languages", OOPSLA 2001. URL: https://dl.acm.org/doi/10.1145/504282.504283 ; PDF https://www2.ccs.neu.edu/racket/pubs/oopsla01-ff.pdf
- Findler, Latendresse & Felleisen, "Behavioral Contracts and Behavioral Subtyping", ESEC/FSE 2001. URL: https://dl.acm.org/doi/10.1145/503271.503240
- Problem: runtime contract checking with *correct blame* under inheritance. Checks pre/post *and* the subtyping implications at runtime, on the actual values. Hierarchy violations blame the class author.
- Relation: this is the dynamic counterpart. It is useful for A as a **counterexample oracle**. When the static implication check is "unknown", run both contracts on concrete/generated inputs, find a witness `x` with `pre_old(x) ∧ ¬pre_new(x)`, and report it as a concrete precondition-strengthening counterexample. It also gives the blame vocabulary: a weaker postcondition is the *implementation author's* breach of the old contract, and a stronger precondition breaks *callers*.

### 1.5 Verdict
The pre/post refinement rule is textbook, more than 30 years old, and present in JML, Eiffel (require else / ensure then), Spec#, Dafny traits/refinement, and Ada/SPARK `Pre'Class` / `Post'Class`. Do not claim it as a contribution. The engineering content is in: (a) handling *all* of Rattle's guarantee dimensions (termination, panics, effects, confinement, axioms), not just pre/post; (b) the dependency closure of spec definitions; and (c) a sound three-valued outcome with certificates.

---

## 2. Relational verification & product programs (needed only if A/B compares *code*)

### 2.1 Benton, "Simple Relational Correctness Proofs for Static Analyses and Program Transformations", POPL 2004
- URL: https://dl.acm.org/doi/10.1145/964001.964003 [URL from memory]
- Relational Hoare Logic (RHL): judgments `c1 ~ c2 : Φ ⇒ Ψ` relate two programs' runs, with Φ and Ψ relations on pairs of states.
- Relation: if A must ever say "same behavior even though the specs are identical", or B must say "the new implementation is observationally equivalent to the old one", that is an RHL judgment. For *spec* comparison, it is unnecessary.

### 2.2 Barthe, Crespo & Kunz, "Relational Verification Using Product Programs", FM 2011, LNCS 6664, 200–214
- URL: https://link.springer.com/chapter/10.1007/978-3-642-21437-0_17
- Builds a single "product" program whose ordinary (1-program) verification implies the relational property. This reuses standard verifiers. Follow-ups: asymmetric products for ∀∃ properties ("Beyond 2-Safety", FM 2013); Barthe, D'Argenio & Rezk, "Secure Information Flow by Self-Composition" (CSFW 2004) for the self-product.
- Relation: this is the standard reduction if the tool ever needs code-level relational checks in AnTT. Generate a product Rattle function and verify it with the existing pipeline. [INFERENCE: feasible only if Rattle's verifier can take a synthesized function; check with the frontend notes.]

### 2.3 Godlin & Strichman — Regression verification
- "Inference rules for proving the equivalence of recursive procedures", Acta Informatica 45(6):403–439, 2008. PDF: https://ofers.dds.technion.ac.il/publications/for_amir.pdf
- "Regression Verification", DAC 2009, 466–471. URL: https://dl.acm.org/doi/10.1145/1629911.1630034
- "Regression verification: proving the equivalence of similar programs", STVR 23(3), 2013. URL: https://onlinelibrary.wiley.com/doi/10.1002/stvr.1472
- Problem: prove two *closely related* versions equivalent (partial or total equivalence) without a functional spec. Recursion is matched pairwise, and matched calls are replaced by the same uninterpreted function (the "proof rule for mutual termination / partial equivalence").
- Author supplies: two programs (plus optionally the function mapping). System generates: verification conditions per matched function pair, discharged by CBMC or another bounded checker.
- Assumptions: a syntactic correspondence between the versions. Equivalence is relative to matched callees.
- Implementation replacement: **poor**. It relies on structural similarity, and wholesale rewrites break the call mapping. That is precisely B's scenario, and a key reason B should check against the *spec*, not the old code.
- Evidence: no independently checkable proof object in the classic tool (RVT).
- Follow-ups: "Regression verification of unbalanced recursive functions with multiple calls" (arXiv 2207.14364); Felsing et al., "Automating regression verification" (ASE 2014, Horn-clause based, invariant inference) [from memory].

### 2.4 SymDiff and Differential Assertion Checking (Lahiri et al.)
- Lahiri, Hawblitzel, Kawaguchi, Rebêlo, "SymDiff: A Language-Agnostic Semantic Diff Tool for Imperative Programs", CAV 2012 (tool paper), LNCS 7358. URL: https://link.springer.com/chapter/10.1007/978-3-642-31424-7_54 ; MSR page https://www.microsoft.com/en-us/research/publication/symdiff-a-language-agnostic-semantic-diff-tool-for-imperative-programs/
- Works on Boogie (front ends exist for C, C#, x86). It checks equivalence of procedure pairs, using Boogie VC generation plus Z3 for loop-free and call-free fragments. Loops are converted into recursion and matched callees are abstracted as uninterpreted functions. Non-equivalence produces a *counterexample trace displayed on both versions*, which is the "semantic diff" UX.
- Lahiri, McMillan, Sharma, Hawblitzel, "Differential Assertion Checking", ESEC/FSE 2013. PDF: https://www.microsoft.com/en-us/research/wp-content/uploads/2013/03/paper_submitted.pdf
  - Question: does v2 fail an assertion on an input where v1 passes it? ("relative correctness"). It reduces this to safety of a composed program, which uses standard verifiers and invariant inference. Users write *relative* specs (mutual summaries).
- Applications listed by the authors: interprocedural equivalence, cross-version compiler validation, approximate-transformation safety, and semantic change-impact analysis (Gyori, Lahiri, Partush, "Refining Interprocedural Change-Impact Analysis using Equivalence Relations", ISSTA 2017; TR https://mir.cs.illinois.edu/gyori/publications/tr-scia.pdf, arXiv 1609.08734).
- Supports implementation replacement? Partially. Equivalence fails on rewrites that change intermediate structure, unless the user supplies coupling invariants or mutual summaries.
- Independent evidence: no. The result is an SMT verdict (UNSAT), with no certificate.
- Relation to our tool: SymDiff is **the closest "semantic diff" precedent**, but it diffs *code behavior*. DAC's "relative correctness" corresponds to "no new contract violations", which is the *implementation-side* analogue of A's weaker/stronger verdict. Borrow from SymDiff: (i) the two-sided counterexample display; (ii) treating unchanged callees as uninterpreted to keep checks modular. That is the spec analogue of "compare only the changed contract given the same callee contracts".

### 2.5 Change-impact analysis
- Classic syntactic/dependency-based CIA (Arnold & Bohner 1996, Ren et al. "Chianti", OOPSLA 2004) over-approximates the affected code. Semantic CIA (Gyori et al., above) prunes it using equivalence proofs.
- Relation: A needs exactly the *spec dependency closure*, meaning which spec definitions, lemmas, and axioms each contract transitively mentions. It is a classic reverse-dependency computation, done on spec terms instead of code. The established technique is reachability over a definition graph. The Rattle-specific part is getting the right graph: which items are "spec-relevant", including opaque/transparent definitions and unfolding. [INFERENCE]

---

## 3. Translation validation (proof-per-run instead of verifying the transformer)

### 3.1 Pnueli, Siegel, Singerman, "Translation Validation", TACAS 1998, LNCS 1384
- URL: https://link.springer.com/chapter/10.1007/BFb0054170
- Instead of verifying the compiler, check *each run's* output against its input (Signal → C).
- Relation to B: this is conceptually the same move. Do not trust the implementer (AI agent); validate each produced artifact against the frozen source of truth. In B, the "source" is the spec, not a source program.

### 3.2 Necula, "Translation Validation for an Optimizing Compiler", PLDI 2000
- URL: https://dl.acm.org/citation.cfm?id=349314 ; PDF https://people.eecs.berkeley.edu/~necula/Papers/tv_pldi00.pdf
- Validated GCC IL transformations with simulation relations inferred heuristically. Effort was comparable to implementing one pass. Related: proof-carrying code (Necula, POPL 1997), which is the "independently checkable evidence" idea.

### 3.3 Lopes, Lee, Hur, Liu, Regehr, "Alive2: Bounded Translation Validation for LLVM", PLDI 2021
- URL: https://dl.acm.org/doi/10.1145/3453483.3454030 ; PDF https://users.cs.utah.edu/~regehr/alive2-pldi21.pdf
- Checks *refinement* (target ⊑ source, with undef/poison semantics) per function, automatically with Z3. Loops are unrolled to a bound, so the check is **bounded**: it can miss bugs, and it is designed for no false alarms. Found 47 new LLVM bugs by running over LLVM's unit tests.
- Lessons for us:
  - The *direction* matters (refinement, not equivalence), and UB/nondeterminism makes "refines" the only sensible notion. Rattle's panics and non-termination play the role of UB. A function that may panic is a *less defined* spec, and `#[never_panics]` is a guarantee whose removal is a weakening. [INFERENCE on Rattle attribute semantics]
  - Alive2 reports **"Couldn't prove the correctness"** / timeouts separately from "Transformation doesn't verify!" with a counterexample. This is the exact proved/refuted/unknown discipline A requires. [From Alive2 tool output conventions; detail not re-fetched.]
  - Bounded results must be labeled as bounded. They must never be reported as "equivalent".

---

## 4. Syntactic/structural diff and merge (what they do *not* do)

- **Difftastic** (Wilfred Hughes), https://difftastic.wilfred.me.uk/. Parses with tree-sitter and computes a minimal *AST* diff by graph search (Dijkstra over syntax-node pairs). Reformatting shows as no change. It has no semantics: renaming a variable or flipping `<` to `<=` are both just tree edits, with no notion of meaning.
- **SemanticMerge** (Códice Software / Plastic SCM, ~2013, product since folded into Plastic/Unity). It parses files into declarations (classes, methods) and diffs and merges at declaration granularity, tracking *moved/renamed* members. It is "semantic" only in the marketing sense. It does structural matching, and the per-method text merge is still textual. [From product docs/recollection; the product site is no longer canonical.]
- Relation: for A, a declaration-level structural matcher is still needed as a *front stage*, pairing old and new items (`fn foo` ↔ `fn foo`, renamed or moved). SemanticMerge-style matching is enough there. Everything after pairing must be logical.

---

## 5. API / semver compatibility tools — what they establish

| Tool | Input | Establishes | Does *not* establish |
|---|---|---|---|
| **cargo-semver-checks** (Predrag Gruevski) https://github.com/obi1kenobi/cargo-semver-checks | rustdoc JSON of baseline and current, queried via Trustfall; 245+ lints (2026 project-goal page https://goals.rust-lang.org/2026/cargo-semver-checks.html) | Specific *known* breaking-change patterns in the public API: item removed, signature changed, trait bound added, enum made non-exhaustive, feature removed (Cargo.toml) | Behavioral change; lints are a curated list, so the check is unsound by design (false negatives) |
| **rust-semverver** https://github.com/rust-lang/rust-semverver | compiler-internal type comparison (GSoC 2017) | Type-level change classification into patch/minor/major | Behavior. **Archived 2024-04-05**, deprecated in favor of cargo-semver-checks / cargo-public-api |
| **japicmp** https://siom79.github.io/japicmp/ | Java bytecode (jar vs jar) | Binary and source compatibility per JLS ch. 13 | Behavior |
| **revapi** https://revapi.org/ | Java (extensible analyzers) | Binary/source compatibility with configurable severities and "difference transforms" (accept/justify a break) | Behavior |
| **Elm `elm diff` / `elm bump`** https://github.com/elm/compiler (`elm publish` refuses a wrong version) | Exposed module type signatures | Enforced semver **for types**. The version bump is computed, not chosen | Behavior (a function can change its meaning in a PATCH release) |
| **API Extractor** https://api-extractor.com/ | TS `.d.ts` rollup | A checked-in `*.api.md` report; CI fails when the report changes without being committed. This makes API *review* explicit | Behavior; compatibility *classification* (it only reports "changed") |

Takeaways for our tool:
- Every one of these establishes *signature* compatibility only. The semantic-diff tool is the "behavioral" column these tools leave empty.
- UX patterns worth copying:
  - (i) API Extractor's **checked-in report**. Commit a canonical "guarantee report" (normalized contracts, attributes, assumption set) next to the code. Any change shows up as a reviewable diff, and CI fails if the report is stale. This is the cheapest robust mechanism for B's "frozen spec / detect spec changes". The hash or report is the authority.
  - (ii) Elm's **computed version bump**: map the verdict lattice to MAJOR (weaker guarantee or stronger precondition), MINOR (stronger guarantee or relaxed precondition), PATCH (equivalent).
  - (iii) revapi's **justified-break transforms**: an explicit, reviewable acceptance of a weakening, which is how a human signs off on a deliberate contract weakening.
  - (iv) cargo-semver-checks' honesty: its docs present it as a linter that catches known breaking-change patterns, not a proof of compatibility. Our tool must be equally explicit about "unknown".

---

## 6. Verification-aware languages: refinement, re-verification, spec tracking

### 6.1 Dafny module refinement (`refines`, abstract modules)
- Docs: https://dafny.org/dafny/DafnyRef/DafnyRef (Modules / Module refinement); tutorial https://dafny.org/latest/OnlineTutorial/Modules
- The developer writes `abstract module P` with specs and possibly bodiless methods, then `module M refines P` supplying bodies or strengthening. Dafny checks M's bodies against the inherited specs. Refinement is *syntactic-superposition*: the refining module may add `ensures` but may not weaken them, and may supply bodies for bodiless declarations. Abstract imports (`import A : P`) let clients depend only on P.
- B support: **yes, in spirit.** Swapping in a new `M' refines P` gets re-verified against P. P is the frozen authority, *as long as nobody edits P*. Dafny doesn't detect or diff edits to P across versions; that's left to VCS.
- Cross-version: no. Refinement relates two modules in *one* program, not two revisions. The Rattle analogue would be "treat old revision's contracts as abstract module, new revision as refinement". [INFERENCE] That is a direct design pattern for B.
- Trait method overriding in Dafny similarly requires the override's spec to refine the trait spec. [From the reference manual; not re-fetched.]

### 6.2 Dafny proof dependencies / "Identifying specification problems" (v4.4, 2023)
- https://dafny.org/blog/2023/10/27/proof-dependencies/
- Reports which program elements (assumptions, requires, axioms, `{:axiom}`, assume statements, function definitions) each proof *used*. It also flags vacuous proofs (contradictory preconditions), unused requires, and the like. `dafny verify --log-format` or `--warn-*` options expose this. [option names not re-checked]
- Relation: closest existing feature to B's "surface trusted assumptions", and to A's "changed assumptions" class, *within one version*. Diffing proof-dependency sets across two versions is not offered. [INFERENCE from docs read so far]
- Also relevant: "Verifying Verified Code" (arXiv 2107.00723), an AWS case study on auditing Dafny-verified code, which motivates spec review; DafnyCert (arXiv 2611.15548) certifies spec *strength*/determinacy; MutDafny (arXiv 2511.15403) uses mutation to find weak specs. These address "is the spec strong enough", which is orthogonal to but complementary with "did the spec get weaker".

### 6.3 Verus / F*
- I found no Verus or F* tool that diffs specifications across versions (search 2026-12; not exhaustive). Verus separates `spec`/`proof`/`exec` modes and has `#[verifier::external_body]` / `assume_specification` / `admit` as trusted escape hatches. Auditing those is manual grep or review. [Feature names from memory; verify before citing in a paper.] F* has `--report_assumes` / `admit` warnings and interface (`.fsti`) files. The `.fsti` is a frozen interface the `.fst` must satisfy, which gives B-style separation within one version. [from memory]

### 6.4 Why3 sessions
- Docs: https://why3.org/doc/manpages.html (`why3 replay`, `why3 session`); Bobot, Filliâtre, Marché, Melquiond, Paskevich, "Preserving User Proofs Across Specification Changes", VSTTE 2013, LNCS 8164. PDF http://tertium.org/papers/vstte-13.pdf
- The session file stores, per goal: a *shape* (a normalized hash of the goal formula), the provers and results, and transformations. After an edit, goals are *paired* old↔new by name and shape similarity. Unchanged goals keep their proof status, and changed ones are marked obsolete and re-run. `why3 replay` re-checks everything for regression.
- Relation: this is **the established mechanism for "detecting changed obligations"**. Goal-shape hashing is effectively a semantic-ish fingerprint of each VC. For A/B it suggests fingerprinting each *normalized* contract and its closure, so that "unchanged" is decided by hash before any prover runs, and pairing renamed items by shape. It does not classify *how* a goal changed (stronger or weaker). It only knows equal vs. different.

### 6.5 SPARK / GNATprove
- https://docs.adacore.com/spark2014-docs/html/ug/en/source/how_to_run_gnatprove.html ; blog https://www.adacore.com/blog/gnatprove-tricks-and-tips-minimizing-rework
- Built on Why3. It stores per-check proof results in session files and supports `--replay`. Recompilation is timestamp/ALI-based. Spec/body separation (`.ads` / `.adb`) with `Pre`/`Post` in the spec lets a body be replaced and re-proved against an unchanged spec, which is B within one version. `Pre'Class`/`Post'Class` + `--` LSP checks enforce the behavioral-subtyping rule for overriding (Ada 2012 / SPARK RM). [`'Class` subtyping semantics from memory]
- `pragma Assume`, `Annotate (GNATprove, False_Positive, …)` and `SPARK_Mode => Off` bodies are trusted escape hatches. GNATprove can list them in its summary (`gnatprove.out`) [INFERENCE on exact report content], which gives per-version assumption surfacing.

### 6.6 Frama-C / WP
- https://frama-c.com/fc-plugins/wp.html ; manual https://frama-c.com/download/frama-c-wp-manual.pdf (§2.3.5 replaying scripts); proof strategies, TACAS 2024 (https://link.springer.com/chapter/10.1007/978-3-031-57246-3_18)
- WP uses a per-goal cache and stores scripts. Replay re-checks them. ACSL behaviors and `assigns` clauses are the contract. Report plugins can list proved, unproved, and assumed properties ("Report" plugin with consolidated status: `valid under hypotheses`, `considered valid`). That consolidated status is a **dependency-aware assumption report**, but it is still per version.

### 6.7 Lean `#print axioms`
- `Lean.collectAxioms`: https://leanprover-community.github.io/mathlib4_docs/Lean/Util/CollectAxioms.html
- Lists all axioms a constant transitively depends on, including `sorryAx`, `Classical.choice`, `propext`, `Quot.sound`, and user `axiom`s. It is the de facto "trusted assumptions" audit in Lean.
- **Known pitfalls** (they matter for our soundness):
  - It did not collect axioms referenced by *other axioms' types*: lean4 issue #8840 https://github.com/leanprover/lean4/issues/8840.
  - Imported inductives were under-reported because of a cached in-progress sentinel: #15226 https://github.com/leanprover/lean4/issues/15226.
  - Mutual inductives under `module` were deterministically under-reported: #17128 https://github.com/leanprover/lean4/issues/17128 (open as of 2026-12).
  - Implementation changed to on-demand collection: PR #15556 https://github.com/leanprover/lean4/pull/15556.
- Lesson: the assumption closure must be computed by the **kernel or checker on the checked terms**, not by a frontend over source. Even then it needs tests for mutual and imported definitions. A semantic diff should report `axioms(new) \ axioms(old)` and `axioms(old) \ axioms(new)` per item, computed that way.

### 6.8 Diffo (He, Zhao, Chen, arXiv 2612.15219, Dec 2026)
- https://arxiv.org/abs/2612.15219 (abstract read)
- Problem: "verified in Lean" models diverge from the original code. The paper gives conditions under which theorems about a model *transfer* to the original, and five exhaustive reasons they fail (mechanized in Lean). The tool pairs executable Lean definitions with originals and runs property-based differential testing. It found 148 errors across 34 models. It also reports that only 7.2% of 279 surveyed repos run the original and the model on shared inputs.
- Relation: very recent and adjacent. Its target is the **model↔code gap**, not version↔version. It confirms that the community is starting to treat "what does the proof actually guarantee" as an auditing problem. Rattle avoids the model↔code gap by construction, since contracts are on the code itself [INFERENCE from project framing], so Diffo's problem is not ours. Its *differential testing as counterexample source* is directly reusable for A's "refuted" evidence when the prover cannot decide.

---

## 7. Contract-aware / verification-aware code review

- I found no established product that presents a PR as "these guarantees got weaker or stronger, here is the proof". The nearest neighbors:
  - API Extractor report diffs (type-level, §5).
  - Why3/GNATprove session diffs (obligation-level status, §6.4–6.5).
  - Dafny proof dependencies (per-version assumptions, §6.2).
  - Industrial practice (AWS, per "Verifying Verified Code", arXiv 2107.00723) of having humans review spec diffs because specs are the trusted part. [INFERENCE: characterization of the paper's lessons from its abstract/known content]
- Recent LLM-era work, such as "Execution-Grounded Specification Induction for Compatibility Auditing" (arXiv 2612.12648), *infers* specs to audit compatibility. I did not read it. It is listed only as a lead to check for overlap before any novelty claim.

---

## 8. Proof-producing program comparison / independently checkable evidence

- Translation validation lineage, from proof-carrying code (Necula 1997) through certified TV with Coq/Isabelle checkers, e.g. CompCert's validated passes (Tristan & Leroy, POPL 2008 "Formal verification of translation validators"): the *validator* is verified, so each "yes" is trustworthy without trusting a solver. [from memory]
- SMT proof certificates (Z3 proofs, cvc5 Alethe/LFSC proofs checked by Carcara or Lean/Isabelle reconstruction) let solver-based UNSAT verdicts be checked independently. [general knowledge; not re-fetched]
- SymDiff, regression verification, Alive2, and semver tools all produce **no** independent certificate.
- Relation: if AnTT produces checkable proof terms for `pre_old ⇒ pre_new` and `pre_old ∧ post_new ⇒ post_old`, the diff verdict "stronger/equivalent" becomes a re-checkable artifact. That is uncommon among diff tools, and it is the strongest differentiator over SymDiff-class tools. [INFERENCE: depends on what AnTT emits; see the SrcAnttChecker notes.]

---

## 9. Classification

### 9.1 Established techniques (cite; do not claim)
- Spec refinement / behavioral subtyping implications (Liskov–Wing 1994; America 1991; Dhara–Leavens 1996; Leavens–Naumann 2015).
- Runtime contract checking with blame (Findler–Felleisen 2001).
- Code equivalence / relative correctness across versions (Godlin–Strichman; SymDiff; DAC).
- Relational logics and product programs (Benton 2004; Barthe et al. 2004/2011).
- Translation validation and refinement checking with UB (Pnueli 1998; Necula 2000; Alive2 2021).
- Obligation fingerprinting and proof replay across edits (Why3 sessions, VSTTE 2013; GNATprove; Frama-C WP).
- Per-theorem axiom/assumption reporting (Lean `#print axioms`; Dafny proof dependencies; Frama-C consolidated status).
- Signature-level semver classification and checked-in API reports (cargo-semver-checks, Elm, japicmp, revapi, API Extractor).
- Structural/AST diff and declaration matching (Difftastic, SemanticMerge).

### 9.2 Established technique applied to Rattle (honest framing: "we implemented X for Rattle/AnTT")
- The pre/post refinement check per function pair, discharged in AnTT.
- Spec-dependency closure (reverse dependency graph over spec definitions).
- Re-verifying a replacement implementation against the old revision's contracts (Dafny `refines` / SPARK spec-body pattern, across revisions).
- A checked-in normalized "guarantee report" with CI staleness check (API Extractor pattern).
- Mapping verdicts onto a semver bump (Elm pattern).

### 9.3 Existing capability with poor ergonomics (real but modest contribution)
- Spec-change detection in verified codebases. Today it is done by human review of VCS diffs; no tool tells you "this PR weakened `ensures` of `foo`". Why3 can tell you that an obligation *changed* but not in which direction.
- Assumption diff. Every system reports per-version assumptions, and to my knowledge none diffs them across revisions as a review gate (search not exhaustive).
- Non-pre/post guarantee dimensions (termination, panic-freedom, effects, confinement) are tracked by verifiers, but semver and diff tools ignore them.

### 9.4 Potentially novel combination (defensible only as a combination)
- One tool that (1) pairs items across revisions, (2) classifies each guarantee dimension in a lattice (pre/post implication, attribute add/remove, effect-set inclusion, axiom-set delta), (3) discharges the implications in the *same* proof assistant the language uses, emitting re-checkable proofs, (4) separates proved / refuted (with concrete counterexample from solver models or differential execution) / unknown (timeout, incompleteness), and (5) uses the frozen old contracts as the acceptance gate for a wholesale replacement produced by an AI agent.
- Each piece is known; I found no system that does all five. [INFERENCE, limited search]

### 9.5 Unresolved novelty claims (do not make without more searching)
- "First semantic diff for contracts". Check for JML-era tools (ESC/Java2 / OpenJML spec inheritance checks), KeY's proof-reuse work (Klebanov, "Proof reuse", in the KeY book; Beckert/Klebanov "Proof reuse for deductive program verification", SEFM 2004), and Eiffel/AutoProof. KeY proof reuse in particular adapts proofs across program *versions*. [from memory; must check]
- "First to surface new axioms in AI-generated replacements". Verus/Lean CI scripts that grep for `admit`/`sorry`/`axiom` are common practice, even if not published.
- Any claim about counterexample quality versus SymDiff.
- Overlap with arXiv 2612.12648 (spec induction for compatibility auditing), which I have not read.

---

## 10. Implications for the semantic-diff / replacement tool

### 10.1 Concrete design taken from prior art
1. **Pairing stage (SemanticMerge/Difftastic, Why3 shape pairing).**
   - Match items by path. Fall back to signature plus normalized-contract hash for renames and moves.
   - Unmatched items are "added" or "removed". Removing a public item is a weakening (it breaks callers), as in semver tools.
2. **Normalization and fingerprint (Why3 shapes).**
   - Hash each item's elaborated contract *and* the hashes of its spec-dependency closure, Merkle-style.
   - Equal fingerprints mean "unchanged" with no prover call. The hash is the cheap frozen-spec authority for B.
   - [INFERENCE] Hash the elaborated or kernel-level terms (post name resolution, post macro expansion), not source text.
3. **Verdict lattice per item** (Liskov–Wing; Alive2 refinement direction):
   - `P_rel` = proved `pre_old ⇒ pre_new`; `P_str` = proved `pre_new ⇒ pre_old`.
   - `Q_str` = proved `pre_old ∧ post_new ⇒ post_old` (new guarantees at least the old). `Q_wk` = the converse direction under the appropriate precondition.
   - Equivalent = all four. Report each implication separately, as proved / refuted(cex) / unknown(reason: timeout, incomplete, unsupported construct). Never collapse unknown into either side.
4. **Attribute dimensions.** Treat each as a boolean guarantee with a fixed direction: `#[total]`, `#[never_panics]`, effects ⊆, confinement / `#[unconfined]` (direction TBD). For example, removing `#[never_panics]` = weaker guarantee, and growing the effect set = weaker. [INFERENCE: exact semantics per Rattle attribute must come from the SrcLogicContracts / SrcFrontendCli notes.] This is Alive2's "less UB = refinement" idea.
5. **Assumption delta (Lean `collectAxioms`, Dafny proof deps).**
   - Compute the transitive axiom/trusted-item set per item *from checked terms* in AnTT.
   - Report it as added, removed, or unchanged. Any added assumption makes the verdict at best "changed assumptions", regardless of the implication results.
   - Add regression tests for mutual and imported definitions (the Lean #8840/#15226/#17128 failure modes).
6. **Counterexamples.**
   - Primary source: a solver model for the negated implication. Secondary: differential execution of both contracts as executable predicates on generated inputs (Findler–Felleisen dynamic checking; Diffo-style differential testing).
   - A counterexample must be *validated* by evaluating the predicates concretely before it is reported as "refuted". Solver models over uninterpreted functions can be spurious.
7. **Replacement gate (B).**
   - Freeze `old_contracts` plus fingerprint. Verify the candidate implementation against `old_contracts`, which is the Dafny `refines` / SPARK spec–body pattern.
   - Separately, run A on `old_contracts` vs `candidate_contracts` and *reject* any weakening, added assumption, or unknown unless it is explicitly justified (revapi-style justification transforms, checked into the repo and reviewed).
   - Spec inheritance (Dhara–Leavens) is the alternative: the candidate's effective contract = old ∧ new.
8. **Report artifact (API Extractor).**
   - Commit a canonical guarantee report. CI fails if it is stale.
   - Optionally map the result to a semver bump (Elm).
   - Attach proof terms so a third party can re-check "stronger/equivalent" verdicts with AnTT alone.

### 10.2 Risks
- **Vacuity.** If `pre_new` is unsatisfiable, every postcondition implication holds trivially. Check satisfiability of `pre_old`/`pre_new` and flag vacuous results, as Dafny proof dependencies do for contradictory assumptions.
- **Definition drift hidden behind unchanged names.** If `is_sorted` changes its body, `ensures is_sorted(r)` looks textually identical but is a different guarantee. The closure fingerprint must catch this. The implication check must then compare *old-definition* vs *new-definition* versions, so both revisions' spec definitions have to live in one AnTT context under distinct names (renaming/namespacing of the old revision). [INFERENCE: feasibility depends on AnTT import and namespace model]
- **Opaque/abstract spec functions.** If both versions mention an uninterpreted or opaque function, implications may be unprovable even when semantically true. Report "unknown", not "weaker".
- **Two-state specs (`old(·)`), heap/ownership framing, effects.** The pre/post rule must be lifted to the frame or effect model. This is where most of the textbook's fine print lives; see Leavens–Naumann §on frames.
- **Termination/totality as a guarantee.** Changing a decreases measure doesn't change the guarantee. Removing totality does. Do not diff measures syntactically.
- **Timeouts and nondeterminism of SMT/automation.** Per Dafny's brittleness notes (https://dafny.org/blog/2023/12/01/avoiding-verification-brittleness/), a verdict can flip between versions of the solver. Record tool/solver versions and resource limits with every verdict.
- **Trusting the assumption collector.** Lean shows that axiom collection has had real under-reporting bugs, so the collector is part of the TCB.
- **Generics/traits.** Behavioral subtyping for trait impls is the per-impl version of the same rule. Changing a trait's spec affects every impl and caller. [INFERENCE on Rattle trait support]

### 10.3 Open questions
1. Does AnTT emit independently re-checkable proof objects for discharged implications, or only a verdict? This determines whether "certificate" is a real claim. (→ SrcAnttChecker)
2. Can two revisions' spec definitions coexist in one AnTT context (namespacing the old one) so cross-version implications can be stated? (→ SrcFrontendCli/SrcAnttChecker)
3. What are the precise semantics and directions of `#[total]`, `#[never_panics]`, `#[unconfined]`, and effects? Which are checked and which are trusted? (→ SrcLogicContracts)
4. What exactly counts as a "trusted assumption" in Rattle (axioms, extern/trusted fns, admitted lemmas, unchecked attributes)? Can its closure be computed on checked terms?
5. Is a code-level equivalence mode (product programs / SymDiff-style) wanted for items whose specs are unchanged but whose bodies change? Prior art says this is hard for wholesale rewrites, so it should probably be out of scope for B.
6. Novelty diligence before publishing: KeY proof reuse across versions, OpenJML spec-inheritance checking, arXiv 2612.12648, and any Verus/Lean "spec diff" CI tools.
