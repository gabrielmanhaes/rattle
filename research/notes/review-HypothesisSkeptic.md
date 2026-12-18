# Review — HypothesisSkeptic: the case against "specs durable, implementations disposable"

Scope: steelman the null hypothesis against the bet and against building A (semantic diff) / B (replacement
check) as drafted in `research/DESIGN_DRAFT.md`. Paths relative to `/home/gabriel/rattle`. Unmarked claims cite
source; inferences are marked [INFERENCE].

## 0. The claim under attack, stated so it can fail

The bet has three parts. Each can fail on its own:
- H1 (durability): across real revisions, contracts change much less often than bodies, so a spec can serve as a
  fixed authority while bodies vary.
- H2 (cost asymmetry): when the body is cheap, the remaining cost is *establishing correctness*. Tooling around the
  spec (diff, replacement check) cuts that cost substantially.
- H3 (adequacy): the spec captures what consumers actually depend on, so "refines the authority" is the right
  acceptance criterion for a replacement.

The strongest case against the bet is that in Rattle the expensive artifact is the **proof**, not the body or
the spec. Proofs are tied to the implementation, so they are just as disposable, and just as costly to rebuild,
as the body. On that view, A and B automate the cheap part (a 15-line refinement step) and leave the dear part
(thousands of lines of implementation proof) untouched.

## 1. Proof cost dominates; the tooling targets the cheap part

- All of `examples/zlib`: 7,493 lines of `.rt` against 19,976 lines of `.antt` (`research/notes/src-examples.md:93`).
  `third_party/lean-zip`: 3,216 `.rt` / 4,255 `.antt` (`:94`). That is roughly 2.7 lines of proof per line of code
  in zlib.
- A variant's glue is 23–24 lines of `.rt`, and its proofs are 15 identical lines across the three variants
  (`src-examples.md:40,89`). The note itself concludes: "a variant swap is about 40 lines of glue over thousands of
  lines of implementation proof. The proof that the glue is right is three one-liners" (`:96`).
- Consequence: the refinement step that A/B mechanize is already near-free by hand. A "disposable" implementation
  still brings its own full proof base (B builds "the candidate's own proofs + wrapper goals",
  DESIGN_DRAFT.md §B). If an LLM can produce the body cheaply but not the proofs, the bottleneck is proof
  synthesis against a fixed spec. That is H2's real target, and A/B do not touch it. [INFERENCE] A fair
  measurement will show that the wrapper goals are under 1% of the proof effort for any non-trivial replacement.
- Counter-counterpoint (to be fair): a fixed spec *is* what makes proof synthesis well-posed. But that holds today
  without new tooling: write the authoritative header and let the candidate prove against it. The zlib variants
  already do exactly this (DESIGN_DRAFT.md "delegating wrapper").

## 2. Specification adequacy: "refines" is only as good as the authority

- Weak contracts still prove. The compiler accepts, with no warning, clauses that "say less than [they] read":
  constant names in patterns bind variables (`Some LIMIT` matches any `Some`), suffixed literals bind,
  `let (Hue::Warm, n) = result` tests nothing, `x∷[]` with no spaces is one variable
  (`rattle/docs/THREAT_MODEL_DETAILS.md:110-118`). "Neither is complete" (`:103`). No command prints what a clause
  resolves to (`:105`).
- A semantic diff that compares two such clauses reports *logical* refinement of what they mean, not what they read
  as. If the authority is vacuous, every candidate refines it, and B's verdict reads "accepted".
  DESIGN_DRAFT open question 2 (vacuity) recognises this only for unsatisfiable `requires`; the more common failure
  is a vacuous `ensures`, which makes the forward check *trivially pass*.
- Allowed failure modes are part of every contract. Any run may abort for OOM, stack, threads, or too-large types;
  "the compiler's theorem also allows a stack overflow at any call ... an executable that reports one at once
  satisfies it" (`THREAT_MODEL_DETAILS.md:21`). A body that always runs out of memory "meets any `ensures`, even
  as `#[total]`" (`:27`), and `tests/programs/variants.sh` proves such a body in place of a real solver. So a
  disposable implementation that is *useless* is accepted by B unless the authority carries a `main`-level limit,
  and even that leaves out the runtime's calls (`:25`). The draft's soundness argument leans on exactly this
  ("stack overflow is allowed by every contract anyway"). That is sound, and it is also the reason the result is
  weak.
