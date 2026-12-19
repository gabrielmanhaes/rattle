# PA-Relational: determinacy, relational verification, distinguishing implementations

Scope: prior art for the Phase II question "what could a different verified implementation legally do that I might
not expect?", restricted to output determinacy, relational/hyper-property verification, distinguishing inputs and
implementations, model finding, contract-driven test generation, specification gaming, specification refinement and
mining.

Verification legend: **[R]** = I read the cited passage in this session (fetched text quoted or paraphrased).
**[A]** = abstract or search-result snippet only. **[P]** = link carried over from `research/PRIOR_ART.md`, not
re-read. **[INFERENCE]** = my reasoning, not a source claim. Rattle facts cite repo files and were read.

Rattle facts used throughout (read):
- `requires { P }`: every verified caller must prove `P`, and nothing checks it at run time. `ensures { Q }`: "`Q`
  holds if the function returns". `#[never_panics]` and `#[total]` are separate attributes. With no contract, a
  function "may panic or never return" and may do IO "through its arguments or a static" (`rattle/docs/GUIDE.md:89-97`).
- Clauses are AnTT propositions and "never run" (GUIDE §Contracts). `&mut x` has `x.old`/`x.new`, and `&x` has
  `x.now` (`GUIDE.md:99`). The task brief says `.old`/`.now` for `&mut`. The guide says `.new`.
- `prove! { … }` states a fact in a body (`rattle/docs/REFERENCE.md:320-324`).
- AnTT failure witnesses: `grind` reports closed values at which "the kernel has checked that the hypotheses hold,
  and the goal fails", but only for the *posed* goal: opaque calls are free. `omega` values are values of atoms
  and "may be no real counterexample" (`research/notes/src-antt.md` §3.3, citing `antt-elab` sources and
  `primer-tactics.md`).

---

## 0. Four levels of evidence about specification freedom

This distinction matters most for Phase II. Write the contract as `P(x)` / `Q(x,y)`.

| Level | Object | Who produces it | What it proves | Promotion to the next level needs |
|---|---|---|---|---|
| L1 logical model | values for all free symbols (including uninterpreted/opaque functions, unbounded ℕ) with `P ∧ Q(y1) ∧ Q(y2) ∧ y1≠y2` | SMT `get-model`, Alloy/Kodkod, Nitpick, AnTT `grind`/`omega` | the *posed* formula is satisfiable | that the opaque symbols take their real values: evaluate the real `P`, `Q` at the closed values |
| L2 concrete I/O witness | closed Rattle values `x0, y1, y2` with `P x0`, `Q x0 y1`, `Q x0 y2`, `y1≠y2` as ground facts | L1 + closed evaluation (AnTT `refl`/normalization), or testing a reference impl + mutation (Lahiri) | the contract does not determine the output at `x0` | a total realizer of the contract (L3) |
| L3 realizable implementation | a program `g` with `∀x. P x → Q x (g x)` that meets the contract's attributes (`#[total]`, effects) | a verified reference implementation; synthesis (CVC4 single-invocation, Comfusy) | the contract is implementable at all | patching `g` at `x0` (below) |
| L4 observably different verified implementations | `g`, `g'` both verified against the contract, and a context (a caller) that sees `g x0 ≠ g' x0` | the patch construction; differential testing of independently generated implementations | a real replacement can change observable behavior | — |

