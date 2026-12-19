# Replacement economics: generation, specification cost, review, specialization

Prior-art note for Phase II (specification adequacy). Question: what does published evidence say about regenerating implementations from specs, what specs and proofs cost, and when a shared abstraction loses to specialized code?

**Verification legend.** **[R]** I read the full text or the cited section (PDF pulled and grepped for the numbers quoted). **[A]** I read only the abstract or landing page. **[S]** I saw only a search snippet or a secondary quote, so treat it as unverified. Numbers carry the tag of the source they come from.

---

## 0. Verdict table

| Hyp. | Claim | Net evidence | Strength |
|---|---|---|---|
| H1 | Replacement without seeing old source preserves intent *if specs are adequate* | Holds in the one industrial case (AWS AuthV2), but there spec adequacy was established **by testing against the old implementation**. Specs are often inadequate, even expert-curated ones. | Moderate for the conditional; weak for "specs are usually adequate" |
| H3 | Specs reduce total review over repeated changes | Plausible and only anecdotally supported (AuthV2, seL4). Nobody has measured review time across change series. Review is the measured bottleneck when generation is cheap. | Weak (no direct measurement) |
| H4 | Spec-first becomes preferable as generation cost falls | The cost structure moves the right way: proof and code automation are improving fast, and specs are historically a small share of cost. Practitioner SDD reports overhead on small or brownfield tasks. | Moderate for verified/critical code; weak for general code |
| H5 | Specialized generated impls beat shared abstractions for some distributions | Strong where one verified **generator** specializes (fiat-crypto, FFTW). Clone studies show unsynchronized copies cause faults. | Strong (generator form); untested for independently regenerated copies |
| H6 | Proofs become the bottleneck | True in 2025 benchmarks (proof ≪ code success), and historically proofs dominate effort. The bottleneck is moving to **spec validation and review** as proof automation improves. | Moderate, and time-sensitive |
| H7 | Some programs stay better incrementally maintained | Supported: cross-cutting changes are expensive to re-verify, legacy behaviour *is* the spec, bugs sit at environment boundaries, and LLM migration succeeds as incremental edits. | Moderate |

