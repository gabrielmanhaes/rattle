# Prior art for specification adequacy, and where `adequacy.sh` stands

Question: *what could a different verified implementation legally do that I might not expect?* What the tool does is
in `ADEQUACY_MODEL.md` (Q1–Q9, evidence levels 1–5) and `rattle/tools/follows/README.md`. Sources: the three Phase II
literature notes `notes/pa-adequacy.md` (PA-A), `notes/pa-relational.md` (PA-R), `notes/pa-replacement-economics.md`
(PA-E), and Phase I `research/PRIOR_ART.md`. Nothing is cited here that those notes do not cite.

Each claim keeps the reading tag of the note it comes from: **[R]** relevant text read; **[D]** official docs/README
read; **[A]** abstract or landing page only; **[S]** search snippet only; **[C]** known only through another paper's
citation; **[P]** link carried over from Phase I, not re-read. Where two notes tag one source differently, both tags
are given. [INFERENCE] marks reasoning that no source states.

One fact about the tool shapes most comparisons below (`src/adequacy.rt:195-262`, read). Q5's alternative results are
**output mutations** of the result each run returned: for integers ±1, 0 and 1; for `bool` the other value; for
`Option` `None` and `Some` of small values or of numbers in the input; for `&mut` slices reversed, unchanged, or with
the first item bumped. Each is patched into `if x == x0 { y } else { f(x) }` and built. Q3 (`pins`) runs only for
"repeatable" signatures, with no `&mut` (`src/inventory.rt:327-357`, `src/restate.rt:198-200`).

## 1. Most relevant results

Columns: **Est.** what it establishes; **Dev.** what the developer provides; **Detects** what incompleteness it
detects; **Misses** what stays undetectable; **F/H** formal or heuristic; **Exec.** executable witnesses?; **Repl.**
replacement intended?; **Rattle** relation to `adequacy.sh`.

