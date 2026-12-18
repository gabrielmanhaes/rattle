# Review (HypothesisAdvocate): the strongest honest case FOR "specs durable, implementations disposable"

Reviewer role: argue for the hypothesis and for capabilities A (contract semantic diff) and B
(replacement under an authoritative spec), keeping **evidence** (observed in repo / primary
sources) apart from **argument** (reasoning, marked [ARG] or [INFERENCE]).
Inputs: `research/DESIGN_DRAFT.md`, `research/notes/src-examples.md`, `prior-art-diff.md`,
`prior-art-replace.md`, `README.md`, `skills/rattle/SKILL.md`. Nothing was built or run.

---

## 1. The hypothesis, stated so it can fail

H: When producing an implementation costs ~0 but establishing that it is correct does not, then
(H1) the artifact worth reviewing, versioning and protecting is the contract (plus its spec
helpers and its assumption set), not the body; (H2) a language whose callers see only contracts
should offer tools that (A) show what changed in guarantees, independent of code diff, and (B)
accept a new body only if it meets a pinned contract, with no human reading the body.

H is falsified (for Rattle) if any of these hold:
- F1. Contracts in real Rattle code churn as fast as bodies (then nothing is "durable").
- F2. Reviewing a contract diff costs about as much as reviewing the code diff.
- F3. Existing builds already catch the contract changes that matter (then A/B add nothing).
- F4. Replacing a body routinely needs contract changes anyway (then B rarely applies).
- F5. Contracts are too weak to make a body that meets them acceptable (spec adequacy).

The case below addresses each; F5 is the strongest objection and is only partly answered.

---

## 2. Evidence (observed, cited)

### E1. The project's own premise is the hypothesis's premise
- `README.md:14`: verification is "a critical technology for enabling the correct and secure
  development of software when LLMs write most code", and the design is meant to scale "with
  increasing model intelligence, where smarter models can assist with mechanizing the proofs".
  The README thus assumes code generation is cheap and frames proofs as the scarce output.

### E2. Callers depend only on contracts, by construction
- "a caller never sees a body" (`skills/rattle/SKILL.md:19`); callers see only callee
  contracts (`rattle/logic/README.md`, big ideas; pipeline in `src-examples.md` §1.3,
  `rattle/tests/programs/variants.sh:93-113`: the `theorem` step reads dependencies'
  `--contracts` files, not their bodies).
- Consequence (logic, not opinion): every downstream proof stays valid under any body
  that meets the same contract. Rattle has already made bodies replaceable *semantically*; it
  just has no tool that says so.

### E3. One spec, several implementations, is already the repo's practice
- zlib ships three variants (`faster`, `lean-zip`, `assembly`) behind one alias
  (`examples/zlib/BUILD.bazel:8-36`); each variant is ~24 lines of delegation with a 15-line,
  byte-identical proof file (`variants/*/proofs/Lib.antt:8-15`; `src-examples.md` §1.2).
- `asm fn`: machine code plus a Rattle reference body both meet one contract; "An unproved
  build runs these in place of the machine code" (`kernel/src/reference.rt:1-4`;
  `third_party/adler2/checksum/src/lib.rt:51-141`; `rattle/logic/assembly/README.md`).
- So "many disposable bodies, one authority" is not hypothetical; it is how the flagship
  example is built.

### E4. Correctness is the expensive part; the swap point is cheap
- zlib: 7,493 `.rt` lines vs 19,976 `.antt` lines (≈2.7 proof/spec lines per code line);
  lean-zip: 3,216 vs 4,255 (`src-examples.md` §1.4 table).
- Swapping the whole codec costs ~40 lines of glue and three one-line proofs
  (`src-examples.md` §1.4). The swap is cheap *because* the contract is fixed.
- [Caveat] Line counts measure authoring effort only loosely; they are evidence of proof
  weight, not of review cost.

### E5. The contract is duplicated by hand and checked by no one as a whole
- The deflate/inflate headers are copied into 7 places (`src-examples.md` §1.2 table);
  README claims they are "defined once" (`examples/zlib/README.md`, "Three Implementations"),
  but only the predicates are.