(H2 is not in this note's scope.)

---

## 1. Generating many implementations from one spec and choosing among them

### 1.1 N-version programming: independence fails

- **Knight & Leveson 1986** [A, via the abstract reproduced in a [KTH course summary](https://www.kth.se/social/files/564df871f2765419e306178d/KnightLeveson.pdf); [DOI](https://doi.org/10.1109/TSE.1986.6312924)]. 27 versions were written independently from one specification at two universities and run on 1,000,000 tests. Each version was individually very reliable, but "the number of tests in which more than one program failed was substantially more than expected" under independence. In other words, independent implementations from the same spec fail on the same inputs.
- **Kim et al., "Correlated Errors in LLMs", ICML 2025** [A, [arXiv 2506.07962](https://arxiv.org/abs/2506.07962)]. Across more than 350 LLMs: "on one leaderboard dataset, models agree 60% of the time when both models err." Larger, more accurate models are *more* correlated, even across different architectures and providers.

**Bearing.**
- **H1:** agreement among N generated implementations is weak evidence of intent. They share interpretations of an ambiguous spec, so spec errors are **common-mode**.
- **Phase II:** this argues for finding divergence *within the freedom the spec allows* (determinacy witnesses, counterimplementations) instead of majority voting. Selection by agreement, as in CodeT below, inherits the correlation.

### 1.2 LLM verified generation: state of the art

| Work | Setting | Result | Tag |
|---|---|---|---|
| Misu et al., FSE 2024 ([arXiv 2402.00247](https://arxiv.org/abs/2402.00247)) | Dafny, 178 MBPP problems; GPT-4 / PaLM-2 | GPT-4: 58% verified with the best (RAG + CoT) prompt; 19% contextless; 10% with signature + tests | A |
| Clover, SAIV 2024 ([arXiv 2310.17807](https://arxiv.org/abs/2310.17807)) | Consistency checks among code, docstring and Dafny annotations | Up to 87% acceptance of correct instances, 0 false positives on adversarial ones; **found 6 incorrect programs in human-written MBPP-DFY-50** | A |
| VerMCTS ([arXiv 2402.08147](https://arxiv.org/abs/2402.08147)) | Dafny/Coq, verifier-guided MCTS | More than 30% absolute gain in pass@5000 over repeated sampling | A |
| AlphaVerus, ICML 2025 ([arXiv 2412.06176](https://arxiv.org/abs/2412.06176)) | Verus; bootstrapped by translation from a high-resource language | Generates verified HumanEval/MBPP solutions with no human input; must **filter misaligned specs/programs to prevent reward hacking** (e.g. `assume(false)`, per the [HTML v1](https://arxiv.org/html/2412.06176v1)) | A |
| AutoVerus, OOPSLA 2025 ([arXiv 2409.13082](https://arxiv.org/abs/2409.13082)) | Verus proof generation only (code + spec given), 150 tasks | More than 90% proved; more than half in under 30 s or 3 LLM calls | A |
| FVAPPS ([arXiv 2502.05714](https://arxiv.org/abs/2502.05714)) | Lean 4; 4,715 samples (1,083 curated) | 406 theorems from 100 samples: Sonnet proves 30%, Gemini 18% | A |
| VERINA ([arXiv 2505.23135](https://arxiv.org/abs/2505.23135)) | Lean, 189 tasks; code, spec, proof | o3: **72.6% code, 52.3% spec sound+complete, 4.9% proof** (1 trial) | A |
| CLEVER, NeurIPS 2025 ([arXiv 2505.13938](https://arxiv.org/abs/2505.13938)) | Lean, 161 HumanEval-derived problems; spec must match held-out spec | Few-shot LLMs solve at most 1/161 end-to-end ([HTML](https://arxiv.org/html/2505.13938)) | A |
| Sosso et al. audit of CLEVER, 2026 ([arXiv 2605.23772](https://arxiv.org/abs/2605.23772)) | Agentic stacks (Claude Opus 4.6, GPT-5.4, Kimi K2.5) | **80/161 reference specs arguably erroneous**; agents write valid specs for up to 98.8% of entries and reach up to 96.2% end-to-end success on sound entries | A |
| Vericoding benchmark ([arXiv 2509.22908](https://arxiv.org/abs/2509.22908)) | 12,504 specs (Dafny 3,029 / Verus 2,334 / Lean 7,141) | Success: 82% Dafny, 44% Verus, 27% Lean; NL descriptions do not help significantly; pure Dafny verification rose 68%→96% in one year | A |
| Vero, 2026 ([arXiv 2608.13522](https://arxiv.org/abs/2608.13522)) | 43 multi-module Lean repositories; code + proof | Best agent fully solves **24/43**; closes no specs on the hardest repos; an audit mechanism lets agents prove a spec unsatisfiable or a reference wrong | A |

**Selection among candidates.** CodeT ([arXiv 2207.10397](https://arxiv.org/abs/2207.10397)) [A] picks among sampled programs by "dual execution agreement" with LLM-generated tests. That raised HumanEval pass@1 by 18.8 points absolute, but it is agreement-based (see 1.1). In the verified setting the verifier is the selector (VerMCTS, AlphaVerus), and the failure mode becomes **spec gaming**: AlphaVerus needs an explicit filter for it.

**Bearing.**
- **H4:** generation against a fixed formal spec is improving fast. Function-level Dafny is mostly solved. Lean at repository level is about half solved (Vero).
- **H1:** the binding constraint is spec quality. The specs below are expert-written or curated, and still:
  - half of CLEVER's reference specs are questionable;
  - Clover found 6 wrong programs in a curated set;
  - Vero had to add an unsatisfiability/incorrectness audit channel.
- **H6:** see §2.4.

### 1.3 Spec-driven development (SDD) practice

- **GitHub Spec Kit** ([repo](https://github.com/github/spec-kit); [`spec-driven.md`](https://raw.githubusercontent.com/github/spec-kit/main/spec-driven.md)) [R]. This is a manifesto, not evidence. Claims made:
  - "Specifications don't serve code—code serves specifications";
  - "maintaining software means evolving specifications";
  - code is "continuously regenerated output";
  - specs "must be precise, complete, and unambiguous enough to generate working systems."

  No measurements are given. This is H4 stated as a design premise.
- **Kiro** ([docs](https://kiro.dev/docs/specs)) [A]: requirements → design → tasks as markdown, with user stories and GIVEN/WHEN/THEN acceptance criteria.
- **Böckeler (Thoughtworks), "Understanding Spec-Driven-Development: Kiro, spec-kit, and Tessl"**, martinfowler.com, Oct 2025 ([link](https://martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html)) [R]. A qualitative, single-practitioner trial. Findings:
  - She distinguishes *spec-first*, *spec-anchored* and *spec-as-source*. All tools she found are spec-first, and the "spec maintenance strategy over time" is usually "left vague or totally open."
  - Kiro turned a small bug into 4 user stories and 16 acceptance criteria ("a sledgehammer to crack a nut").
  - With spec-kit, she thinks she could have implemented the feature herself in the time spent reviewing its markdown output.
  - The agent ignored notes that described existing classes and regenerated them, creating duplicates.
  - She saw non-determinism when generating repeatedly from the same spec. Making the spec "more and more specific to increase the repeatability" reminded her of MDD (model-driven development) pitfalls.

**Bearing.**
- **H4:** in natural-language SDD, the spec gets pushed toward code-level detail to recover determinacy. That is the "spec is just programming" objection (§3.3), observed in practice.
- **H7:** SDD tools handle brownfield code badly.
- **Phase II:** this is the informal version of the output-determinacy question. Phase II makes it checkable.

### 1.4 When is generated code accepted with less review?

| Case | What was accepted | What substituted for review | Residual review | Tag |
|---|---|---|---|---|
| Meta TestGen-LLM, FSE 2024 ([arXiv 2402.09171](https://arxiv.org/abs/2402.09171)) | LLM-improved unit tests | Filters that guarantee the tests build, pass reliably and add coverage. 75% built, 57% passed reliably, 25% raised coverage. | Engineers still accepted per diff: 73% landed | A |
| Google LLM migrations, ICSE-SEIP 2025 ([arXiv 2501.06972](https://arxiv.org/abs/2501.06972)) | Code migrations | Build/test validation plus LLM checks | "Quality is assured through the manual review process … same as for purely human-generated code." 80% of landed modifications fully AI-authored; ~50% end-to-end time saved (engineer estimate). In one migration (149k lines in 3 months), "**the bottleneck … was the speed at which engineers could review the changes**", and generation was throttled to avoid overwhelming reviewers. ~87% of AI code was committed unchanged. | R |
| AWS AuthV2, ICSE 2025 ([PDF](https://cdn.amazon.science/bb/40/22ac44f84f6d8eb625ac9666a00f/formally-verified-cloud-scale-authorization.pdf)) | A verified Dafny replacement of the IAM authorization engine | Dafny proofs against a spec, plus differential and shadow testing against the old engine | They **built an idiomatic Dafny→Java compiler so that AuthV1 operators could review the generated Java**. A proof did not remove human review. | R |

**Bearing on H3.**
- Machine-checkable acceptance criteria do raise acceptance. But no study measures review *time* saved by a spec or proof over a series of changes.
- In both large industrial cases, humans kept reviewing generated code, and review throughput was the stated limit.

---

## 2. Cost of specifications and proofs

### 2.1 Effort ratios

| System | Code | Proof / spec | Effort | Tag |
|---|---|---|---|---|
| seL4, Klein et al., TOCS 2014 ([PDF](https://sel4.systems/Research/pdfs/comprehensive-formal-verification-os-microkernel.pdf)) | ~10k lines of C | Abstract spec took **4 person-months**; executable-spec translator setup took 3 pm | Kernel development **2.2 py**; correctness proof **~20 py** (9 py frameworks/tools, 11 py seL4-specific: 8 py refinement 1, 3 py refinement 2); $362/SLOC overall, estimated $127/SLOC to repeat (6 py proof + 2 py kernel); EAL6 rule of thumb ~$1k/LOC | R |
| CompCert, Leroy, CACM 2009 ([PDF](https://xavierleroy.org/publi/compcert-CACM.pdf)) | 14% of 42k Coq lines are compiler algorithms | 10% semantics specs, **76% proof** | ~3 py | R |
| IronFleet, SOSP 2015 ([PDF](https://pdos.csail.mit.edu/6.824/papers/ironfleet.pdf)) | IronRSL + IronKV | Trusted high-level spec only **85 SLOC (IronRSL), 34 SLOC (IronKV)**; proof annotation to code **3.6:1** | ~3.7 py including the methodology | R |
| Verus, SOSP 2024 ([PDF](https://www.wisdom.weizmann.ac.il/~padon/verus-sosp2024.pdf)) | 6.1k impl lines over 5 case studies | 31k proof lines: **5.1:1** aggregate, 3.9–13.3:1 per system; allocator's user-facing spec is 37 lines. The same paper cites seL4 at more than 20:1, Ironclad at 5:1 and Hyperkernel at 0.03:1 (push-button, restricted expressiveness). | — | R |
| AWS TLA+, Newcombe et al., CACM 2015 ([PDF](https://www.cl.cam.ac.uk/teaching/2021/HLog%2BModC/How-Amazon-Web-Services-Uses-Formal-Methods.pdf)) | Designs, not code | TLA+ used on 10 large systems at the time; engineers "learn TLA+ from scratch and get useful results in two to three weeks" | — | R |
| AWS AuthV2 (above) | Dafny engine compiled to Java | Effort "split evenly between (i) specification, proofs, and implementation; (ii) compilation; and (iii) testing and validation" | 4 years; 3× faster in production | R |
| Cedar, FSE 2024 ([arXiv 2407.01688](https://arxiv.org/abs/2407.01688)) | Rust production code plus a Lean model | Proofs found 4 validator bugs; differential random testing + property testing found 21 more | — | A |

**Scaling law.** Matichuk et al., ICSE 2015 ([abstract](https://trustworthy.systems/publications/nictaabstracts/Matichuk_MAJKS_15.abstract)) [A]:
- 15,018 lemmas, ~215k lines of Isabelle (seL4 plus the two largest AFP developments);
- "a consistent **quadratic** relationship between the size of the formal statement of a property, and the final size of its formal proof";
- prior work found proof effort linear in proof size.

So spec size drives proof cost super-linearly.

**Pattern.**
- In every system, the trusted spec is small: seL4's abstract spec was 4 pm of 20 py; IronFleet's specs are 34–85 SLOC.
- Proof is 3.6–20× code and dominates effort.
- If LLMs collapse proof cost (§1.2), the remaining human cost concentrates in the spec and its validation. **This is the strongest structural support for H4.**

### 2.2 Proof maintenance

- **seL4** [R, same TOCS paper, §7]:
  - Local code changes (optimisations): reverification "always low and roughly proportional to the size of the change."
  - A new batched syscall: 1 day to implement, under 0.25 pm to adjust the proof.
  - Adding interrupts, ARM page tables and address spaces: modified ~12% of the Haskell code and added 37%; reverification took **1.5–2 py, ~32% of the prior proof investment**.
  - Reply capabilities: "less than 5% of the total code base" changed, but cross-cutting, and it cost **~1 py, 17% of the original proof effort**.
  - "Fundamental changes to existing features are bad news."
  - Upside: "implementation bug fixes" stop occurring as a change class.
- **QED at Large** (Ringer, Palmskog, Sergey, Gligoric, Tatlock; FTPL 2019; [arXiv 2003.06458](https://arxiv.org/abs/2003.06458)) [A]: a survey covering proof maintenance, proof repair, regression proof selection, and the process lessons of seL4-scale projects. It is the canonical index into proof-repair tools, but reports no aggregate cost number.
- **Baldur**, FSE 2023 ([arXiv 2303.04910](https://arxiv.org/abs/2303.04910)) [A]: whole-proof generation plus LLM repair from error messages. Together with Thor it proves 65.7% of 6,336 Isabelle theorems automatically, and the repair step adds proving power.
- **Proof instability.**
  - Mariposa, FMCAD 2023 ([PDF](https://www.andrew.cmu.edu/user/bparno/papers/mariposa.pdf)) [R abstract]: over 17,043 SMT queries from 6 projects, the newest Z3 is unstable on **2.6%** of queries, and on up to **5.0%** for individual projects. Solver upgrades often make projects *less* stable.
  - AuthV2 [R] added brittleness thresholds to CI and refactored the most brittle proofs.

**Bearing.**
- **H6:** maintenance cost tracks *conceptual cross-cutting* of the change, not lines changed. That is exactly the case where regenerating an implementation cannot avoid re-proving.
- **H7:** programs whose evolution is dominated by cross-cutting feature changes pay 17–32%-of-original-proof per change (seL4's experience). That is an argument for keeping proofs of stable kernels and not regenerating.

### 2.3 How often are specs wrong?

| Source | Finding | Tag |
|---|---|---|
| Fonseca et al., EuroSys 2017 ([PDF](https://homes.cs.washington.edu/~arvind/papers/dsbugs.pdf)) | 16 bugs in IronFleet, Verdi and Chapar: 11 in the unverified shim, 3 in verification tooling, **2 in specs**; **no protocol bugs**. Bug I1: IronFleet's top-level spec did not require exactly-once semantics. A **7-line patch disabling deduplication still verified.** The developers' answer: their understanding of linearizability excluded exactly-once (an intent mismatch, not a coding slip). The authors' negative-testing tool auto-generated such verifying-but-wrong patches in 377, 18 and 8,015 iterations on average for three functions. They also proved a lemma over the composed specs showing that duplicates are permitted. | R |
| IronSpec, OSDI 2024 ([PDF](https://www.usenix.org/system/files/osdi24-goldweber.pdf)) | Spec sanity checks, spec-testing proofs and **spec mutation testing** found **10 spec bugs across all 6 real-world verified systems** examined. Five were too-weak postconditions on complex outputs that constrain only some fields, which "allows a different implementation to update the remaining unspecified fields arbitrarily." Confirmed by writing buggy implementations that still verify ("Counterexample STPs"). | R |
| CLEVER audit 2026 ([arXiv 2605.23772](https://arxiv.org/abs/2605.23772)) | 80/161 curated reference specs arguably erroneous | A |
| Clover ([arXiv 2310.17807](https://arxiv.org/abs/2310.17807)) | 6 incorrect programs in the human-written MBPP-DFY-50 | A |
| AWS AuthV2 [R] | Differential testing of the executable spec against AuthV1 found **13 differences** after ~3 pm building generators (83% instruction, 72% branch coverage). Shadow testing then showed further "corner-case correctness problems where AuthV2's specification had not modeled all the subtleties of AuthV1"; **8 shadow iterations** were deployed before the final one agreed with AuthV1 on all production samples (count printed as 10^15; the exponent was lost in text extraction). | R |
| nl2postcond, FSE 2024 ([arXiv 2310.01831](https://arxiv.org/abs/2310.01831)) | LLM-generated postconditions are "generally correct" and caught 64 historical Defects4J bugs | A |
| VERINA | Best model: 52.3% of specs sound and complete | A |

**Bearing.**
- **H1:**
  - Spec bugs are mostly **too-weak** specs: missing guarantees and unconstrained fields.
  - Too-weak specs are precisely the freedom a *replacement* implementation exploits. A regenerated implementation that never sees the old source will take that freedom; the old implementation happened not to.
  - Fonseca's negative testing and IronSpec's counterexample STPs are **direct precedents for Phase II counterimplementations and spec mutation testing.** Both found real bugs in expert-verified systems.
  - AuthV2 shows that in practice adequacy was established by using the **old implementation as the oracle**: the spec was reverse-engineered and diffed against legacy behaviour at production scale. The *new code* did not need the old source, but *validating the spec* required the old behaviour.

---

## 3. Economics when code generation is cheap

### 3.1 Productivity and review burden

| Study | Design | Result | Tag |
|---|---|---|---|
| METR, Becker et al. 2025 ([blog](https://metr.org/blog/2025-07-10-early-2025-ai-experienced-os-dev-study/), [arXiv 2507.09089](https://arxiv.org/abs/2507.09089)) | RCT: 16 experienced OSS developers, 246 issues in their own mature repos (~22k stars, 1M+ LOC) | AI-allowed issues took **19% longer** (CI +2% to +39%). Developers forecast −24% and believed −20% afterwards. Outcome = "code will pass review", including style, testing and docs. METR notes AI may be weaker with "very high quality standards, or … many implicit requirements." | R |
| METR update, Feb 2026 ([blog](https://metr.org/blog/2026-02-24-uplift-update/)) | Follow-up, Aug 2025 onward; 10 returning + 47 new developers | Returning developers: **−18% time** (CI −38% to +9%); new developers: −4% (CI −15% to +9%). Selection bias is severe: 30–50% withheld tasks they did not want to do without AI. METR calls the result unreliable and probably a lower bound on speedup, and is changing the design. | R |
| Cui et al., Management Science 2025 ([DOI](https://doi.org/10.1287/mnsc.2025.00535); [draft PDF](https://economics.mit.edu/sites/default/files/inline-files/draft_copilot_experiments.pdf?download=1)) | 3 field RCTs, 4,867 developers (Microsoft, Accenture, Fortune-100) | **+26.08% (SE 10.3%)** completed tasks (weekly PRs) | R (number from draft) |
| He et al. (CMU), MSR 2026 ([arXiv 2511.04427](https://arxiv.org/abs/2511.04427)) | Difference-in-differences: Cursor-adopting GitHub projects vs matched controls | **Transient** velocity increase, with a **persistent** increase in static-analysis warnings and code complexity. Panel GMM: the quality debt drives the later velocity slowdown. "Quality assurance as a major bottleneck." The [ACM page](https://dl.acm.org/doi/10.1145/3793302.3793349) cites 3–5× lines added in the first month [S]. | A |
| DORA 2024 ([PDF](https://dora.dev/research/2024/dora-report/2024-dora-accelerate-state-of-devops-report.pdf)) | Survey model | Per 25% increase in AI adoption: delivery throughput **−1.5%**, delivery stability **−7.2%**, code review speed +3.1% | R |
| Google migrations | Experience report | Review throughput was the binding constraint (§1.4) | R |

**Bearing.**
- **H3/H4:** cheap generation moves cost into review and quality assurance. That is consistent with the thesis that a mechanically checked spec is what would let review shrink.
- It also means any approach that still needs humans to read generated code (AuthV2, Google) has not removed the bottleneck.
- Evidence on aggregate productivity is genuinely mixed and fast-moving. The RCT on mature repos was negative in early 2025; large enterprise RCTs were positive; the 2026 data is unusable because of selection bias.

### 3.2 "Specifications are programming in another language"

- **Dijkstra, EWD 667** ([transcript](https://www.cs.utexas.edu/~EWD/transcriptions/EWD06xx/EWD667.html)) [R]. Moving the interface (to natural language) does not remove work: "a change of interface can easily increase at both sides of the fence the amount of work to be done." Formal symbolism is a benefit, not the source of the difficulty. This applies directly to NL-spec SDD (Spec Kit, Kiro).
- **Brooks, "No Silver Bullet"** ([UNC TR86-020](https://www.cs.unc.edu/techreports/86-020.pdf); [HTML](https://www.cgl.ucsf.edu/Outreach/pc204/NoSilverBullet.html)) [R for the quote]. "The hardest single part of building a software system is deciding precisely what to build." The essential difficulty is the spec, so making code cheap leaves the essence untouched. This cuts both ways: it supports the claim that the *spec is the durable artifact*, but not the claim that the *spec is cheap*.
- **Swartout & Balzer, CACM 1982, "On the inevitable intertwining of specification and implementation"** ([DOI](https://doi.org/10.1145/358557.358572)) [S: I saw only the opening line ("Contrary to recent claims that specification should be completed before implementation begins…") and "Every specification is an implementation of some other higher level specification" in search snippets of the ACM PDF]. The argument is that implementation decisions feed back into the spec.
- **Hayes & Jones 1989, "Specifications are not (necessarily) executable"** (SEJ 4(6); [DOI](https://doi.org/10.1049/sej.1989.0045)) and **Fuchs 1992, "Specifications are (preferably) executable"** ([DOI](https://doi.org/10.1049/sej.1992.0033)) [title and venue only]. This is the classic debate on whether specs should be programs. Non-executable specs keep the abstraction that makes them small, but then they cannot be diff-tested. AuthV2 deliberately chose an executable spec so it could be diff-tested against legacy behaviour.
- **Böckeler's MDD parallel** [R, §1.3]: spec-as-source previously failed as model-driven development.
- **Hyrum's Law** ([hyrumslaw.com](https://www.hyrumslaw.com/); [*Software Engineering at Google*, ch. 1](https://abseil.io/resources/swe-book/html/ch01.html)) [R]: "all observable behaviors of your system will be depended on by somebody" once there are enough users. A regenerated implementation that varies unspecified behaviour breaks such dependents even when it is fully verified. This is the economic case for Phase II's output-determinacy checks, and a direct challenge to H1 whenever "intent" includes what users actually rely on.

**Counter-counterargument.** The verified-systems data (§2.1) shows formal top-level specs that are an order of magnitude smaller than the code: 34–85 SLOC for IronFleet, 37 lines for the Verus allocator's user-facing spec. "Spec = program in another language" holds for NL specs pushed toward determinism, and for executable models (AuthV2's spec is essentially a program). It does not hold for relational postconditions, *if* they are adequate. The adequacy gap (§2.3) is where the objection actually bites.

---

## 4. Architecture: shared abstraction vs specialization

| Source | Finding | Tag |
|---|---|---|
| Metz, "The Wrong Abstraction" 2016 ([blog](https://sandimetz.com/blog/2016/1/20/the-wrong-abstraction)) | "Duplication is far cheaper than the wrong abstraction." Shared code accretes parameters and conditionals; the remedy is to inline back into callers and delete the unused paths. A practitioner essay with no data. | R |
| Kapser & Godfrey, EMSE 2008 ([PDF](https://plg.uwaterloo.ca/~migod/papers/2008/emse08-ClonePatterns.pdf)) | Cloning is often a principled engineering tool. In Apache httpd and Gnumeric, "as many as **71%** of the clones could be considered to have a positive impact on maintainability." | R (abstract + intro) |
| Juergens et al., ICSE 2009 ([arXiv 1701.05472](https://arxiv.org/abs/1701.05472)) | 5 systems, ~1,800 manual clone-group assessments: **52%** of clone groups inconsistent; **3–23%** of inconsistencies were faults; **107 faults** found; "nearly every second unintentionally inconsistent change to a clone leads to a fault." | R |
| fiat-crypto, Erbsen et al., S&P 2019 ([PDF](https://adam.chlipala.net/papers/FiatCryptoSP19/FiatCryptoSP19.pdf)) | One high-level, proved-correct implementation is partially evaluated into the fastest-known C for **80 prime fields** and several architectures: "implementation and proof effort scales with the number and complexity of conceptually different algorithms, not their use cases." Replaced specialized hand-written code in BoringSSL (Chrome, Android, Cloudflare). | R (abstract + intro) |
| FFTW genfft, Frigo PLDI 1999 ([PDF](http://fftw.org/pldi99.pdf); [docs](http://www.fftw.org/doc/Generating-your-own-code.html)) | A special-purpose compiler generates FFTW's "codelets", hard-coded transforms for small sizes, from one DFT definition | A |
| Partial evaluation (Jones, Gomard, Sestoft 1993, [free book](https://www.itu.dk/people/sestoft/pebook/)); GCC function multiversioning ([docs](https://gcc.gnu.org/onlinedocs/gcc/Function-Multiversioning.html)) | The standard mechanisms for "one source, many specialized variants": a compile-time specializer, and per-ISA clones dispatched at runtime | link-level only |
| Product-line economics: SEI SIMPLE (Clements, McGregor, Cohen 2005, [TR](https://www.sei.cmu.edu/library/the-structured-intuitive-model-for-product-line-economics-simple)); Böckle et al., IEEE Software 2004 ([DOI page](https://www.computer.org/csdl/magazine/so/2004/03/s3023/13rRUxBJhl2)) | Cost models of the form shared-asset cost + Σ(unique + reuse cost per product) | A. I did **not** verify any break-even product count; the "≈3 products" figure that circulates has no primary source here. |

**Bearing on H5.**
- The strongest evidence is fiat-crypto. One spec plus one verified generator yields many specialized, faster implementations, with proof cost independent of how many variants exist. That is H5 in its *generator* form.
- The clone literature gives the downside of *unsynchronized* specialization: inconsistent edits cause faults at a high rate.
- Regenerating every specialization from a single checked spec removes Juergens' failure mode (no manual propagation), with two caveats:
  1. Spec errors become common-mode across all variants (§1.1).
  2. Variants may diverge in **unspecified** behaviour (IronSpec's unconstrained fields; Hyrum's Law). Specialization is safe only where the spec is determinate on observables, or where dependents are proven not to observe the difference. That is Phase II's output-determinacy check, applied per variant.
- **No study found** measures maintenance cost of N independently LLM-generated specializations under one spec. This is a gap.

**Bearing on H7.** Metz and Kapser–Godfrey are about *incorrect* abstractions. Neither says a correct, stable abstraction should be dissolved. seL4-style kernels, where the abstraction is the verified artifact, are the case for incremental maintenance.

---

## 5. Strongest evidence against the thesis

Ranked by my judgment of how much each undermines "specs durable, implementations disposable."

1. **Expert specs are frequently inadequate, and nothing checks them.**
   - 80/161 reference specs in a curated, published benchmark are arguably wrong (CLEVER audit).
   - 10 spec bugs across all 6 real verified systems checked (IronSpec).
   - A 7-line change disables exactly-once semantics and still verifies (Fonseca).

   If the durable artifact is unreliable and each regeneration exploits its slack, disposability *amplifies* spec defects.
2. **Industrial replacement needed the old implementation as oracle.** AuthV2, the best real instance of verified replacement, found 13 spec-vs-legacy differences in testing and needed 8 shadow-deployment iterations at production scale before matching. "Replace without seeing the old source" worked only because they could *run* the old system. For a first version, or once the old system is gone, that oracle does not exist.
3. **Independent implementations fail together.** Knight & Leveson; LLM error correlation (60% agreement on errors; stronger in better models). Diversity from regeneration does not buy assurance.
4. **Humans still review verified or generated code, and review is the measured bottleneck.** Google throttled generation to reviewer throughput. AuthV2 built a compiler to make the verified output human-reviewable. Cursor adopters accumulated persistent complexity. DORA shows stability falling with AI adoption.
5. **NL spec-driven development drifts back into programming.** Böckeler saw non-determinism across regenerations and specs pushed toward code detail, and drew the MDD parallel. Dijkstra and Brooks: the hard part is the spec. Spec Kit's claims are unmeasured.
6. **Proof cost is super-linear and change-sensitive.** Proof size grows quadratically with statement size (Matichuk). Cross-cutting changes cost 17–32% of the original proof in seL4. SMT instability hits 2.6–5% of queries and worsens across solver upgrades.
7. **Bugs concentrate where specs stop.** In Fonseca's study, 11 of 16 bugs were in unverified shims or environment assumptions, and none were in verified protocol logic. Specs that do not model the environment leave the most failure-prone code outside the "regenerate from spec" loop.

---

## 6. Implications for Phase II (from the evidence above)

- **Counterimplementations and spec mutation testing have direct precedents that found real bugs.** Fonseca's negative testing produced verifying patches that disable deduplication; IronSpec's Counterexample STPs and spec mutation found 10 bugs. Phase II's novelty is in:
  - making these *witness-producing and routine* over the Rattle contract surface;
  - adding **output-determinacy witnesses** (x, y1, y2), which target IronSpec's dominant bug class (unconstrained output fields) more directly than mutation does.
- **AuthV2's process is spec validation by differential execution against the predecessor.** This parallels Phase I's `follows` (old contracts restated over new code), run in the other direction. A comparison mode for two verified implementations (Phase II item 7) would turn AuthV2's shadow-testing into a static, spec-relative check.
- **Where to look for a measurable H3 result.** Nothing in the literature measures review effort across a *series* of changes under a fixed spec. An experiment that counts reviewer-visible diffs (code vs spec vs `follows` report) across Rattle crate version histories would be new.

## 7. Gaps and unverified items

- **No primary source found for:**
  - review-time reduction attributable to formal specs over repeated changes (H3);
  - maintenance cost of many independently generated specializations under one spec (H5);
  - a product-line break-even product count.
- **Abstract-only [A]** rows above should be read in full before being cited as anything stronger. Priorities:
  - CLEVER audit (the 80/161 figure and its taxonomy);
  - Vero (spec-audit statistics);
  - Cursor DiD (effect sizes);
  - QED at Large §7 (proof-repair tool results).
- **Snippet-only [S]:** Swartout & Balzer content; the Cursor "3–5×" figure.
- The Knight & Leveson original PDF (sunnyday.mit.edu) timed out. The quoted abstract text comes from a KTH course summary that reproduces it.