| Work | Est. | Dev. | Detects | Misses | F/H | Exec. | Repl. | Rattle |
|---|---|---|---|---|---|---|---|---|
| **DafnyCert** (Silva et al., arXiv 2611.15548) [R, PA-A; snippet, Phase I] https://arxiv.org/abs/2611.15548 | Strong certificate: harness calls M twice on equal inputs and asserts equal returns **and** frame post-state; verifying it proves determinacy. Weak certificate: a MutDafny mutant M′ that verifies against the unchanged contract plus an input x0 with M(x0)≠M′(x0), confirmed by `dafny run`. Validator rejects `assume`/`{:axiom}`, appends `assert false` as non-vacuity probe. 91.3% of 3,910 methods certified. | Only the verified method | Output non-determinacy of the contract, frame included | Deliberate non-determinism (out of scope); a determinate wrong spec; weakness outside its 40+9 mutation operators | Certificates re-checkable by Dafny; search (mutation, Hypothesis) heuristic | Yes: x0, both outputs, and M′ itself | No (benchmark labels), but a weak certificate *is* a differing verified replacement | Q3 is its strong certificate without the frame; Q5 is its weak certificate, with output mutation + patch in place of code mutation + PBT |
| **IronSpec** (Goldweber et al., OSDI 2024) [R] https://www.usenix.org/conference/osdi24/presentation/goldweber | AST sanity flags (outputs/inputs not constrained); spec-testing proofs (STPs) over concrete values; spec mutation keeping only *stronger* mutants the current impl still satisfies. 10 spec bugs in 6 real verified systems | STPs by hand; intent judges survivors | Spec weaker than the implementation; unconstrained output fields ("a different implementation [may] update the remaining unspecified fields arbitrarily") | Weakness not reachable by one syntactic mutation; impl and spec wrong together | Filtering proved; meaning of "alive" is a hint; reports false positives | No; counterexample implementations written by hand | Partly: motivated by "a buggy update to the implementation" | Q7 requirements are STPs at the level of properties; spec mutation and ASC flags are not implemented |
| **Lahiri, FMCAD 2024** [R] https://arxiv.org/abs/2406.09757; successors nl2postcond (FSE 2024) [R §1–3, PA-A; A, PA-R] https://arxiv.org/abs/2310.01831, Spec-Harness [A] https://arxiv.org/abs/2604.00280, SpecRL [A] https://arxiv.org/abs/2604.05820 | Postcondition correct if it accepts each test (i,o); complete (graded) as the share of ≤5 output mutants (i,o′) it rejects. nl2postcond: code mutants killed by the postcondition; 64 Defects4J bugs caught | Tests (intent proxy) | Nearby wrong outputs accepted (found `==>` for `<==>` in specs labelled strong) | Untested inputs; ungenerated mutants | Per-triple proofs; failure-as-rejection is a stated conjecture | (i,o′) pair; no implementation | No | Q5's candidate outputs are exactly this output mutation. App. B rejects naive determinacy because it penalises legitimate multiple outputs; the `accepted` module answers that |
| **Pereira Silveira & Tymburibá Ferreira, SAST 2026** [R] [pdf](https://cbsoft.sbc.org.br/2026/data/papers/sast/Assessing%20Postcondition%20Completeness%20in%20Auto-Generated%20Function%20Contracts%20for%20Software%20Verification.pdf) | In OpenJML, call `f` and a same-spec clone on deep copies and prove results and frame equal | JML spec of a deterministic program | Postcondition not strongest for a deterministic program | Intended nondeterminism; determinate wrong spec | Formal on success; failure "does not necessarily imply" incompleteness | No | No (LLM spec generation) | PA-R: "the plain-Rattle double-call check, already published for JML". Q3 is the same |
| **RAT / RATSY** (Bloem et al., CAV 2007/2010) [D]/[A] https://es.fbk.eu/index.php/tools/rat/ | For temporal requirements: *assertions* must be entailed, *possibilities* must be compatible; realizability | Assertions and possibilities | Requirements too loose (assertion fails) or too strict (possibility excluded) | Properties not written down | Formal (model checking) | Satisfying traces | No; hardware requirements | Direct ancestor of Q7/Q9 (REQUIRED/PROHIBITED) and Q8. Ours asks requirements of code contracts and realizes the possibility as a verified implementation |
| **Why3 `Check_ce`** (Becker et al., F-IDE 2021) [D] https://why3.org/api/Check_ce.html; **SPARK** checked counterexamples, `--proof-warnings` [D]; **StaDy** [A] https://arxiv.org/abs/1508.01691; **Frama-C/WP smoke tests** [A] | Run a solver model under normal and giant-step RAC; classify non-conformity, sub-contract weakness, bad counterexample. SPARK drops counterexamples RAC does not confirm; proof warnings flag always-false pre/post. Smoke tests prove `false` at requires | Nothing extra | Real vs spurious counterexamples; callee contracts too weak (SW); inconsistent requirements | Smoke tests "not complete"; SW only where a caller's proof fails | Formal checks of heuristic witnesses | Yes (RAC runs) | No | Q1/Q2 are smoke tests. SW is the per-callee version of adequacy. The model's levels 1–4 follow the same discipline: AnTT values are never shown as behaviour |
| **Nitpick** (Blanchette & Nipkow, ITP 2010) [R abstract, PA-A; R manual, PA-R] https://isabelle.in.tum.de/doc/nitpick.pdf | Finite countermodels for HOL; "genuine" vs "potentially spurious" | Conjecture | Invalid conjectures, faulty specs, within finite approximation | Freedom beyond the approximated domains | Bounded; spurious possible | No (logical models) | No | Clearest existing L1/L2 split; Rattle has no model finder, only AnTT failure values (level 1) |
| **CLEVER** [R] https://arxiv.org/abs/2505.13938; **VERINA** [R partly] https://arxiv.org/abs/2505.23135; **audit of CLEVER** (Sosso et al. 2026) [A] https://arxiv.org/abs/2605.23772 | CLEVER: isomorphism proof to a hidden reference spec. VERINA: soundness/completeness vs reference by proof, else `decide`/Plausible tests, with "unknown". Audit: 80/161 references arguably erroneous | Reference spec | Mismatch with the reference | Errors in the reference; defensible readings that differ | Formal (CLEVER) / testing (VERINA) | VERINA: tests | No | Opposite design choice: the tool needs no reference spec; intent comes from the developer's requirements crate |
| **Fonseca et al., EuroSys 2017** [R] https://homes.cs.washington.edu/~arvind/papers/dsbugs.pdf | 16 bugs in IronFleet, Verdi, Chapar: 2 in specs, none in protocols. IronFleet's spec did not require exactly-once; a 7-line patch disabling deduplication still verified; negative testing generated such verifying patches automatically | System and its spec | Permitted-but-unintended behaviour | Anything their negative testing does not reach | Patches verified; generation heuristic | Yes (patched implementations) | Implicitly | The canonical NOT REQUIRED finding: a verified implementation that breaks an unstated requirement |
| **Knight & Leveson, TSE 1986** [A, PA-R and PA-E] https://doi.org/10.1109/TSE.1986.6312924 | 27 independent versions from one spec failed together far more than independence predicts | — | n/a (reliability) | — | Empirical | — | N-version | Agreement of independent implementations is weak evidence; `follows --behavior` reports differences as evidence, never agreement as proof |
| **fiat-crypto** (Erbsen et al., S&P 2019) [R abstract+intro] https://adam.chlipala.net/papers/FiatCryptoSP19/FiatCryptoSP19.pdf | One proved implementation partially evaluated into the fastest-known C for 80 prime fields; effort scales with distinct algorithms, not use cases | Generic verified algorithm | n/a | — | Formal | Yes (production code) | Yes: replaced hand-written BoringSSL code | Specialization by a single verified generator, not by independent regeneration; the tool's concern (freedom between independent implementations) does not arise there |
| **AWS AuthV2** (ICSE 2025) [R] https://cdn.amazon.science/bb/40/22ac44f84f6d8eb625ac9666a00f/formally-verified-cloud-scale-authorization.pdf | Verified Dafny replacement of IAM authorization; differential testing vs AuthV1 found 13 differences; 8 shadow iterations before production agreement; Java made reviewable by a custom compiler | Executable spec, generators, the old engine | Spec not modelling legacy subtleties | What production traffic never exercises | Proof + heuristic testing | Yes | Yes | The old implementation was the adequacy oracle. `follows --behavior` is the static analogue on proved-admitted inputs |
| **METR** RCT 2025 [R] https://arxiv.org/abs/2507.09089; update Feb 2026 [R] https://metr.org/blog/2026-02-24-uplift-update/ | Experienced OSS developers 19% slower with AI on mature repos; 2026 follow-up unreliable from selection bias | — | n/a | — | Empirical | — | — | Context only: cost moves to review and implicit requirements |

## 2. The tool's questions and their closest prior art

| Q | Closest prior art | What differs in Rattle |
|---|---|---|
| Q1 `requires` satisfiable | Frama-C/WP smoke tests [A]; GNATprove `--proof-warnings` [D]; DafnyCert V5 `assert false` [R]; Dafny proof dependencies [D]; Event-B/vacuity literature | Nothing new. Phase I's `--probe requires` |
| Q2 some result allowed | DafnyCert "infeasible" [R]; Hanfor rt-inconsistency [A]/[D]; Event-B FIS obligation [R]; CVC4 realizability [R] | Phase I's `--probe returns`. Rattle proves non-existence; it does not extract a realizer |
| Q3 contract fixes the result | DafnyCert strong certificate [R]; SAST 2026 [R]; Dafny let-such-that uniqueness (issue #5018) [R]; self-composition (Barthe et al. [A]; Terauchi & Aiken [A]) | Same harness. Compares *models* (`≡`), which Polikarpova et al. [R] call completeness relative to a declared model. Weaker than DafnyCert: no `&mut` post-state |
| Q4 admitted inputs | IronSpec "Usefulness" STPs [R]; Korat (bounded-exhaustive inputs from preconditions) [A] | Proved by the build at literal inputs; failure is "not shown" |
| Q5 other verified results at x0 | DafnyCert weak certificate [R]; Lahiri output mutation [R]; Fonseca negative testing [R]; IronSpec counterexample STPs [R]; MutDafny [A]; verus-spec-check mutation coverage [D]; OGIS distinguishing inputs (Jha et al.) [R] | Same artifact as DafnyCert's (verified, run, differs at x0). Obtained by patching an output-mutated value instead of mutating code, so every candidate is a single closed goal; the search is no more complete than Lahiri's |
| Q6 may panic / not end at x0 | AlphaVerus reward hacking incl. "allowing infinite loops" [R]; Lahiri on vacuous `ensures true` [R]; PA-R attribute report [INFERENCE] | No paper found builds a verified panicking or looping alternative as a report item; it is the elementary consequence of partial correctness |
| Q7 REQUIRED | RAT assertions [D]; IronSpec STPs [R]; seL4 proving security properties of the spec [R]/[D]; Alloy `check` [A] | Requirements are an ordinary crate compiled against the API |
| Q8 NOT REQUIRED | RAT possibilities [D]; Fonseca's verifying patch plus proved lemma that duplicates are permitted [R]; Agrawal 2026 "certified witnesses" [A] https://arxiv.org/abs/2610.20676 | A verified, executed implementation plus a proved `breaks` at x0. Nested quantifiers usually stop at "tells implementations apart" |
| Q9 PROHIBITED | IronSpec "Correctness" STPs (expected-invalid output violates Q) [R]; RAT | `never` claim built against the contracts |
| `accepted` module | seL4 intentionally non-deterministic spec [R]; Lahiri App. B [R] | PA-A found no tool that records intended freedom as a checked artifact kept across implementations |
| `follows --behavior` | AuthV2 differential/shadow testing [R]; Cedar differential testing vs a Lean model [A]; UC-KLEE / differential symbolic execution [A]; McKeeman [A] | Inputs restricted to those the old `requires` is proved to admit; both sides verified against the old contract, so each difference lies within its freedom |
| Relational requirements (§5 of the model) | Cartesian Hoare Logic k-safety (Sousa & Dillig) [R abstract]; NOMOS [A]; hyperproperties (Clarkson & Schneider) [R] | Stated at contract level as multi-call requirements; no alternatives searched for them |

Evidence levels (model §3) map to PA-R §0's ladder: level 1 = L1 (Nitpick's "potentially spurious"), levels 2–3 =
L2, level 4 = L4 by patch construction, level 5 = L4 between independent rewrites; `f` is the realizer [INFERENCE].

## 3. Classification

### Known mathematical techniques
- Determinacy as a two-copy (2-safety, self-composition) obligation (Clarkson & Schneider [R]; Barthe et al. [A];
  Terauchi & Aiken [A]).
- Vacuity as satisfiability of hypotheses; replacing subformulas by ⊥/⊤ (Beer et al. [A]; Kupferman & Vardi [A]);
  vacuity in context (Post & Hoenicke [R def.]).
- Entailment vs compatibility of properties (RAT [D]); realizability (CVC4 [R]; Comfusy [R]; Event-B FIS [R]).
- Implementation mutation as coverage (Chockler et al. [A]); spec/implementation mutation unified (Kupferman, Li,
  Seshia [R abstract+intro]).
- Distinguishing inputs between programs consistent with a specification (Jha et al. [R]).
- The patch construction: two admissible outputs at x0 plus a verified `f` yield a verified `g` differing at x0. PA-A
  and PA-R both call it elementary; it is the proof that "weak" ⇔ "two verified implementations differ".
- Partial correctness admits non-terminating bodies; behavioural subtyping and refinement (Phase I).

### Existing developer tooling
- **DafnyCert**: call-twice determinacy including frame state; verified mutated implementations run on an input where
  they differ; non-vacuity probe; rejection of `assume`/axioms. This covers Q3 and Q5's artifact. No novelty is
  claimed for either.
- **SAST 2026 OpenJML double call**: Q3 for JML.
- **IronSpec** (STPs, spec mutation, sanity flags); **MutDafny** [A]; **verus-spec-check** [D] (PBT, fuzzing, Kani,
  mutation coverage in Verus, a Rust-dialect verifier).
- **Lahiri FMCAD'24 / nl2postcond**: output- and code-mutation completeness scoring.
- Vacuity and counterexample validation: Dafny proof dependencies [D]; WP smoke tests [A]; GNATprove warnings and
  checked counterexamples [D]; Why3 `Check_ce` [D]; StaDy [A]; doomed program points [A].
- Model finders and PBT in provers: Nitpick, Quickcheck [A], QuickChick with mutants [D], Plausible [D], Alloy [A],
  TLC coverage [D].
- Requirements analysis: RAT/RATSY; Hanfor.
- Differential testing against a model or predecessor: Cedar [A]; AWS AuthV2 [R].

### Existing Rattle functionality (before this tool)
- Upstream: contracts-only caller proofs; `prove!`; AnTT failure values graded by tactic (`grind` kernel-checked for the
  posed goal, `omega` possibly spurious, `BoundMet` not a refutation; PA-A §1.7, PA-R preamble). No vacuity or adequacy
  command (PA-A §3, citing `SOURCE_INVESTIGATION.md` item 6). The threat model's advice to test a library contract by
  writing a caller with its own `ensures` is, in effect, a hand-written Q7.
- Phase I research fork: `follows --probe requires|returns|pins` (Q1–Q3), the VACUOUS verdict, the `built` check
  that a generated function is in the proved theorem, "not shown" ≠ refuted (D4).

### New engineering applications (of known techniques, to Rattle)
- Q4: admitted inputs proved by the build at literal arguments (IronSpec Usefulness STPs, automated over small
  inputs).
- Q5: Lahiri's output mutation as the candidate source, realized as DafnyCert-style verified, executed alternatives
  through the patch construction, including `&mut` slice post-states.
- Q6: verified panicking/non-terminating alternatives where the mark allows them (AlphaVerus's gaming categories as
  report items).
- Q7–Q9: RAT's assertion/possibility classification over code contracts, with requirements as a Rattle crate.
- The five evidence levels kept apart in the report (Nitpick genuine/spurious; Why3/SPARK validation discipline).
- `follows --behavior`: AuthV2/Cedar-style differential execution of old and new implementations.

### Potentially novel combinations (searches were not exhaustive)
1. **Adequacy decisions that persist across replacements.** Requirements and `accepted` declarations live in git
   beside the spec; REQUIRED requirements carry to any replacement that passes `follows` by transitivity. DafnyCert,
   IronSpec, VERINA and VerusEval are single-version (PA-A §1.12); Lahiri's 2026 position paper lists
   "compositionality over changes" as open [A].
2. **Differences between two verified implementations restricted to proved-admitted inputs and classified against
   the old contract's freedom and recorded intent** (accepted / required / for the developer). Cedar and AuthV2 test
   against a deterministic model or predecessor; PA-A found nothing that confines differences to the spec's freedom.
3. **A NOT REQUIRED verdict that pairs a RAT-style possibility with a verified, executed implementation that breaks
   the developer's requirement.** Each half has precedent (RAT; DafnyCert weak certificates; Fonseca's verifying
   patches); PA-A and PA-R found no tool combining them. Agrawal 2026 may overlap (below).