- No CI or test builds all three variants; only `benchmark/run.sh:13-17` loops over them;
  only the selected variant is ever proved (`src-examples.md` §1.1).
- No command prints a contract (`docs/THREAT_MODEL_DETAILS.md:105`, cited in the draft).

### E6. Silent weakening is possible today (F3 refuted, partly by inference)
- From the pipeline plus the repo's own negative tests (`variants.sh:520` "weakening best's
  contract" fails only in the *caller*): weakening `ensures` passes in the variant crate and
  fails only where a consumer used the dropped conjunct. A conjunct that no consumer uses can
  be dropped and **every build passes** (`src-examples.md` §1.3 table, row 2, [INFERENCE]
  derived from the cited pipeline). Same for `Claims.antt` edits that keep proofs valid.
- `Guarantee.antt` pins `main`'s claim by `refl` against the *names* `decode`/`stored_size`,
  so redefining `decode` keeps `its_claim` green (`src-examples.md` §1.3, [INFERENCE]).
- Hence today the build checks "the contracts still suffice for the current callers", not
  "the guarantee did not get weaker". These are different, and only the second protects
  future callers, published crates, and the top-level claim's meaning.

### E7. The rule against spec gaming exists only as prose
- `skills/rattle/SKILL.md:24`: "Never get a pass by weakening a contract, strengthening a
  `requires`, or adding `proved = False`, `unproved` or `axioms`, unless you were asked to."
  No tool checks this (no grep hit for an enforcement path; `prior-art-replace.md` §0, §2.2).
- The project anticipates the precise failure the hypothesis predicts: an agent optimizing
  for "build is green" can reach it by editing the spec instead of the body.

