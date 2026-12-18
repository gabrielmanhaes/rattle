# Prior art: replaceable implementations under fixed specifications

Scope: spec/impl separation, refinement, attaching specs to code you do not control,
synthesis, LLM-generated verified code, spec adequacy, spec gaming, "spec as durable
artifact". Feeds capability **B** (disposable implementations) and confirms parts of **A**
(semantic diff; behavioral subtyping is covered briefly in §2.3).

Evidence conventions:
- Repository facts: `path:line`, relative to `/home/gabriel/rattle`.
- External facts: URL. Sources from 2024–2026 were found with web search, and their content
  comes from search snippets or summaries. Pages I did not open are marked
  **[snippet]**. Classic results (Dafny, SPARK, JML, Why3, F*, refinement calculus, PCC)
  come from well-known primary sources and are cited by their canonical URL.
- **[INFERENCE]** marks my own reasoning that no source states.

---

## 0. Rattle anchors relevant to replacement (verified in repo)

| Fact | Evidence |
|---|---|
| Verification is modular: a caller sees only the callee's contract, never its body. So an implementation can be swapped without re-verifying callers, provided the contract is unchanged. | `skills/rattle/SKILL.md:19` ("a caller never sees a body") |
| The project's own agent rules forbid passing by weakening a contract, strengthening a `requires`, or adding `proved = False`, `unproved` or `axioms`. This is the spec-gaming threat model, stated as policy and not enforced by a tool. | `skills/rattle/SKILL.md:24` |
| `--unproved` builds skip all proofs and give no guarantees. | `rattle/README.md:42` |
| AnTT `axiom`s are refused unless the project lists them under `"axioms"`. This is an explicit, machine-readable trusted base. | `skills/antt/SKILL.md:169`; example `rattle/tests/prover/axioms/postulates/antt-project.json` (`"axioms": ["Postulates.digit", "Prim.Axiom.lem"]`) |
| **An in-repo precedent for replacement.** An `asm fn` pairs a Rattle *reference* body with machine code. "The code and the reference meet one contract, which allows one answer", "Callers see only the contract", and an unproved build runs the reference. Proof obligation: `Implements` (`f-asm-by_hand`). | `rattle/logic/assembly/README.md:3,21-23,29` |
| `asm fn` verdicts depend on build configuration (processor features). "If just one does, or the program has foreign code, there is no verdict." Guarantees are configuration-relative. | `rattle/logic/assembly/README.md:54` |
| Effect limits for `asm fn` go in `specs/Allows.antt` (`no_more`). Effect specs live in `specs/` files, not next to the code. | `rattle/logic/assembly/README.md:67` |

[INFERENCE] Rattle already has a two-implementation, one-contract pattern (`asm fn`), and its
contract is deterministic ("allows one answer"). That makes it the closest internal analogue
to "a disposable candidate checked against a frozen contract". The difference is that
general functions may have nondeterministic or under-specified contracts. In that case two
implementations that both satisfy the contract are *not* observationally equivalent.

---

## 1. Per-item analysis (highly relevant items)

Fields: **P** problem · **Auth** what the developer authors · **Gen** what is generated ·
**Ver** what is verified · **Asm** assumptions · **Repl** supports implementation
replacement? · **XV** cross-version reasoning? · **Ev** independently checkable evidence? ·
**Lim** limitations · **Rel** relation to our tool.

### 1.1 Dafny: abstract modules, `refines`, module replacement
Docs: https://dafny.org/latest/DafnyRef/DafnyRef#sec-module-refinement ,
https://dafny.org/latest/DafnyRef/DafnyRef#sec-module-abstraction

- **P**: Write code against an interface and provide several implementations.
- **Auth**: an `abstract module` with bodiless methods and contracts; a concrete
  `module M refines A` that fills in bodies; clients parameterized with `import A : Abs`.
- **Ver**: each refining body against the inherited contract. Refinement may *add*
  ensures and bodies but cannot weaken inherited contracts. Clients are verified once
  against the abstract module.
- **Repl**: **Yes, and this is the canonical mechanism.** The client is untouched and the new
  module re-verifies against the frozen abstract one.