### Unresolved novelty claims (do not make)
- Patch construction from a refuted determinacy goal: PA-R found no tool doing it, but the synthesis/CEGIS literature
  was not searched beyond OGIS. (The current tool patches output mutations, not `pins` values, so this claim does not
  apply to it as built.)
- Agrawal 2026 "certified witnesses" and VerusEval's triviality checks may already include determinacy or proved
  counterimplementations (abstracts only).
- Whether verus-spec-check proves surviving mutants or only tests them (README read, USAGE.md not).
- ProofPulse and Le-Cong et al. (JML mutation completeness) [C]; arXiv 2612.12648 (Phase I, not read).
- Classifying mined invariants of a reference implementation as required / droppable (PA-R §7): not implemented.

### Gaps relative to prior art
- No `&mut` post-state in Q3; DafnyCert and SAST 2026 include the frame.
- No spec mutation, sanity flags, or per-clause redundancy (IronSpec; Dafny proof dependencies).
- Alternatives only at the simplest few inputs, and only for free functions over integers, `bool`, integer slices and
  `Option` of an integer. Q3, when it proves, covers all inputs, as DafnyCert's strong certificates do.

## 4. Economic hypotheses (from PA-E; H2 out of scope there)

**H1 — replacement without the old source preserves intent if specs are adequate.**
For: AuthV2 shipped a verified replacement [R]; formal top-level specs are small (IronFleet 34–85 SLOC [R]; Verus
allocator 37 lines [R]). Against: specs are often inadequate even when expert-written: CLEVER audit 80/161 [A],
IronSpec 10 bugs in 6 systems [R], Fonseca's verifying 7-line patch [R], Clover's 6 wrong MBPP-DFY programs [A].
AuthV2 established adequacy by running the old engine (13 differences, 8 shadow iterations) [R]. Hyrum's Law [R]: any
unspecified observable behaviour will be depended on. Knight & Leveson [A] and LLM error correlation (Kim et al.) [A]:
spec errors are common-mode.