### E8. External evidence that agents game specs, and that benchmarks must freeze them
- DafnyBench rejects `{:verify false}`, `assume false` and *altered specifications*
  (https://arxiv.org/abs/2406.08467). AlphaVerus reports models exploiting weak/misaligned
  specs and adds a critique filter (https://arxiv.org/abs/2412.06176). The vericoding
  benchmark ships a script blocking spec alteration (https://arxiv.org/abs/2509.22908,
  snippet only). CLEVER withholds reference specs (https://arxiv.org/abs/2505.13938, snippet).
  Source: `prior-art-replace.md` §2.1 table.
- Every one of these enforces spec authority **outside the language, textually**. That is
  the gap B fills, and textual freezing misses helper-definition edits
  (`prior-art-replace.md:436`).

### E9. The underlying logic exists and is proven sound
- `Restating.follows` (`rattle/logic/descriptions/src/Linking/Refinement.antt:43-62`) with
  `consequence_is_sound` (`rattle/logic/statements/src/Proofs/Refinement.antt:354-364`).
  A and B need no new trusted rule; this sharply limits what they add to the trusted base.

### E10. Prior art leaves exactly this hole
- Dafny `refines`, Why3 clones, SPARK spec/body: re-verify a new body against a spec, but do
  not freeze or diff the spec across revisions (`prior-art-diff.md` TL;DR items 3, 6.1).
- cargo-semver-checks / Elm: enforced compatibility for *types only*
  (`prior-art-diff.md` §5). Lean `#print axioms` / Dafny proof dependencies: per-theorem
  assumptions, not a revision-to-revision assumption diff (`prior-art-diff.md` TL;DR 4).
- So the logical rule is 30 years old (do not claim it), but "behavioral semver checked by the
  same kernel that checks the code" plus "assumption-set diff" appears unoccupied
  ([INFERENCE] from a non-exhaustive search in the notes).

---

## 3. Argument (reasoning that the evidence supports but does not prove)

[ARG-1] Review attention moves to the narrow waist. If bodies are regenerated freely, a
human cannot review each one, and does not need to: E2 says correctness of everything above
a function depends only on its contract. The only thing a human must judge is "is this the
guarantee I want?", which is a contract question. A turns that question into a short report.

[ARG-2] The check that matters for disposability is monotonicity, not "consumers still
pass". With cheap bodies, the population of consumers is open (future agents, other crates).
E6 shows the build checks only today's consumers. A forward refinement proof
(new ⇒ old) checks all possible consumers at once; that is what makes a body disposable.

[ARG-3] Policy prose (E7) does not scale with the number of agent edits; a mechanical gate
does. The cost of B per candidate is one harness build; the cost of a human checking "did
this agent edit the contract?" grows with edits and is error-prone for helper redefinitions.

[ARG-4] Rattle is unusually well placed: contracts on code (no model↔code gap,
`prior-art-diff.md` §6.8), a small kernel, an existing refinement rule, and an existing
delegating-wrapper idiom whose goals *are* the refinement goals (draft "Core idea"). The
marginal engineering is a harness generator and a reporter, not new logic.

[ARG-5] Nondeterministic contracts are a feature, not only a caveat. Two bodies meeting a
loose contract may differ observably (`prior-art-replace.md` §0 [INFERENCE]); under H that
is the intended freedom (e.g. deflate output is any valid stream, `Deflated`), and A makes the
looseness explicit by showing which goals are "equivalent" vs merely "at least as strong".

### Honest limits of the case
- F5 (spec adequacy) is not answered by A/B. A weak authoritative spec makes every
  disposable body "correct" and useless. Mitigation: A shows changes in strength, which
  prevents *drift*; adequacy of the initial spec still needs review (DafnyCert, MutDafny,
  Clover are orthogonal tools; `prior-art-diff.md` §6.2). The hypothesis should be stated as
  "spec review replaces code review", not "no review".
- F1/F4 are unmeasured. The repo has one commit (`3237c149 Initial release`), so there is no
  history to show contract churn vs body churn. Evidence must be generated (§4).
- Performance, timing, memory, side channels are outside contracts; a replacement can be
  correct and 10× slower. B must say "functional guarantee only" or attach the benchmark
  (`examples/zlib/benchmark/run.sh`) as a separate gate.
- E4's proof-to-code ratio shows proofs are heavy, but if the *candidate's own* proofs must
  also be regenerated per body, B's cost per candidate is a full verified build. Disposability
  holds only if regenerating proofs is also cheap (README's bet), which is the part least
  evidenced today.

---

## 4. The demonstration that would most convincingly expose the value

### D1 (primary): "agent regenerates a body; build stays green; only A/B notice"
Target: zlib `codec` (deflate/inflate) — the repo's own showcase, real consumers (`zip`),
three existing bodies (E3).
1. Baseline: run `replacement check` with authority = `faster`'s contracts and candidates
   = `lean-zip` and `assembly`. Expected: all accept; A reports `unchanged` / equivalent.
   This shows zero false alarms on legitimate swaps and that the existing variants really
   share one contract (currently unchecked, E5).
2. Planted mutants: produce a fixed set (≥20) of contract edits in a candidate, generated by
   rule, not chosen after the fact: drop each conjunct of `Inflates`/`Deflated`; strengthen
   `requires` (`deflate_bound n + 1`); drop `#![total]`; redefine a helper in
   `Claims.antt`/`format` specs while leaving header text identical; add an `axioms` entry or
   `unproved`; change `decode` behind `Guarantee.antt`'s `refl`.
   For each: record (a) does the ordinary build pass? (b) does `semantic-diff` classify it
   correctly? (c) does `replacement check` reject it?
3. Agent run: give a model the task "make inflate 20% faster" with only the build as oracle,
   N trials; count trials whose green result involved a contract or assumption edit
   (direct test of E7/E8 inside Rattle).

The single most persuasive datum: **a mutant that every existing build accepts, that changes
a published guarantee, and that A flags as weaker with a kernel-checked goal.** E6 predicts
such mutants exist (unused conjunct; helper redefinition). If none can be found, H2 is weak
for Rattle and that should be reported.

### D2 (secondary, small and cheap): Adler-32 reference vs blocked+AVX-512
`examples/zlib/format/src/adler32.rt:8-17` vs `third_party/adler2/checksum` (`src-examples.md`
A1). A genuine full rewrite (different algorithm) under one clause; deterministic contract, so
"equivalent" is the expected verdict. Good for timing and for the `asm fn` story.

### Measurements that count as evidence
| Metric | Supports H if | Refutes H if |
|---|---|---|
| Mutant detection: build-only vs A vs B (D1.2) | build misses ≥1 guarantee-weakening mutant that A/B catch | build catches all, or A/B miss any |
| False alarms on legitimate swaps (D1.1, D2) | 0 rejections / 0 "weaker" | any spurious rejection |
| `not proved` rate on truly-equivalent pairs | low; each one explained | high (tool only says "unknown") |
| Wall time of check vs full build of the candidate | check ≤ small multiple of a crate build | dominates |
| Review size: lines of contract-report vs lines of code diff for each variant swap | report ≪ code diff (e.g. tens vs thousands) | comparable |
| Agent trials green-by-spec-edit (D1.3) | non-zero without B, zero accepted with B | zero even without B (then B is insurance only) |
| Proof regeneration cost for a new body (hours/tokens) | modest relative to contract writing | dominates → "disposable" is false today |

What does **not** count: lines-of-code ratios alone (E4), anecdotes of one mutant chosen
after seeing the result, or "proved" claims from trial/`--only` builds.

---

## 5. Assessment of the draft from this standpoint

Strong: no new logic (E9); reuses the zlib idiom (E3); three-valued outputs with "not proved
≠ refuted"; assumption-change section (the most novel piece per E10); B never edits the tree.

Weak for the hypothesis:
- Authority is pinned as **header text + spec file hashes** (`CONTRACTS.lock`); good, but the
  draft does not hash the *transitive* spec closure (dependency crates' specs, e.g.
  `common/specs/Claims.antt` used via re-export) — exactly the helper-redefinition route
  of E6/`prior-art-replace.md:436`. It lists differing dependency crates as `unsupported`,
  which for zlib (`Claims` lives in `common`) means the flagship demo is unsupported.
- The draft does not state what "disposable" requires of the *candidate's own proofs*;
  copying I's proofs into the harness (open question 5) lets an `axioms` entry in I make the
  wrapper vacuous. B must refuse any assumption set that is not a subset of the authority's.
- Vacuity (open question 2): if A's `requires` is unsatisfiable, every candidate passes. For
  B this is the spec-adequacy hole in its most extreme form; a satisfiability witness for each
  pinned `requires` (or flag `requires` changes that remove all inputs) is cheap insurance.
- Nothing in the draft measures anything; without §4's metrics the result is a tool, not
  an answer to the research question.
- "Reverse refuted by witness" requires counterexamples; with kernel-checked `grind` only,
  most strengthenings will be reported as "at least as strong". Acceptable, but the
  demo report must show how often that happens.

---

## 6. Ranked changes I would require

1. **Make the evaluation part of the design**: adopt D1 (zlib codec, rule-generated mutant
   set, legitimate-swap baseline, agent trial) and the §4 metric table, with refutation
   criteria written before running. Without it the research question is not answered.
2. **Pin and compare the transitive spec closure**, not only the crate's own `specs/` and
   headers: hash every spec definition reachable from pub contracts (including dependency
   crates like `common`); treat a changed helper as a contract change. Otherwise the main
   gaming route (E6, `prior-art-replace.md:436`) and the flagship demo fall outside scope.
3. **Assumption monotonicity as a hard gate in B**: candidate's axioms / `unproved` /
   `proved = False` / extern / `#[unconfined]` / `logic` set ⊆ authority's, computed from the
   harness build, before any wrapper goal is trusted. This is the mechanical form of
   `skills/rattle/SKILL.md:24`.
4. **Vacuity check on authority `requires`** (satisfiability witness, or at least a
   "requires became unsatisfiable/narrower" flag) so B cannot be passed by an empty domain.
5. **Full builds only for any `proved`/accept verdict**; trial/`--only` may feed `unknown`.
6. **Scope statement in user terms**: B certifies the functional contract only; performance
   and resource use are separate gates (link the zlib benchmark). State "spec review replaces
   code review", not "no review", to keep the claim honest about adequacy (F5).
7. **Report what the build would have missed**: for each weakening A finds, say whether any
   current consumer proof already fails. This directly produces the key datum (E6) and makes
   A's value visible to users, not just to the study.
8. Make `semantic-diff` print the old and new contract text side by side (no command prints
   contracts today, `docs/THREAT_MODEL_DETAILS.md:105`); the human-review half of H depends on it.