- **XV**: No. Dafny does not compare two versions of an abstract module.
- **Ev**: Verifier verdicts, no proof certificate. Dafny also has `dafny audit`, which
  reports assumptions such as `{:axiom}`, `assume`, `{:extern}` and bodiless functions. That is the
  closest existing "trusted-assumption surfacing" command (https://dafny.org/latest/DafnyRef/DafnyRef#sec-dafny-audit).
  Dafny has proof-dependency warnings too (`--warn-contradictory-assumptions`,
  `--warn-redundant-assumptions`), a form of vacuity detection.
- **Lim**: Refinement is syntactic and inheritance-based. The abstract module *is* the frozen
  spec only by convention, because nothing stops someone from editing it.
- **Rel**: Model for B. The frozen spec = an abstract module; the candidate = a refining module.
  Rattle lacks a separate "abstract module" artifact, so we must *extract* one from revision
  N (contracts plus the transitive spec closure).

### 1.2 Ada/SPARK: package spec vs body
Docs: https://docs.adacore.com/spark2014-docs/html/ug/ ;
SPARK RM https://docs.adacore.com/spark2014-docs/html/lrm/

- **P**: Separate compilation and contract-based modular proof.
- **Auth**: `.ads` holds the package spec with `Pre`/`Post`/`Global`/`Depends`/`Contract_Cases`
  (the Ada 2012 aspects plus SPARK flow contracts). `.adb` holds the body.
- **Ver**: GNATprove proves the body against the spec. Callers use only the spec. Flow analysis
  checks `Global`/`Depends`, which are effect/information-flow contracts (analogous to
  Rattle effects and `limited_to` [INFERENCE]).
- **Repl**: **Yes.** The body can be replaced without recompiling clients. This is a language
  feature since Ada 83. SPARK also allows `SPARK_Mode => Off` bodies, which are trusted, with the spec still in SPARK.
- **XV**: No native spec diff.
- **Ev**: Proof results and assumptions. GNATprove can report its assumptions, e.g. that a
  callee's body is not in SPARK ("--assumptions" / `gnatprove.out` summary) [INFERENCE: exact flag
  name not re-verified].
- **Lim**: The spec file is still mutable. Replacing the `.ads` silently changes the authority.
- **Rel**: The strongest industrial precedent that "the spec file is the durable artifact; the
  body is replaceable". Our tool adds a hash or diff on the spec side.

### 1.3 Eiffel / JML / OpenJML: contract inheritance (behavioral subtyping)
Eiffel: Meyer, *Object-Oriented Software Construction* (2nd ed.), "Design by Contract".
JML: https://www.cs.ucf.edu/~leavens/JML/ ; OpenJML: https://www.openjml.org/ .
Liskov & Wing, "A behavioral notion of subtyping", TOPLAS 1994,
https://doi.org/10.1145/197320.197383 .
Dhara & Leavens, "Forcing behavioral subtyping through specification inheritance", ICSE 1996.

- **P**: Ensure an overriding implementation is substitutable.
- **Mechanism**: Eiffel `require else` / `ensure then`. The effective precondition is the
  disjunction (it can only weaken) and the postcondition is the conjunction (it can only strengthen). JML
  `also` combines the inherited spec cases.
- **Repl**: Yes, for subclasses or overriders. The inherited spec is enforced *by
  construction*, so a subclass cannot weaken it. **This is the closest language-level
  answer to "a candidate cannot pass by weakening its own spec".**
- **XV**: The refinement rule is exactly the A-classification lattice:
  `pre_old ⇒ pre_new` and `pre_old ∧ post_new ⇒ post_old` (Liskov–Wing; Dhara–Leavens).
- **Lim**: It is enforced by syntax (conjunction/disjunction), not by proof. Under spec inheritance a new
  version can never be "weaker", so the check is vacuous for genuine version changes.
- **Rel**: This gives the theory for A's "stronger/weaker" labels and for B's "frozen spec
  inherited by the candidate". The sibling review covers this in depth.

### 1.4 Why3: theories, modules, `clone`, refinement
Docs: https://www.why3.org/doc/ (sections "Cloning", "Module refinement");
Filliâtre & Paskevich, "Why3 — Where programs meet provers", ESOP 2013.

- **P**: Reuse and instantiate abstract theories, and refine abstract modules (`val` with
  contracts) by concrete ones.
- **Mechanism**: `clone M with type t = …, val f = g, axiom …`. Clone substitutions
  generate *proof obligations*: an instantiated axiom becomes a goal unless it is marked
  `axiom`/`lemma`. Refining a `val` by a `let` generates the obligation that the implementation meets
  the abstract contract.
- **Repl**: Yes, via cloning or refinement.
- **Ev**: Why3 sessions (`why3session.xml`) record *which prover proved which goal*,
  and replay is supported. This is partial, reproducible evidence.
- **Lim / known pitfall**: Leaving an axiom un-instantiated in a clone silently keeps it as an
  assumption. This is the classic "axioms slip through cloning" risk, and it is the same risk as B's
  "new axioms".