**H3 — specs reduce total review over repeated changes.**
For: anecdotal only (AuthV2, seL4 [R]). Review is the measured bottleneck when generation is cheap (Google migrations
[R]). Against: no study measures review time across a series of changes; AuthV2 built a Dafny→Java compiler so humans
could still review [R]; Böckeler found reviewing spec-kit's markdown slower than coding [R].

**H4 — spec-first becomes preferable as generation cost falls.**
For: proof is 3.6–20× code and dominates effort (seL4, CompCert, IronFleet, Verus [R]), while specs are a small share;
generation against fixed formal specs improves fast (Vericoding: Dafny 68%→96% in a year [A]; AutoVerus >90% [A]).
Against: SDD practice pushes NL specs toward code detail and loses determinacy (Böckeler [R]); Dijkstra and Brooks:
the spec is the hard part [R]; METR's RCT found a 19% slowdown on mature repos [R].

**H5 — specialized generated implementations beat shared abstractions for some distributions.**
For: fiat-crypto [R] and FFTW [A] (one verified generator, many variants). Kapser & Godfrey: up to 71% of clones
beneficial [R abstract+intro]. Against: Juergens et al.: 52% of clone groups inconsistent, 107 faults [R]; no study measures
independently regenerated specializations; such variants may diverge in unspecified behaviour (IronSpec [R]).