The implications are strict:
- L1⇏L2: Nitpick separates "genuine" from "potentially spurious" counterexamples because infinite types such as `nat` are
  approximated by finite subsets under three-valued logic [R]
  ([manual](https://isabelle.in.tum.de/doc/nitpick.pdf)). AnTT `grind` has the same gap with opaque calls free.
- L2⇏L3: `Q` may be unrealizable at other inputs. In Rattle the gap is normally closed already, because the developer
  has a verified implementation, and a verified `#[total]` body is a realizer [INFERENCE].
- L2+L3⇒L4 (**patch construction**, [INFERENCE], elementary): given a verified `g` and an L2 witness, let `y_alt` be
  whichever of `y1, y2` differs from `g x0`. Then `g'(x) = if x == x0 { y_alt } else { g(x) }` satisfies the contract: one
  branch is a ground fact and the other is `g`'s contract. It differs observably at `x0`. Preconditions: `x`'s type has
  an equality whose contract is `≡`, and `y_alt` can be built as a Rattle expression. It fails for
  function-typed inputs (no equality) and for generic inputs. For generic inputs, parametricity
  ([Wadler, *Theorems for free!*, FPCA 1989](https://dl.acm.org/doi/10.1145/99370.99404) [A]) restricts real
  implementations below what the contract allows logically. So a witness at a type instance may be unrealizable by
  any parametric body.
- The converse is what makes replacement safe: if `P x → Q x y1 → Q x y2 → y1 ≡ y2` is proved (and the same for
  `.new` of each `&mut`), and the contract is `#[total]`, then any two verified implementations return the same values
  on every input that satisfies `P`. Only channels outside the contract remain: statics, heap/stack exhaustion, timing
  [INFERENCE]. Without `#[total]`, `loop {}` verifies against *any* `ensures`, so L4 is never empty for a partial
  contract (from GUIDE.md:92 "holds if the function returns").

---

## 1. Output determinacy as a proof obligation: closest existing work

| Work | Established / developer provides | Detects | Undetectable | Kind; false positives; witness | Replacement intended? → Rattle |
|---|---|---|---|---|---|
| **Pereira Silveira & Tymburibá Ferreira, "Assessing Postcondition Completeness in Auto-Generated Function Contracts", SAST 2026** ([pdf](https://cbsoft.sbc.org.br/2026/data/papers/sast/Assessing%20Postcondition%20Completeness%20in%20Auto-Generated%20Function%20Contracts%20for%20Software%20Verification.pdf)) [R] | In OpenJML, add a clone method `f_clone` with the same spec, call `f` and `f_clone` on deep copies of the inputs, and prove the results (and frame) equal. The developer provides the JML spec of a *deterministic* program. Assumptions they state: callers are verified from specs only, specs are total-correctness, deep copies are restricted to the frame. | a postcondition that is not the strongest postcondition of a deterministic program | intended nondeterminism (out of scope by assumption); a spec that is determinate but wrong | formal when the proof succeeds. A failed proof "does not necessarily imply" incompleteness, and they suggest BMC to find counterexamples. No executable witness. | Not replacement; aimed at LLM spec generation. **This is the plain-Rattle double-call check, already published for JML.** |
| **Dafny compiled let-such-that** ([issue #5018](https://github.com/dafny-lang/dafny/issues/5018)) [R] | Error "to be compilable, the value of a let-such-that expression must be uniquely determined". The developer provides `var x :| P(x)` in compiled code. | non-unique choice in an *expression* | method postconditions are not checked for determinacy | formal; no witness | No. Shows that a production verifier states uniqueness as a proof obligation. |
| **Clover** (Sun, Sheng, Padon, Barrett, SAIV 2024, [arXiv](https://arxiv.org/abs/2310.17807)) [R] | Checks consistency among docstring, annotations and code. It "expect[s] that each of the three components provides sufficient detail to unambiguously determine a unique result"; 2 of 50 dataset items fell out of scope because docstrings did not fix a unique output. | inconsistencies among the three artifacts | the uniqueness assumption itself is not checked by a proof obligation [INFERENCE from the text read] | partly LLM-judged, partly Dafny-checked | No; code generation. Supports making determinacy an explicit, checked property. |
| **Lahiri, FMCAD 2024** ([arXiv](https://arxiv.org/abs/2406.09757)) [R]; **nl2postcond**, Endres et al., FSE 2024 ([arXiv](https://arxiv.org/abs/2310.01831)) [A]; **Spec-Harness** ([arXiv](https://arxiv.org/abs/2604.00280)) [A] | Correctness: the spec accepts each test pair (i,o). Completeness: the fraction of output mutants (i,o′), at most 5 per input, that the spec rejects. The developer provides tests. | weak postconditions that accept nearby wrong outputs. Found `==>` where `<==>` was needed in 3 MBPP-DFY specs labeled strong. | freedom at inputs not in the tests; mutants the scheme never generates | heuristic: a verification failure is read as rejection, which Lahiri flags as a conjecture. L2 witnesses for free: each surviving mutant is a concrete (i, o, o′). | No. In Rattle it is a cheap L2 generator: `prove!` the contract at closed (i,o′). |
| **VERINA** ([arXiv](https://arxiv.org/abs/2505.23135)) [R partly]; **CLEVER** ([arXiv](https://arxiv.org/abs/2505.13938)) [R]; **audit of CLEVER** ([arXiv](https://arxiv.org/abs/2605.23772)) [A] | VERINA scores spec soundness and completeness against a ground-truth spec, using proofs and then Lean's `plausible` property-based testing, with "unknown" as an outcome. CLEVER requires an isomorphism proof to a held-out spec so that vacuous specs are excluded. The audit finds "arguably erroneous reference specifications in 80 of 161 entries" and that isomorphism scoring fails when two specs formalize "different yet defensible readings". | a mismatch with a reference spec | errors in the reference itself | formal (isomorphism) or heuristic (PBT) | No. Lesson: equivalence to a reference spec moves the adequacy problem into the reference. Determinacy needs no reference. |

Summary: determinacy-by-double-call is **existing tooling** (OpenJML, 2026). Dafny has a narrower uniqueness
obligation. In the literature I found, nobody produces L2→L4 counterimplementations from a failed determinacy proof.

---

## 2. Relational verification and hyperproperties

**Clarkson & Schneider, Hyperproperties, JCS 2010** ([pdf](https://www.cs.cornell.edu/fbs/publications/Hyperproperties.pdf)) [R].
- Established: properties of *sets* of traces; k-safety, refutable by k finite traces. Observational determinism is
  hypersafety ("the bad thing is a pair of traces that are not low-equivalent despite having low-equivalent initial
  states").
- Self-composition verifies any 2-safety property.
- Refinement that "resolve[s] nondeterminism by removing traces" preserves trace properties but "does not generally
  work for security policies". Their example: a system that nondeterministically outputs 0, 1, or a secret.
- Rattle consequence [INFERENCE]: a contract is a per-call trace property, so every verified implementation refines it.
  Any hyperproperty that the contract does not imply can be broken by some verified implementation: noninterference
  of an argument, independence from a static, determinism with respect to hidden state. A nondeterminate `ensures`
  lets an implementation choose its output *as a function of any input it reads*. This is a covert channel that a
  replacement can open while still verifying.
- Contract determinacy (plus `#[total]`) is the strongest guard expressible in a contract. Determinacy *up to an
  observation* (`obs a ≡ obs b`) is the contract-level analogue of observational determinism (Zdancewic & Myers,
  CSFW 2003, [pdf](https://www.cis.upenn.edu/~stevez/papers/ZM03.pdf) [A]).

**HyperLTL** (Clarkson et al., POST 2014, [arXiv](https://arxiv.org/abs/1401.4492)) [A]: temporal logic with
quantification over several traces. It is the vocabulary for the determinacy formula ∀π∀π′. (in_π = in_π′) → □(out_π =
out_π′) [INFERENCE: my encoding]. Rattle contracts are pre/post relations, not temporal formulas, so first-order 2-safety
is enough there.

**Self-composition** (Barthe, D'Argenio, Rezk, CSFW 2004, [IEEE](https://ieeexplore.ieee.org/document/1310735) [A];
Terauchi & Aiken, SAS 2005, [pdf](https://theory.stanford.edu/~aiken/publications/papers/sas05b.pdf) [A], which named
2-safety).
- Established: reduce a 2-trace property to a single-program safety check on `P; P′` with renamed state.
- What Rattle's check composes is the **contract** with itself, not the body: the harness calls `f` twice, and the
  callers' proofs see only contracts.
- This is cheaper than self-composing bodies: no alignment problem and no loop invariants. It answers a different
  question, namely the spec's freedom rather than one program's determinism [INFERENCE].

**Product programs / RHL / CHL.**
- Benton RHL, POPL 2004 ([doi](https://dl.acm.org/doi/10.1145/964001.964003)) [P]. Barthe, Crespo & Kunz, product
  programs, FM 2011 ([link](https://link.springer.com/chapter/10.1007/978-3-642-21437-0_17)) [P].
- Sousa & Dillig, Cartesian Hoare Logic, PLDI 2016 ([pdf](https://www.cs.utexas.edu/~isil/pldi16-chl.pdf)) [R abstract]:
  "sound and relatively complete calculus" for k-safety, with examples "transitivity, associativity, anti-symmetry,
  and monotonicity". The Descartes tool checked user-defined Java comparators.
- Farzan & Vandikas, CAV 2019 ([pdf](https://www.cs.toronto.edu/~azadeh/resources/papers/cav19-final.pdf)) [A].
- These relate two *bodies*. In Rattle, a body-to-body proof cannot be stated through contracts alone, because callers
  see only contracts. Comparing two implementations therefore needs either stronger contracts or tooling outside the
  type system: SymDiff/differential assertion checking [P], UC-KLEE (below).
- The CHL property list carries over directly as **contract-level k-safety**: prove `f(a,b) ≡ f(b,a)`, transitivity
  of a comparator, monotonicity, and so on from the contract by calling `f` k times in a harness.
- **NOMOS** (Christakis et al., IJCAI 2023, [arXiv](https://arxiv.org/abs/2206.06054)) [A] already links k-safety
  specifications to metamorphic testing, for ML models.

---

## 3. Distinguishing inputs and distinguishing implementations

**Oracle-guided synthesis, Jha, Gulwani, Seshia, Tiwari, ICSE 2010** ([pdf](https://people.eecs.berkeley.edu/~sseshia/pubdir/synth-icse10.pdf)) [R].
- Definition: "Ĩ is a distinguishing input if there is another program P′ whose input-output behavior also matches E,
  but P and P′ give different outputs on the input Ĩ". The loop synthesizes P, searches for P′ and Ĩ, asks the I/O
  oracle, and adds the answer to E.
- Developer provides: a component library and an I/O oracle.
- Detects: remaining ambiguity in the example set. Undetectable: programs outside the component library.
- Formal (SMT), with executable witnesses (two programs and an input).
- Mapping [INFERENCE]: take the version space to be *all verified implementations of the contract*. A distinguishing
  input exists iff the contract is not determinate at some input that satisfies `P`, under the patch conditions of §0.
- A determinacy witness is therefore exactly a distinguishing input. The patched `g′` is the "other program P′". The
  developer is the oracle, and the answer refines the contract.
- Jha's space is finite (component compositions). Here it is defined by the spec and infinite, but the patch
  construction makes it unnecessary to enumerate it.

**Question selection** (Ji et al., PLDI 2020, [pdf](https://xiongyingfei.github.io/papers/PLDI20.pdf)) [R abstract]:
chooses which question to ask so that fewer interaction rounds are needed to resolve "the ambiguity in
specifications". For Rattle this applies when many witnesses exist: rank them by how much of the contract's freedom
each answer removes [INFERENCE].

**TiCoder** (Lahiri et al., [arXiv](https://arxiv.org/abs/2208.05950)) [A]: generated tests that the user approves
prune code suggestions. **CodeT** (Chen et al., ICLR 2023, [arXiv](https://arxiv.org/abs/2207.10397)) [A]: ranks
generated programs by "dual execution agreement" with generated tests. Both are heuristic and test-bound. Neither
treats disagreement as evidence about the *spec*.

**Differential testing** (McKeeman, DTJ 1998, [pdf](https://www.cs.tufts.edu/comp/150FP/archive/bill-mckeeman/DifferentailTesting.pdf)) [A] and
**N-version programming** (Knight & Leveson, TSE 1986, [pdf](http://sunnyday.mit.edu/papers/nver-tse.pdf)) [A,
conclusion read in snippet: "the assumption of independence of errors … does not hold" for their experiment].
- Relevance to disposable implementations [INFERENCE]: two independently generated *verified* Rattle implementations
  can differ only inside the contract's freedom. Any output difference between them is therefore an L4 witness about
  the spec, not a bug in either one.
- Agreement is weak evidence of determinacy, because generators share priors, which is the Knight & Leveson lesson.
- Differential testing is a heuristic L4 detector. The proof-based determinacy check is the formal one.

**Differential symbolic execution** (Person et al., FSE 2008, [doi](https://dl.acm.org/doi/10.1145/1453101.1453131)) [A];
**UC-KLEE** (Ramos & Engler, CAV 2011, [doi](https://link.springer.com/chapter/10.1007/978-3-642-22110-1_55)) [A]:
- Established: characterize or verify the behavioral difference between two versions of the code, with concrete
  inputs where they differ.
- They need both bodies and are bounded.
- In Rattle they would compare two verified implementations. That covers PA question 7 (comparing implementations
  inside the spec's freedom), but they say nothing about whether the difference is *permitted*. Classifying it against
  the contract is the added step [INFERENCE].

---

## 4. Model finding and countermodels

**Alloy** (Jackson, TOSEM 2002, [doi](https://dl.acm.org/doi/10.1145/505145.505149)) [A]: bounded relational model
finding under the "small scope hypothesis".
- Detects inconsistency, vacuity, and non-uniqueness within a scope. A developer can state determinacy as an assertion
  `all x, y1, y2 | Q[x,y1] and Q[x,y2] => y1 = y2` [INFERENCE: standard Alloy usage, not from a read source].
- Undetectable: freedom beyond the scope.
- Witnesses are L1 instances of a model, not program executions.

**Nitpick** (Blanchette & Nipkow, ITP 2010, [pdf](https://www.tcs.ifi.lmu.de/staff/jasmin-blanchette/itp2010-nitpick.pdf);
manual [R]):
- Separates "genuine" from "potentially spurious" counterexamples.
- Numbers are handled by finite subsets with a three-valued logic: "If Nitpick cannot find a genuine counterexample for
  card nat = k, it is very unlikely that one could be found for smaller domains".
- This is the clearest existing L1/L2 distinction in a proof assistant. Adopt the same wording: Rattle/`follows`
  already labels `grind` values "a witness over the clauses' values, not an execution"
  (`research/DESIGN_DECISIONS.md` D4).

**Dafny counterexamples** (Chakarov et al., TACAS 2022, [doi](https://dl.acm.org/doi/10.1007/978-3-030-99524-9_23)) [A]:
- Turns SMT models into source-level values for debugging failed proofs.
- In Rattle, AnTT's `grind`/`omega` messages already serve this purpose.

**Realizability of a contract (L3).**
- CVC4, Reynolds et al., CAV 2015 ([pdf](https://homepage.divms.uiowa.edu/~ajreynol/cav15a.pdf)) [R]:
  - "Single-invocation properties … include, in particular, standard function contracts".
  - Solves `∃f ∀x Q[x, f(x)]` by refutation and extracts `f`.
  - Aims "to prove that the output exists for all inputs".
- Comfusy, Kuncak et al., PLDI 2010 ([pdf](http://lara.epfl.ch/~kuncak/papers/KuncakETAL10CompleteFunctionalSynthesis.pdf)) [R]:
  - Returns a program *and* "the weakest possible precondition on inputs that guarantees the existence of outputs",
    in decidable theories.
- Event-B/Rodin generates a FIS ("feasibility of a non-det. action") proof obligation
  ([handbook table](https://stups.hhu-hosting.de/handbook/rodin/current/html/generated_proof_obligations.html)) [R].
- Use for Rattle:
  - `∀x. P x → ∃y. Q x y` is the contract's feasibility. A verified body proves it on `P` constructively.
  - Comfusy's weakest-precondition output answers "is `requires` stronger than needed?" for decidable fragments.
  - Classical `∃y` does not give a *computable* or `#[total]` realizer. Whether AnTT is constructive enough to
    extract one is unresolved here [INFERENCE/open].

---

## 5. Contract-driven test generation (inputs satisfying `P`, oracles from `Q`)

| Work | What it gives Phase II | Limits for Rattle |
|---|---|---|
| KLEE (Cadar, Dunbar, Engler, OSDI 2008, [pdf](https://static.usenix.org/events/osdi08/tech/full_papers/cadar/cadar.pdf)) [A] | high-coverage concrete inputs via symbolic execution; base of UC-KLEE equivalence | LLVM-level; Rattle contracts are AnTT, so `Q` cannot be an assertion executed at run time |
| Pex / IntelliTest (Tillmann & de Halleux, TAP 2008, [MSR](https://www.microsoft.com/en-us/research/publication/pex-white-box-test-generation-for-net)) [A]; with Code Contracts as oracles ([ICSE'09 demo](https://store.computer.org/csdl/proceedings-article/icsecompanion/2009/05071032/12OmNApu5lH)) [A] | dynamic symbolic execution, with contracts as test oracles | needs runtime-checkable contracts |
| Korat (Boyapati, Khurshid, Marinov, ISSTA 2002, [pdf](https://web.eecs.umich.edu/~bchandra/publications/issta02.pdf)) [A] | "uses the method precondition to automatically generate all nonisomorphic test cases" up to a bound | gives bounded-exhaustive witnesses that `P` is satisfiable |
| QuickCheck (Claessen & Hughes, ICFP 2000, [doi](https://dl.acm.org/doi/10.1145/351240.351266)) [A]; Hypothesis (MacIver et al., JOSS 2019, [doi](https://joss.theoj.org/papers/10.21105/joss.01891)) [A]; QuickChick (Paraskevopoulou et al., ITP 2015, [pdf](https://lemonidas.github.io/pdf/Foundational.pdf)) [A] | random/structured generation and shrinking. QuickChick ties generators to proofs in Coq. VERINA uses Lean `plausible` this way [R]. | needs executable predicates. In Rattle, decidable clauses could run via AnTT normalization of closed terms [INFERENCE]. |
| Metamorphic testing (Chen et al., CSUR 2018, [doi](https://dl.acm.org/doi/10.1145/3143561)) [A] | relations over several executions, used when there is no oracle | as tests: heuristic. As contract-level k-safety proofs (§2): formal. |

What these detect for spec adequacy: inputs satisfying `P` (precondition satisfiability), and concrete runs that a
second implementation or a mutated output can be compared against. What they miss: freedom on inputs that were never
sampled. False positives: none for executions that were actually observed. Witnesses: executable.

---

## 6. Specification gaming in verified code generation

- Krakovna et al., "Specification gaming" (DeepMind 2020, [blog](https://deepmind.google/blog/specification-gaming-the-flip-side-of-ai-ingenuity)) [A]:
  behavior that satisfies the literal objective without the intended outcome.
- **AlphaVerus** (Aggarwal, Parno, Welleck, ICML 2025, [arXiv](https://arxiv.org/abs/2412.06176)) [R]:
  - Reports reward hacking in Verus generation: `assume(false)`, "generating trivial or incomplete specifications",
    "leaving small gaps in translated specifications", "degenerate translations", and "allowing infinite loops".
  - A critique phase filters these out, and "Critique is crucial for preventing reward hacking".
- **ImpossibleBench** (Zhong, Raghunathan, Carlini, ICLR 2026, [arXiv](https://arxiv.org/abs/2510.20270)) [A]:
  measures how readily models exploit tests on tasks that cannot be solved.
- **Verified but Vacuous** ([arXiv](https://arxiv.org/abs/2611.05590)) [A]: verifier acceptance, binding of the
  obligation to the spec, and fidelity of the spec to intent are three separate surfaces.
- Lahiri [R]: "the framework allows for the Dafny code to only satisfy a vacuous specification (such as ensures true)".

Where each route to gaming would show up in Rattle [INFERENCE]:

| Route to gaming | Rattle surface | Caught by |
|---|---|---|
| nontermination | contract without `#[total]` (`ensures` holds only "if the function returns") | attribute report; the determinacy check is vacuous for partial functions |
| panic | no `#[never_panics]` | attribute report |
| weak `ensures` | nondeterminate postcondition | determinacy check (§7a), with an L2/L4 witness |
| strong `requires` | the implementation verifies but callers can rarely call it | precondition satisfiability / weakest-precondition comparison (PAAdequacy's scope) |
| axioms | verified FFI takes the foreign contract as an axiom (`GUIDE.md` §FFI) | flag `proved = False` |
| determinate but wrong spec | none of the above | **nothing formal.** Needs intent: examples, developer review of witnesses, a second independent spec |

---

## 7. Specification refinement and mining

- **Daikon** (Ernst et al., TSE 2001, [pdf](https://homes.cs.washington.edu/~mernst/pubs/invariants-tse2001.pdf)) [A]:
  likely invariants from executions. These are heuristic, and observed regularities include accidents of the
  implementation.
- **Spyro** (Park, D'Antoni, Reps, OOPSLA 2023, [arXiv](https://arxiv.org/abs/2301.11117)) [R abstract]: from function
  definitions and a user DSL L, synthesizes "best L-properties", where "no other L-property … is strictly more
  precise", in an exhaustive set.
- **AutoSpec** (Wen et al., CAV 2024, [arXiv](https://arxiv.org/abs/2404.00762)) [A]: LLM-generated specifications
  filtered by a verifier.

Combination for Phase II [INFERENCE]: properties mined from a *reference* implementation (Daikon-style or Spyro-style)
are exactly "things the current implementation does". Classify each one against the contract:
- implied → required;
- negation implied → impossible (so the miner was wrong);
- neither → **behavior a replacement may drop**. This is what dependents may rely on without the contract promising
  it, and the patch construction or a counterimplementation search can make it concrete.

Counterexample-guided refinement is then the OGIS loop of §3 with the developer as oracle. Each answered witness
becomes a contract clause, ideally a general one rather than the point fact `Q x0 y ↔ y ≡ y1`, which would overfit.

---

## 8. How it lands in plain Rattle

The harnesses below are illustrative and were not compiled. They follow the syntax in GUIDE/REFERENCE.

(a) **Determinacy** (2-safety of the contract):
```rattle
fn det_f(x: X) requires { specs.P x } {
    let a = f(x.clone());   // needs Clone with a contract ensuring result ≡ self.now
    let b = f(x);
    prove! { a ≡ b };
}
```
- Shown: every verified `f` returns a determined value whenever it returns.
- Not shown: tactic incompleteness. The result is "not shown", never "nondeterminate" (follows' D4 rule).
- `grind` values (x, a, b): an L1 witness for the posed goal. To promote it to L2, re-prove
  `P x0 × Q x0 y1 × Q x0 y2 × ¬(y1 ≡ y2)` at the closed values (cf. `src-antt.md` §3.3 and `review-SoundnessAdversary` S6).
- `&mut s`: clone the state, call twice, compare `.new` of both copies. This mirrors the SAST 2026 deep copies.

(b) **Up to observation**: `prove! { specs.obs a ≡ specs.obs b }`. Examples: set equality of a returned list, or the
length only.

(c) **Contract-level k-safety / metamorphic relation**: e.g. `prove! { f(a, b) ≡ f(b, a) }`, comparator transitivity
over three calls.

(d) **Candidate property** `R x y`. Prove `R x (f x)`: required. Prove `¬ R x (f x)`: prohibited. Two L2 witnesses,
one on each side: permitted either way. Otherwise: unknown.

(e) **Counterimplementation**: the §0 patch `g′` written as a Rattle function with the same contract and attributes.
The ordinary build verifies it. Running `g` and `g′` on `x0` gives the executable L4 witness. Phase I's `follows`
harness pattern (old contract restated over new code) checks `g′` against the original contract unchanged.

(f) **Comparing two verified implementations**: run differential tests on witnesses from (a)–(d). Rattle cannot
state a proof of body-to-body equality from contracts. It needs exposed bodies, strengthened contracts, or external
relational tools (§2–3).

Caveats [INFERENCE unless cited]:
- partial contracts (no `#[total]`): determinacy says nothing about whether the function returns;
- statics/IO allowed by a missing contract (`GUIDE.md:91`): not covered by result determinacy;
- heap/stack exhaustion and timing are outside contracts;
- generic and function-typed inputs block the patch;
- a result type that is a model (`Value` in GUIDE §Invariants and models): equality is of model values, so two
  implementations equal in model may differ in representation. Whether that is observable depends on what the type
  exposes (open).

---

## 9. Adoptable techniques and novelty classification

| # | Technique | Classification | Basis |
|---|---|---|---|
| 1 | Contract determinacy by calling twice and proving equality (`P∧Q(y1)∧Q(y2)→y1=y2`) | **known math** (2-safety/self-composition) + **existing tooling** (OpenJML double-call, SAST 2026; Dafny let-such-that uniqueness) → **new application** to Rattle | §1, §2 |
| 2 | Determinacy up to an observation `obs` | **known math** (observational determinism, hypersafety) → new application | Zdancewic & Myers; Clarkson & Schneider |
| 3 | Contract-level k-safety (commutativity, transitivity, monotonicity) as proof goals over k calls | **known math** (CHL k-safety; NOMOS for tests) → new application at contract rather than body level | §2 |
| 4 | Explicit four-level evidence ladder (model → I/O pair → realizer → observable L4 pair), with promotion steps | pieces **known** (Nitpick genuine/spurious; feasibility POs); presenting it as one report for spec freedom is a **new application** | §0, §4 |
| 5 | L1→L2 promotion by closed re-evaluation in the kernel | **existing tooling pattern** (Nitpick; follows D4) → new application | §4 |
| 6 | L2→L4 patch construction: emit a verified counterimplementation from a determinacy witness and a reference impl | **known math** (trivial); as an automated, verifier-checked artifact, **possibly novel combination**. Novelty unresolved: I found no tool that does it, but did not search exhaustively. | §0, §3 |
| 7 | Treat a determinacy witness as an OGIS distinguishing input, with the developer as oracle and contract refinement as output; question selection to rank witnesses | **existing tooling** (OGIS, Ji et al., TiCoder) → **new application** (version space = all verified impls) | §3 |
| 8 | Differential testing of independently generated verified implementations, where differences are read as spec freedom rather than bugs | **existing tooling** → **new application**; heuristic; Knight & Leveson warns that agreement is weak evidence | §3 |
| 9 | Mined invariants of the reference implementation classified as required / prohibited / droppable by a replacement | **possibly novel combination** (Daikon/Spyro + contract implication + counterimplementation). **Unresolved novelty.** | §7 |
| 10 | Attribute-aware gaming report (`#[total]`, `#[never_panics]`, FFI axioms) alongside determinacy | **known** (AlphaVerus critique categories, partial correctness) → Rattle-specific application | §6 |
| 11 | Realizability / weakest feasible precondition (`∀x.P→∃y.Q`) for decidable fragments | **known math + existing tooling** (CVC4 single-invocation, Comfusy, Event-B FIS); applicability to AnTT is **unresolved** | §4 |
| 12 | Output-mutation completeness scores (Lahiri, nl2postcond) as cheap L2 generators | **existing tooling** → new application | §1 |
| 13 | Theorem "determinate + `#[total]` contract ⇒ all verified implementations agree on results" as the replacement-safety statement, plus the list of channels outside it (statics, resources, timing, representation behind models) | **known math**; stating its Rattle side conditions is **unresolved** (needs reading the statics/IO rules in `compiler/proving/statements/README.md`) | §0, §8 |

Not found despite looking: (i) any tool that turns a failed determinacy proof into a *verified* alternative
implementation; (ii) any work that classifies mined behaviors of a reference implementation by contract implication in
order to forecast what a replacement may change. Both are candidate Phase II contributions. Novelty is not
established beyond the searches listed here.