- **Rel**: Why3's clone-generated obligations are the nearest analogue of "generate the
  refinement VCs from two artifacts". AnTT-side obligations for A (old-req ⇒ new-req, and so on) fit
  this mold.

### 1.5 F*: interfaces (`.fsti`) vs implementations (`.fst`)
Docs: https://fstar-lang.org/tutorial/ (chapter "Interfaces").

- **P**: Abstraction and modular checking.
- **Ver**: The `.fst` is checked against the `.fsti` signature, and refinement types carry the
  contracts. Clients see only the `.fsti`. Implementations can be hidden behind `val` and swapped
  (HACL*/EverCrypt use this to swap implementations behind one spec, e.g. a portable vs a vectorized
  implementation selected by CPU features: Protzenko et al., "EverCrypt", S&P 2020,
  https://doi.org/10.1109/SP40000.2020.00114).
- **Repl**: **Yes, and EverCrypt is the strongest precedent for "multiple implementations,
  one verified spec, chosen at configuration time".** It parallels Rattle `asm fn` and its
  processor-dependent verdicts (`rattle/logic/assembly/README.md:54`) [INFERENCE].
- **XV**: No.
- **Lim**: `assume val` in an `.fsti` is unchecked trust, with the usual surfacing problem.
- **Rel**: Strong confirmation that B is established practice *within a language*.

### 1.6 Coq/Rocq, Lean, Isabelle: module types, functors, opaque signatures, locales
- Coq/Rocq module system: `Module Type`; `Module M : T` (opaque ascription, which hides the
  definitions) vs `M <: T` (transparent). Functors are parameterized by module types.
  https://rocq-prover.org/doc/master/refman/language/core/modules.html
- Isabelle locales: parameterized theories with assumptions, and `interpretation`
  discharges the assumptions for a concrete instance.
  https://isabelle.in.tum.de/dist/Isabelle/doc/locales.pdf
- Lean 4: structures/typeclasses as interfaces. The `opaque` and `irreducible` defs hide bodies.
  The module system (`module`, `public`/private import, 2025+) separates the interface from the
  implementation [INFERENCE: details not re-verified].
- **Repl**: Yes. Opaque ascription gives representation independence: clients cannot observe
  the implementation, so any implementation of the signature is interchangeable.
- **Ev**: Proof terms are re-checkable by the kernel. This is the gold standard of independently
  checkable evidence, and `Print Assumptions` in Coq / `#print axioms` in Lean list the trusted axioms.
  **Direct analogue of the B requirement "surface new axioms".**
- **Rel**: AnTT is a proof assistant, so the analogue of `Print Assumptions` should be
  computable per-obligation. Rattle already has a project-level `"axioms"` allowlist
  (`skills/antt/SKILL.md:169`). The tool should diff that allowlist, and ideally the transitive
  axiom use per theorem [INFERENCE].

### 1.7 Rust verifiers: Verus, Prusti, Creusot, Kani
- **Verus** `assume_specification[ path ](args) requires … ensures …` attaches a contract to an
  external function. `#[verifier::external_trait_specification]` does the same for traits, and
  `#[verifier::external_body]` trusts a body. The Verus CONTRIBUTING guide warns that these are *unchecked* and
  "can easily subvert Verus's guarantees".
  https://verus-lang.github.io/verus/guide/calling-unverified-from-verified.html ,
  https://github.com/verus-lang/verus/blob/main/CONTRIBUTING.md **[snippet]**.
  The Verus issue tracker records soundness bugs in exactly this area: a verified `*SpecImpl` lends its
  spec to an unverified trait impl (https://github.com/verus-lang/verus/issues/3208), and a foreign fn
  that "needs no specification and proves false" (https://github.com/verus-lang/verus/issues/3163)
  **[snippet]**. This is evidence that the spec-attachment boundary is where trust leaks.
- **Verus trait specs**: a trait method's `requires`/`ensures` bind every impl, which is behavioral
  subtyping by construction. Impls may not add `requires`.
- **verus-spec-check** (https://github.com/verus-lang/verus-spec-check) **[snippet]**:
  property-based testing, fuzzing and mutation testing *of specifications*. It tests the soundness
  of `assume_specification`/axioms against the real code, tests spec completeness on top-level fns,
  and generates concrete counterexamples to VCs before proving them. **Highly relevant to the
  "counterexamples where possible" requirement of A, and to B's trusted-assumption validation.**
- **Prusti** `#[extern_spec]`: bodiless impl blocks give contracts to external functions. It implies
  `#[trusted]`, and specifying the same function twice is an error.
  https://viperproject.github.io/prusti-dev/user-guide/verify/external.html **[snippet]**
- **Creusot** `extern_spec!`, with the std specs shipped in `creusot-contracts`/`creusot_std`.
  https://doc.creusot.rs/creusot_std/macros/index.html **[snippet]**
- **Kani** function contracts: `#[kani::proof_for_contract(f)]` proves `f` against its contract,
  and then `#[kani::stub_verified(f)]` replaces `f`'s body with its contract at call sites.
  https://model-checking.github.io/kani-verifier-blog/2024/01/29/function-contracts.html
- **Repl**: Kani's "verify against contract, then stub with contract" is literally
  replace-by-contract, with a soundness check gating the stub. The extern-spec families make
  replacement *untrusted*, because the spec is assumed.
- **XV**: None of these tools diff specs across versions.
- **Rel**: Rattle's analogues of the trust edges are `axioms`, `proved = False`, `--unproved`,
  foreign code, and `asm fn` without a verdict (`rattle/logic/assembly/README.md:54`). B must
  enumerate all of them; see §4.

### 1.8 Liquid Haskell
https://ucsd-progsys.github.io/liquidhaskell/ ; Vazou et al., ICFP 2014.
Refinement types on signatures (`{-@ f :: x:{Int | x > 0} -> {v:Int | v > x} @-}`).
`assume` signatures for imported functions are trusted. Its subtyping between refinement types
*is* decidable SMT implication: `{v | p} <: {v | q}` iff `p ⇒ q`. **That is the same check A
needs for pre/post comparison**, but Liquid Haskell applies it within one program, not across versions.

### 1.9 Refinement calculus, data refinement, representation independence
- Back, *On the correctness of refinement steps in program development*, 1978. Back & von
  Wright, *Refinement Calculus: A Systematic Introduction*, Springer 1998.
  Morgan, *Programming from Specifications*, 2nd ed. 1994 (free PDF:
  https://www.cs.ox.ac.uk/publications/books/PfS/).
- **Core idea**: specification statements `w:[pre, post]` are programs, and `S ⊑ T` (T refines
  S) iff `∀Q. wp(S,Q) ⇒ wp(T,Q)`. For contracts this reduces to `pre_S ⇒ pre_T` and
  `pre_S ∧ post_T ⇒ post_S` (with old-state). **This is exactly the A obligation pair, and it is
  textbook.** It is also monotone, so refining a component refines the whole program. That
  justifies B's modular "replace the body, keep callers".
- **Data refinement** (Hoare 1972, "Proof of correctness of data representations"; de Roever &
  Engelhardt, *Data Refinement*, CUP 1998): abstraction function/relation, forward and backward
  simulation. **Representation independence** (Reynolds 1983 parametricity; Mitchell 1986):
  clients of an abstract type cannot distinguish representations related by a simulation.
- **Rel**: If a candidate changes a *type's representation* (e.g. a struct's fields) while
  contracts are stated in terms of a spec-level model, B needs a simulation relation (abstraction
  function) and cannot use plain contract implication. Rattle contracts that mention concrete
  fields would make representation changes look like spec changes [INFERENCE]. **Open question
  for the tool.**

### 1.10 Abstract data types
Liskov & Zilles, "Programming with abstract data types", 1974; Parnas, "On the criteria to be
used in decomposing systems into modules", CACM 1972 (information hiding:
https://doi.org/10.1145/361598.361623). Parnas's criterion ("hide the decision likely to change")
is the original "disposable implementation" argument, and it predates AI by 50 years. **Do not claim
the idea of replaceable modules behind fixed interfaces as novel.**

### 1.11 Proof-carrying code and certified compilation
- Necula, "Proof-carrying code", POPL 1997, https://doi.org/10.1145/263699.263712 .
  The code producer ships a proof that the code meets the consumer's *safety policy*. The consumer
  checks it with a small checker and does not trust the producer.
- Foundational PCC (Appel, LICS 2001) shrinks the trusted base further.
- Certified compilation: CompCert (Leroy, CACM 2009, https://compcert.org/) proves semantic
  preservation. Translation validation (Pnueli/Siegel/Singerman 1998; Necula PLDI 2000) instead
  checks each run rather than the compiler.
- **Repl**: PCC is precisely "an untrusted producer (now: an AI agent) plus a fixed policy
  owned by the consumer". The policy is *not authored by the producer*. **This is the
  principled answer to spec authority in B.** Translation validation corresponds to checking
  each candidate rather than trusting the generator.
- **Ev**: Yes. Small checker, re-checkable certificate.
- **Rel**: Rattle's backend proof (x86 model) is certified-compilation-like
  (`rattle/logic/assembly/README.md:22`). B's "candidate + frozen obligations + AnTT proof
  terms" is PCC with a functional-correctness policy [INFERENCE].

### 1.12 Deductive / refinement-based synthesis
- **Fiat** (Delaware, Pit-Claudel, Gross, Chlipala, POPL 2015, https://doi.org/10.1145/2676726.2677006 ;
  http://plv.csail.mit.edu/fiat/): ADTs specified declaratively in Coq and refined
  step by step into efficient code, with each refinement proven. **Many implementations of one spec, each
  certified.** Lim: domain-specific (query structures), and requires Coq expertise.
- **Synquid** (Polikarpova, Kuraj, Solar-Lezama, PLDI 2016, https://arxiv.org/abs/1510.08419):
  synthesizes recursive programs from polymorphic refinement types. Verification is by construction.
- **Leon/Stainless** (Kneuss, Kuncak et al., OOPSLA 2013; https://epfl-lara.github.io/stainless/):
  synthesis and repair for Scala with `require`/`ensuring`, plus counterexample-guided repair
  (Kneuss, Koukoutos, Kuncak, "Deductive program repair", CAV 2015).
- **Superoptimization**: Massalin 1987; STOKE (Schkufza, Sharma, Aiken, ASPLOS 2013,
  https://doi.org/10.1145/2451116.2451150) uses stochastic search over x86 with an equivalence-checking validator.
  Souper is similar for LLVM IR.
- **Algorithm selection** (Rice 1976; PetaBricks, PLDI 2009): one interface, several
  implementations chosen by cost. Correctness relies on all of them meeting the interface.
- **Rel**: STOKE's split into an untrusted search plus a trusted equivalence validator is the
  architectural template for B with an LLM as the search. Rattle `asm fn` is the human-written version
  of this (`rattle/logic/assembly/README.md:3,29`).

---

## 2. AI-era work

### 2.1 LLM-generated verified code and proofs
| Item | URL | What it shows | Relevance |
|---|---|---|---|
| Clover (Sun et al., SAIV 2024) | https://arxiv.org/abs/2310.17807 | Closed-loop *consistency* among docstring, Dafny annotations and code. Each pair is checked, by verifier or LLM regeneration and equivalence. Filters incorrect *and* misspecified code. | Spec adequacy via triangulation. Its LLM-judged consistency is not a proof. |
| Towards AI-assisted synthesis of verified Dafny methods (Misu et al., FSE 2024) | https://doi.org/10.1145/3643763 | Notes that a Dafny method with *no* postcondition verifies trivially; they had to filter weak specs. | Early evidence of vacuous success. |
| DafnyBench (Loughridge et al., TMLR 2025) | https://arxiv.org/abs/2406.08467 | Hint-generation benchmark. Explicitly rejects `{:verify false}`, `assume false` and **altered specifications** (a failure category). | Spec frozen by *the harness*, compared textually. |
| AutoVerus (Yang et al., 2024) | https://arxiv.org/abs/2409.13082 | LLM agents generate Verus proof annotations for *given* code and specs; introduces Verus-Bench. | Proof generation with specs held fixed. |
| AlphaVerus (Aggarwal et al., 2024) | https://arxiv.org/abs/2412.06176 | Self-improving translation (Dafny→Verus) plus "Treefinement". Uses a critique model to reject **misaligned/trivial specs**, reporting that models otherwise exploit weak specs. | Reward hacking via spec weakening is documented. |
| FVAPPS (Dougherty & Mehta, 2025) | https://arxiv.org/abs/2502.05714 | Lean 4 benchmark: implement and prove against *fixed* theorem statements (a `sorry`-free requirement). | Frozen-statement format. |
| Vericoding benchmark (Bursuc et al., 2025) | https://arxiv.org/abs/2509.22908 **[snippet]** | Dafny/Verus/Lean "vericoding" from formal specs. Includes a validation script that blocks LLMs from *altering specs* and detects cheating patterns. | Closest to B's harness; enforcement is script-level. |
| VERINA (2025) | https://arxiv.org/abs/2505.23135 **[snippet]** | Benchmark for joint code, spec and proof generation in Lean. Evaluates spec soundness and completeness against references. | Spec adequacy metrics. |
| CLEVER (2025) | https://arxiv.org/abs/2505.13938 **[snippet]** | Lean benchmark with held-out reference specs to prevent spec leakage and gaming. | Spec authority by withholding. |
| Lean Copilot (Song et al., 2024) | https://arxiv.org/abs/2404.12534 | LLM tactic suggestion and premise selection in Lean. | Proof assistance only. |
| Baldur (First, Rabe, Ringer, Brun, FSE 2023) | https://arxiv.org/abs/2303.04910 | Whole-proof generation and **repair** in Isabelle, given the failed proof plus the error message. | Proof repair after implementation replacement. |
| Proof repair across type equivalences (Ringer et al., PLDI 2021) | https://arxiv.org/abs/2010.00774 | Transports Coq proofs across changes in data representations (Pumpkin Pi). | **Directly relevant to representation changes in B** (§1.9). |
| Proofster (Agrawal et al., ICSE 2023 demo) | https://doi.org/10.1109/ICSE-Companion58688.2023.00018 [INFERENCE: DOI from memory, not re-checked] | Web front end for Coq proof synthesis (Passport/TacTok lineage). | Minor. |
| PRISM (Reichel et al., ITP 2023) | https://drops.dagstuhl.de/entities/document/10.4230/LIPIcs.ITP.2023.26 | Coq proof-repair dataset mined from version history. | Cross-version proof evolution data. |
| lean-zip / de Moura, ETAPS 2026 invited tutorial (13 Apr 2026) | https://leodemoura.github.io/static/etaps2026/ ; https://etaps.org/2026/speakers/leo-de-moura/ **[snippet]** | Slides reportedly show a general AI converting zlib to Lean, passing the test suite and then proving correctness ("lean-zip"). A "Radix" case reports 10 agents in one weekend, "zero sorry, 52 theorems". | Industrial signal that AI can write *both* impl and proof. Spec authority remains the human's problem. Details are snippet-level and need confirmation from the slides. |

### 2.2 Spec gaming / vacuity / authority: how others keep a candidate from weakening its spec
Observed mechanisms, from weakest to strongest:
1. **Policy text** ("do not weaken"). Rattle: `skills/rattle/SKILL.md:24`. Unenforced.
2. **Pattern blacklists**: reject `{:verify false}`, `assume false`, `sorry`, `admit`,
   missing `ensures`, trivially-true ensures (DafnyBench, Vericoding; "Verified but Vacuous",
   https://arxiv.org/abs/2611.05590 **[snippet]**, which reports 99.1% `dafny verify`
   acceptance on HumanEval but only 1.9% certificates that structurally bind the proof
   to a spec predicate; treat the numbers as unconfirmed).
3. **Textual spec freezing**: the harness compares the candidate's spec text to the original
   (DafnyBench "altered specification"). This is brittle, because a semantically equal reformatting fails and
   semantically different helper definitions can slip through the transitive closure [INFERENCE].
4. **Structural separation**: the spec lives in a file or module the candidate cannot edit (Dafny
   abstract module, SPARK `.ads`, F* `.fsti`, Coq `Module Type`, FVAPPS fixed theorem statements).
5. **Withheld/held-out specs**: the candidate never sees the authoritative spec (CLEVER).
6. **Consumer-owned policy + certificate** (PCC): the authority is not even in the producer's
   repository.
7. **Semantic comparison**: prove `spec_new ⊑ spec_old`, or prove the candidate against the *old*
   obligations directly. This is the only mechanism robust to helper-definition edits. **I found no
   tool doing this for contract-language verifiers across revisions** (see §3 "unresolved").

Vacuity detection: model checking (Beer, Ben-David, Eisner, Rodeh, "Efficient detection of
vacuity in temporal model checking", FMSD 2001, https://doi.org/10.1023/A:1008779610539),
Dafny contradictory-assumption warnings, and Boogie `/smoke`. In B, a candidate that adds an
inconsistent `requires`, or relies on an inconsistent axiom, passes vacuously. The tool must check
`requires` satisfiability and axiom consistency at least heuristically [INFERENCE].

### 2.3 Specification adequacy and inference (and behavioral subtyping, briefly)
- nl2postcond (Endres, Fakhoury, Chakraborty, Lahiri, FSE 2024, https://arxiv.org/abs/2310.01831):
  measures a postcondition's **completeness** by how many semantically distinct mutants it rejects.
  This is mutation testing *of specs*.
- Lahiri, "Evaluating LLM-driven user-intent formalization for verification-aware
  languages", FMCAD 2024, https://arxiv.org/abs/2406.09757 : uses verifier-checked implications
  between generated and reference Dafny specs, i.e. "is spec S1 stronger than S2". **This is the
  A classification in a single-version evaluation setting, and it is the closest prior art for
  proof-backed spec comparison.**
- Lahiri, "Intent formalization: a grand challenge…", 2026, https://arxiv.org/abs/2603.17150
  **[snippet]**: no oracle for spec correctness other than the user, and intent formalization "must
  capture what should change about behavior and compose with existing specifications". This
  explicitly names *spec evolution* as open.
- verus-spec-check (§1.7): testing-based soundness and completeness of specs.
- Classic spec inference: Daikon (Ernst et al., TSE 2001), Houdini (Flanagan & Leino, FME 2001).
- Behavioral subtyping (§1.3): Liskov–Wing gives the pre/post rule, and Dhara–Leavens gives
  spec inheritance. The sibling review (`PriorArtDiff`) covers semantic-diff tools (e.g. SymDiff,
  regression verification) independently.

### 2.4 "Specification as the durable artifact" / disposable implementations
- "Disposable Implementations: What Is Software Engineering For?", arXiv 2611.04383
  (https://arxiv.org/abs/2611.04383) **[snippet]**: "An implementation is disposable when
  regeneration becomes a routine alternative to maintenance." **Shares B's name and thesis.
  Read it in full before claiming novelty** (whether it uses formal specs is unknown).
- "The Obsolescence of High-Level Code: Agentic Generation from Semantic Artifacts",
  arXiv 2611.23249 **[snippet]**: the semantic model is maintained and the code is a disposable target
  (GeneXus precedent).
- Spec-driven development (SDD) literature: Manning *Spec-Driven Development* ch. 2
  (https://www.manning.com/preview/spec-driven-development/chapter-2) **[snippet]** ("fix the
  spec and regenerate"); arXiv 2609.00252, 2607.16680 **[snippet]**; Monperrus "The coding agent
  bootstrap" (https://www.monperrus.net/martin/coding-agent-bootstrap) **[snippet]**.
- Older precedents: model-driven engineering / MDA, and Parnas information hiding (§1.10).
- **Observation**: the SDD/disposable literature uses *informal* specs plus tests. Formal
  verification work assumes specs are given and frozen *by the benchmark*. The gap between them is
  a *formal* spec that persists across regenerations, with machine-checked *spec evolution* and
  trust-base diffing. As far as these searches found, no prior work fills it end to end
  [INFERENCE; search coverage is limited].

---

## 3. Classification

**Established techniques** (do not claim):
- Interface/implementation separation and modular verification (Parnas; Ada/SPARK; Dafny
  `refines`; F* `.fsti`; Coq module types; Verus/Kani contracts).
- The refinement ordering on contracts (`pre_old ⇒ pre_new`, `pre_old ∧ post_new ⇒ post_old`):
  refinement calculus and Liskov–Wing behavioral subtyping.
- Data refinement and representation independence via simulation.
- PCC / translation validation / an untrusted generator plus a trusted checker (Necula; STOKE).
- Listing trusted axioms (`Print Assumptions`, `#print axioms`, `dafny audit`).
- Blacklisting proof-bypass constructs and textually freezing specs in LLM benchmarks.
- Mutation-based spec completeness (nl2postcond); test-based spec soundness and completeness (verus-spec-check).
- LLM proof generation and repair (Baldur, AutoVerus, Lean Copilot).

**Applied-to-Rattle** (engineering, not research novelty):
- Frozen contract extraction for Rattle functions, plus re-verification of a candidate body against it.
  Rattle's "caller never sees a body" (`skills/rattle/SKILL.md:19`) makes this sound modularly.
- Diffing the `"axioms"` allowlist (`skills/antt/SKILL.md:169`) and detecting `proved = False` /
  `--unproved` / no-verdict `asm fn` (`rattle/logic/assembly/README.md:54`).
- Generalizing the `asm fn` reference/implementation pattern (`rattle/logic/assembly/README.md:21-23`)
  to any function.

**Existing but poor ergonomics**:
- Spec freezing is by convention (Dafny/SPARK/F*) or textual (benchmarks). Nobody checks that the
  *transitive spec closure* (helper predicates and spec functions) is unchanged or refined.
- Trusted-assumption surfacing exists but is per-tool and not diffed across versions.
- Proof-backed spec comparison exists only in research evaluation harnesses (Lahiri FMCAD'24)
  and has no developer-facing tool.

**Potentially novel combination**:
- One pipeline that, for revision pair (N, N+1), (a) classifies every changed contract by AnTT-proved
  implications, (b) separately reports trust-base deltas (axioms, unproved, attributes like
  `#[unconfined]`, effects) and (c) checks a wholesale-replaced implementation against N's
  obligations. Each part has precedent; the combination with proof-term evidence in a dependently
  typed, Rust-like language does not appear in the sources found.
- Classifying contract changes over *attributes/effects* (`#[total]`, `#[never_panics]`, effect
  limits) as part of the guarantee lattice, alongside pre/post.

**Potentially novel research contribution** (needs evidence; state cautiously):
- Sound handling of **transitive spec-definition changes**: if a helper spec function used in
  `ensures` changes, the old ensures must be re-interpreted with the *old* definition, so the
  two versions' spec namespaces must coexist in one AnTT context. No source found addresses
  this for contract diffs.
- Cross-version refinement when the **representation changes** (simulation relations inferred or
  checked automatically, possibly using AI-proposed abstraction functions plus Pumpkin-Pi-style transport).

**Unresolved novelty** (search did not settle):
- arXiv 2611.04383 "Disposable Implementations" may already propose formal-spec authority.
- Regression verification / SymDiff / differential assertion checking (Lahiri et al.) overlap with A.
  Defer to `PriorArtDiff`.
- Whether Dafny or Verus tooling has added spec-diff features in 2026 was not checked.
- The exact contents of the lean-zip / ETAPS 2026 slides.

---

## 4. Implications for the semantic-diff / replacement tool

### Extension points (grounded)
1. **Frozen obligation bundle** = for each public fn: `requires`, `ensures`, attributes
   (`#[total]`, `#[never_panics]`, `#[unconfined]`), effect limits (e.g. `specs/Allows.antt`
   `no_more`, `rattle/logic/assembly/README.md:67`), and the *transitive closure* of the spec
   definitions plus the `"axioms"` allowlist (`skills/antt/SKILL.md:169`). Hash it per
   revision. This is the analogue of a Dafny abstract module, SPARK `.ads` or F* `.fsti`.
2. **Candidate check (B)**: verify the candidate's bodies against bundle N, not against its own
   specs. Rattle modularity (`skills/rattle/SKILL.md:19`) means callers need no re-verification
   *if* bundle N+1 ⊑ bundle N (refines).
3. **Refinement VCs (A)**: emit AnTT goals `pre_N ⇒ pre_{N+1}` and
   `pre_N ∧ post_{N+1} ⇒ post_N` (refinement calculus / Liskov–Wing). Both spec namespaces
   are imported qualified, Why3-clone style.
4. **Trust-base diff** (Coq `Print Assumptions` / `dafny audit` analogue): new axioms,
   `proved = False`, `--unproved`, foreign code, `asm fn` lacking a verdict
   (`rattle/logic/assembly/README.md:54`), and attribute removals. Report these separately from contract
   strength; never fold them into "equivalent".
5. **Generalize `asm fn`'s reference/implementation split** (`rattle/logic/assembly/README.md:21-29`)
   to give "old body as reference" for B when the contract is deterministic.

### Risks
- **Spec gaming via helper definitions**: textual freezing of `ensures` misses edits to the spec
  functions it calls. Freeze the closure (§2.2, item 3).
- **Vacuity**: a candidate or new version with an unsatisfiable `requires`, or an inconsistent axiom, verifies
  everything. Check `requires` satisfiability (find a witness) and flag new axioms. Note that
  "relaxed precondition" is only meaningful if the old one is satisfiable.
- **Nondeterministic contracts**: two implementations satisfying one contract may differ
  observably. "Passes frozen spec" ≠ "behaves like old impl". Report which one was established.
  Only deterministic contracts ("allows one answer", `rattle/logic/assembly/README.md:21`)
  give equivalence.
- **Representation changes**: contracts over concrete fields make benign refactors look like spec
  changes. Needs abstraction functions (data refinement, §1.9).
- **Configuration-relative verdicts** (`rattle/logic/assembly/README.md:54`; `#![targets]` in
  SKILL.md examples): compare verdicts under the same target/processor set.
- **Timeout ≠ refutation**: AnTT/tactic failures yield "unknown". Only a concrete witness
  (verus-spec-check-style testing, or an AnTT disproof) yields "weaker/stronger, refuted".
- **Extern-spec-style trust leaks** (Verus #3208/#3163): audit every point where a spec is
  attached without proof.

### Open questions
- Does Rattle expose (or can the compiler emit) the per-function obligation and spec closure as a
  stable artifact? (Owner: `SrcFrontendCli` / `SrcLogicContracts`.)
- Can AnTT report per-theorem axiom dependencies (like `Print Assumptions`) rather than just the
  project allowlist? (Owner: `SrcAnttChecker`.)
- How should two versions of the same spec namespace coexist in one AnTT project for the A VCs?
- Who owns spec authority: a hash committed by a human reviewer, a separate repo, or CODEOWNERS?
  PCC suggests the consumer, not the producer.
- Should "spec adequacy" (mutation score à la nl2postcond) be part of the B verdict, to catch a
  frozen-but-weak spec, or remain advisory?