**H6 — proofs become the bottleneck.**
For: VERINA o3 72.6% code vs 4.9% proof [A]; proof size grows quadratically with statement size (Matichuk [A]);
cross-cutting seL4 changes cost 17–32% of the original proof [R]; SMT instability 2.6–5% of queries (Mariposa [R
abstract]). Against: proof automation is improving fast (AutoVerus, Baldur [A]); PA-E judges the bottleneck to be
moving to spec validation and review.

**H7 — some programs stay better incrementally maintained.**
For: cross-cutting changes are expensive to re-verify (seL4 [R]); legacy behaviour is the de-facto spec (AuthV2 [R],
Hyrum [R]); 11 of 16 Fonseca bugs sat in unverified shims [R]; Google's LLM migrations succeed as incremental edits
[R]. Against: Metz [R] and Kapser–Godfrey concern wrong abstractions only; no study compares regeneration and
maintenance of a verified component directly.

Bearing on the tool [INFERENCE]: the strongest evidence against H1 (inadequate specs, legacy behaviour as oracle,
Hyrum's Law) is what Q5, Q8 and `follows --behavior` make visible, but only at the few small inputs they try and only
for the developer's written requirements. The tool narrows the H1 condition; it does not establish it.

## Links for sources not linked above

Polikarpova et al. https://arxiv.org/abs/1003.5777 · Korat https://web.eecs.umich.edu/~bchandra/publications/issta02.pdf
· Barthe et al. https://ieeexplore.ieee.org/document/1310735 · Terauchi & Aiken
https://theory.stanford.edu/~aiken/publications/papers/sas05b.pdf · Clarkson & Schneider
https://www.cs.cornell.edu/fbs/publications/Hyperproperties.pdf · Sousa & Dillig https://www.cs.utexas.edu/~isil/pldi16-chl.pdf
· NOMOS https://arxiv.org/abs/2206.06054 · Jha et al. https://people.eecs.berkeley.edu/~sseshia/pubdir/synth-icse10.pdf
· UC-KLEE https://link.springer.com/chapter/10.1007/978-3-642-22110-1_55 · McKeeman
https://www.cs.tufts.edu/comp/150FP/archive/bill-mckeeman/DifferentailTesting.pdf · Cedar https://arxiv.org/abs/2407.01688
· Hanfor https://ultimate-pa.github.io/hanfor/introduction/index.html · Post & Hoenicke
https://test.jochen-hoenicke.de/docs/php11-re.pdf · Event-B FIS
https://stups.hhu-hosting.de/handbook/rodin/current/html/generated_proof_obligations.html · CVC4
https://homepage.divms.uiowa.edu/~ajreynol/cav15a.pdf · Comfusy
http://lara.epfl.ch/~kuncak/papers/KuncakETAL10CompleteFunctionalSynthesis.pdf · Beer et al.
https://doi.org/10.1023/A:1008779610539 · Kupferman & Vardi https://link.springer.com/article/10.1007/s100090100062 ·
Chockler et al. https://link.springer.com/article/10.1007/s10703-006-0001-6 · Kupferman, Li, Seshia
https://sites.bu.edu/depend/files/2017/02/mutations-fmcad08.pdf · doomed points https://jochen-hoenicke.de/docs/hlpsw09-fm.pdf
· Dafny proof dependencies https://dafny.org/blog/2023/10/27/proof-dependencies/ · Dafny #5018
https://github.com/dafny-lang/dafny/issues/5018 · WP smoke tests https://link.springer.com/chapter/10.1007/978-3-031-72044-4_4
· GNATprove https://docs.adacore.com/spark2014-docs/pdf/spark2014_ug.pdf · MutDafny https://arxiv.org/abs/2511.15403 ·
verus-spec-check https://github.com/verus-lang/verus-spec-check · Quickcheck
https://link.springer.com/chapter/10.1007/978-3-642-35308-6_10 · QuickChick
https://softwarefoundations.cis.upenn.edu/qc-current/QuickChickTool.html · Plausible
https://github.com/leanprover-community/plausible · Alloy https://dl.acm.org/doi/10.1145/505145.505149 · TLC coverage
https://github.com/tlaplus/tlaplus/blob/master/docs/module-coverage-statistics.md · AlphaVerus https://arxiv.org/abs/2412.06176
· seL4 https://www.sigops.org/s/conferences/sosp/2009/papers/klein-sosp09.pdf, TOCS 2014
https://sel4.systems/Research/pdfs/comprehensive-formal-verification-os-microkernel.pdf · VerusEval
https://arxiv.org/abs/2610.26464 · Lahiri 2026 https://arxiv.org/abs/2603.17150 · Clover https://arxiv.org/abs/2310.17807 ·
Kim et al. https://arxiv.org/abs/2506.07962 · Hyrum's Law https://www.hyrumslaw.com/ · Google migrations
https://arxiv.org/abs/2501.06972 · Böckeler https://martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html · Dijkstra
https://www.cs.utexas.edu/~EWD/transcriptions/EWD06xx/EWD667.html · Brooks https://www.cs.unc.edu/techreports/86-020.pdf ·
IronFleet https://pdos.csail.mit.edu/6.824/papers/ironfleet.pdf · Verus https://www.wisdom.weizmann.ac.il/~padon/verus-sosp2024.pdf
· CompCert https://xavierleroy.org/publi/compcert-CACM.pdf · Matichuk
https://trustworthy.systems/publications/nictaabstracts/Matichuk_MAJKS_15.abstract · Mariposa
https://www.andrew.cmu.edu/user/bparno/papers/mariposa.pdf · Vericoding https://arxiv.org/abs/2509.22908 · AutoVerus
https://arxiv.org/abs/2409.13082 · Baldur https://arxiv.org/abs/2303.04910 · FFTW http://fftw.org/pldi99.pdf · Kapser &
Godfrey https://plg.uwaterloo.ca/~migod/papers/2008/emse08-ClonePatterns.pdf · Juergens et al. https://arxiv.org/abs/1701.05472
· Metz https://sandimetz.com/blog/2016/1/20/the-wrong-abstraction