- Underspecified results: many real contracts are relations, not functions (e.g. `Deflates` admits many valid
  compressed streams). A replacement that is "correct" may change output bytes, compression ratio, and
  determinism, and consumers who diffed outputs, cached hashes, or tested golden files break. [INFERENCE]
- Non-functional properties are out of the contracts entirely: time, memory high-water mark, constant-time
  behaviour / side channels, allocation pattern, and stack depth ("There is no way to state or prove a program's
  stack requirements", `:21`; frames vary by optimisation level, `:23`). For zlib, the whole reason three
  variants exist (`faster`, `assembly`, `lean_zip`) is non-functional. The spec is by construction the part that
  does *not* distinguish them. So "implementations are disposable" holds only modulo the very properties that
  motivate replacing them.

## 3. The link already enforces what callers use; A mostly flags unused weakenings

- Callers see only callee contracts (`rattle/logic/README.md`). A weakening that a consumer uses breaks that
  consumer's build at the exact goal (`src-examples.md:62`). A strengthened `requires` breaks at the call site
  (`:64`). A weakened `requires` or strengthened `ensures` breaks in the variant itself (`:65-66`). A dropped
  `#![total]` breaks in `zip` (`:67`).
- What the existing build misses: (a) weakenings that **no consumer uses** (`:63`, and `Claims.antt` edits that keep
  every proof valid, `:69`); (b) variants not currently `select`ed (`:70`).
- (a) is by definition harmless to every *present* consumer. A's value is then only for *unknown/future*
  consumers, meaning published libraries. For an in-repo, closed-world monorepo (Rattle today), that value is small.
  [INFERENCE] Expect A's "breaking" findings to be dominated by unused weakenings, which may be read as noise or
  even as intended relaxations.
- (b) is cheaper to fix by building every variant in CI (a BUILD/CI change) than by a new tool.
- The link matches callee contracts by `refl` (`logic/statements/src/Linking/Crates.antt:219-232`). So even when A
  certifies "head refines base", consumers' proofs are not reused across the change unless they go through a
  wrapper. Every caller must be re-checked anyway (rebuild). The diff therefore saves *diagnosis* time, not proof
  time.

## 4. The refinement check is textbook; what remains is ergonomics

- The rule is Liskov–Wing / America behavioural subtyping (`research/notes/prior-art-diff.md:11,23`). Dafny
  `refines`, Why3 clones, and SPARK spec/body separation already implement "spec as interface"
  (`prior-art-diff.md:13`). Rattle's own logic already has it, proved sound: `Restating.follows`
  (`logic/descriptions/src/Linking/Refinement.antt:43-62`), `consequence_is_sound`
  (`logic/statements/src/Proofs/Refinement.antt:354-364`).
- So the research contribution cannot be the check. It can only be (i) the classification lattice, (ii)
  presentation, and (iii) authority pinning. None of these tests the research question ("which design decisions
  become preferable as implementation cost → 0") unless the evaluation measures human/agent decisions, not tool
  output. The draft has no evaluation section at all.

## 5. Tactic incompleteness makes the main verdicts "unknown"

- The lattice relies on `proved` vs `not proved`. "A failed conversion does not refute propositional equality"
  (`research/notes/src-antt.md:102`). Counterexamples come only from `grind`/`omega` `NothingFound`
  (`src-antt.md:21-22,338`), with caveats (§3.3 there). Tactics need every spec helper unfolded "or the tactic proves
  less and refutes spuriously" (`src-antt.md:287`).
- The reverse direction (needed for "equivalent" / "stronger") has no hand-written lemmas by construction, because
  nobody wrote proofs for the reverse harness. [INFERENCE] For non-arithmetic specs (`Deflates`, `Inflates`, format
  decoders) I expect the default tactic to fail most reverse goals. Most functions would then land in
  `at-least-as-strong` / `possibly-breaking`. Those labels say "we don't know" in two colours.
- The draft does not estimate the unknown rate. If it is above roughly 30% on real diffs, CI exit code 1
  ("some breaking/unknown") becomes the norm and users will ignore or bypass it. [INFERENCE]

## 6. Body-derived contract parts break "spec-only" authority

- Some contract parts are inferred from the **body**: which thread locals must be alive
  (`rattle/compiler/proving/statements/README.md:477`) and the real type behind `impl Trait` (`:295`)
  (`research/notes/src-logic-contracts.md:37-39,177`). Constants and type models are crate-local.
- So "the header is the spec" is false in Rattle. A CONTRACTS.lock that hashes header text plus spec files does not
  pin the effective contract. The draft's answer is to report `unknown`. Combined with §5, that further enlarges the
  unknown set.
- Data refinement (changed type definitions/models) is a declared non-goal. Yet replacing an implementation with a
  different representation is the *normal* case of a rewrite. "Disposable implementations" that may not change
  their types are not very disposable.

## 7. Coupling to provisional, undocumented compiler forms

- Forms the harness must copy verbatim are labelled provisional: one-triple specs naming other clauses
  (`compiler/proving/statements/README.md:21`), stated limits (`:56`), `specs/Allows.antt` (`:76`),
  `#[default_in_dyn]` (`:205`), `given` (`:398`), and `extern "Rattle"` (`compiler/backend/abi/ffi/README.md:154`).
- The harness rewrites imports and relocates `specs/` trees by text. Bazel rules refuse extra files in `proofs/`
  (`THREAT_MODEL_DETAILS.md:91`). `lemmas/` has its own import rules (`:93`). Every such rule is a place where the
  harness generator must track the compiler. [INFERENCE] The maintenance cost lands on whoever changes the
  compiler, with silent `unsupported` growth as the failure mode. Rattle has no stable contract-printing interface
  (`:105`) to build on.
- Copying I's crate wholesale (including BUILD `axioms`) imports I's assumptions into the judgement (open question
  5). A false listed axiom "proves any contract" (`THREAT_MODEL_DETAILS.md:85`). The assumptions diff must
  therefore be a hard gate, not a report section.

## 8. Is H1 even true? Specs co-evolve with code

- zlib's README claims the contracts are "defined once", but only the predicates are. Headers are copied into 7
  files and nothing compares them (`src-examples.md:50`). This is evidence that in practice the spec *does not*
  sit still as an authority. It is maintained alongside each implementation.
- In proof-heavy codebases, specs are routinely strengthened to make proofs go through: new `ensures` conjuncts are
  added because a caller needed them, and `requires` are tweaked for a lemma. [INFERENCE] If most commits that touch
  bodies also touch headers or `specs/`, then H1 fails and B's lock is constantly re-authorized. That turns
  "authorize" into a rubber stamp.

## 9. What would falsify the bet (pre-registered)

Any one of these, measured on Rattle's own history plus a replacement study, counts against it:
- F1 (H1): in the git history of `rattle/library`, `examples/*`, and `tests/programs`, at least 40% of commits that
  change a pub function's body also change its header or a cited `specs/` definition.
- F2 (H2): for agent- or human-produced replacements, the wrapper/refinement goals are under 5% of total proof
  lines or proof-time, *and* A/B do not cut time-to-accepted-replacement by at least 25% versus the status quo
  (hand-written wrapper + full build).
- F3 (H3): of B-accepted replacements, at least 10% are rejected on review or by tests for reasons the authority did not
  state (wrong output format/bytes, perf regression beyond 2×, memory, nondeterminism, OOM-style trivial bodies).
- F4 (tooling): on real diffs, the `unknown` share (not proved, no witness, unsupported) exceeds 30% of changed
  functions, or more than half of A's "breaking" reports are unused weakenings that reviewers judge irrelevant.
- F5 (maintenance): over a fixed window of upstream compiler commits, the harness generator needs a change for
  more than 1 in 10 commits touching `compiler/proving/statements` or the crate layout.

## 10. What a fair experiment must collect

1. **History mining** (cheap, decisive for H1): per commit and per pub function, whether the body / header / spec
   deps changed. Report co-change rates. Include `CONTRACTS`-like copied headers (zlib variants).
2. **Cost ledger per replacement**: lines and wall-clock for body, own proofs, glue, and wrapper goals; build
   CPU-seconds; number of agent iterations. Compare three arms: (a) status quo (hand wrapper), (b) B, and (c)
   spec-free baseline (rewrite + re-prove consumers). Use at least 10 tasks, not just zlib. Use blinded tasks where possible.
3. **Ground-truth labelled diff corpus** for A: seeded mutations (the `src-examples.md:60-70` table plus the
   `Contracts that mislead` patterns) *and* real historical header changes, labelled by hand. Report precision and
   recall per lattice class and the unknown rate per spec domain (arithmetic vs. inductive/format).
4. **Adequacy probe**: for each accepted replacement, run differential tests against the original (outputs,
   perf, peak RSS, stack depth at O3 vs dev, which `THREAT_MODEL_DETAILS.md:23` shows diverge), and include
   deliberately degenerate candidates (always-OOM body, `variants.sh`-style). Count how many B accepts.
5. **Vacuity checks**: whether authority `requires` is satisfiable and whether `ensures` is non-trivial (e.g. a
   mutant body that should fail does fail). Report how often authorities in the repo are vacuous in part.
6. **Maintenance log**: harness-generator breakages per compiler change during the study window.
7. **Negative controls**: report results on the closed-world repo separately from a "published library,
   unknown consumers" scenario, since §3 predicts A's value lives almost entirely in the latter.

## 11. Fair concessions (where the skeptic loses)

- The soundness story is genuinely cheap: no new trusted rule, and the compiler's own call rule
  (DESIGN_DRAFT.md core idea). That is a strong engineering property.
- Unbuilt variants and unused weakenings *are* real blind spots of the current build (`src-examples.md:63,70`), and
  some tool must close them for published libraries.
- A fixed spec is a precondition for automated proof synthesis. If proof synthesis gets cheap too, the bet's
  premise strengthens. That is an argument to measure, not to assume.

## 12. Required changes to the design (ranked)

1. **Add an evaluation plan with pre-registered falsifiers (§9) and the data in §10**, starting with history mining
   for H1 *before* building B. If F1 holds, drop B's lock and keep only A.
2. **Make vacuity and degeneracy hard gates in B**: check authority `requires` satisfiability and `ensures`
   non-triviality (mutation or witness), and require a resource/limit statement or differential-test hook. Never let
   "accepted" read as "fit for purpose"; print what the contract does *not* cover (OOM, stack, perf, side channels).
3. **Reframe A's primary output around consumers**: per change, say which present consumers' goals rely on the
   changed part (via the existing builds). Label "weakening, unused by any present consumer" separately from
   "breaking", or most reports will be noise.
4. **Quantify and display the unknown rate**. Make exit codes distinguish `refuted` from `unknown`; do not fold
   them into one non-zero code. Ship the reverse direction as opt-in until its proof rate is measured.
5. **Assumption diff as a gate, computed on the harness itself** (axioms, unproved, extern, unconfined, logic),
   not just on I vs A, since the harness inherits I's BUILD.
6. **Pin the effective contract, not header text**: include body-inferred parts (thread-locals-alive,
   `impl Trait`) in the lock, or refuse to lock such functions. Admit data refinement as the main gap for
   "disposable" rewrites.
7. **Cheaper alternative first**: build all variants in CI and add a contract-printing command
   (`THREAT_MODEL_DETAILS.md:105`). Both are lower-maintenance and cover much of the same ground. Justify A/B only
   by their measured margin over these.
8. **Limit coupling to provisional forms**: report `unsupported` for any provisional form
   (`statements/README.md:21,56,76,205,398`) rather than copying it, and track harness breakage per compiler
   change (F5).
