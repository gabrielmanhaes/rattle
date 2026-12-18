# Design draft (pre-review) — contract refinement checking for Rattle

Status: draft for adversarial review, written before the compiler is built (bootstrap running).
Evidence: research/notes/src-*.md (source investigation), research/notes/prior-art-*.md.

## What Rattle already has (evidence in notes)
- A function's contract = one spec (predicate on its run); requires/ensures/marks desugar to a `partial`/`total_if` triple
  (`rattle/compiler/proving/statements/README.md` "The spec that each word means").
- Callers see only callee contracts, never bodies (`rattle/logic/README.md` big ideas).
- The logic already contains the classical consequence/refinement rule: `Restating.follows`
  (`rattle/logic/descriptions/src/Linking/Refinement.antt:43-62`) proved sound (`consequence_is_sound`,
  `rattle/logic/statements/src/Proofs/Refinement.antt:354-364`); clause-level `Follows` = requires (old→new),
  ensures (old-req ∧ new-ens → old-ens), totality (old→new), allowed effects (new ⊆ old).
- But: the link matches callee contracts by `refl` (`logic/statements/src/Linking/Crates.antt:219-232`), and no
  user-facing command states or checks "contract C_new refines C_old". No command prints contracts
  (`docs/THREAT_MODEL_DETAILS.md:105`).
- Multiple implementations of one spec exist by hand: zlib's three variants copy the contract headers into 7 files;
  nothing compares them; only consumers' proofs of the *selected* variant check them; a weakened conjunct that no
  consumer uses passes every build (research/notes/src-examples.md).
- The idiom zlib uses for a variant is a *delegating wrapper*: a function that states the authoritative contract and
  whose body calls the implementation (`examples/zlib/variants/*/src/lib.rt`). Its proof obligations are exactly the
  refinement obligations: the call's `requires` goal (authority-requires ⇒ implementation-requires, plus totality
  and effect side conditions) and the `returns` goal (authority-requires ∧ implementation-ensures ⇒ authority-ensures).

## Core idea
Mechanize the zlib idiom. To ask "can implementation side I replace the authority contracts A for every caller?",
generate a scratch Rattle crate (a *refinement harness*):
- a copy of I's crate (src, specs, proofs, lemmas, BUILD attrs) — so all crate-local types/models are I's, shared;
- A's `specs/` tree relocated into the harness as `specs/<relocated>/…` (imports rewritten), so A's helper definitions
  coexist with I's even when names collide (dependency-sensitive comparison: an unchanged clause text citing a changed
  helper is compared under each side's own definition);
- one new module whose functions copy A's headers *verbatim* (attributes, generics, params, clauses; only
  `specs.` → `specs.<relocated>.` and ghost-import paths rewritten) and whose bodies call I's function of the same path.
The compiler then generates the refinement obligations with its own call rule (no new logic, no new trusted rule),
AnTT checks the default tactic's (or a supplied lemma's) answers, and the tool reads per-goal results.
Both directions (I=head,A=base: "head can replace base"; I=base,A=head: "base can replace head") give
equivalence / strengthening / weakening classifications per goal kind (requires vs ensures vs termination/effects).

Soundness argument (to be stated in ASSURANCE_MODEL.md): if the harness wrapper `w` (contract A, body `I::f(args)`)
proves, then any caller proof that relies on A remains valid when `f` is replaced by `w`, which behaves as `I::f`
(one more stack frame; stack overflow is allowed by every contract anyway). The proof is checked by the same
compiler + AnTT that check ordinary Rattle code; the harness source is saved so anyone can rebuild it.

## Capability A: semantic diff (`semantic-diff BASE HEAD [--crate //pkg:name] [--json]`)
Per function present in base (pub first; private optional):
1. Syntactic fast path: header text identical AND spec tree, types/constants, crate marks, Allows.antt, BUILD trust
   attributes and all dependency crates identical → `unchanged (identical inputs)`; no proof claimed beyond "the
   compiler is deterministic". Body-inferred contract parts (thread locals alive, `impl Trait` return, constants)
   are checked separately → if any could differ, `unknown`.
2. Otherwise forward harness (I=head, A=base) and reverse harness (I=base, A=head).
   Per goal: `proved` (AnTT-checked), `not proved` (tactic gave up — NOT a refutation), `limit` (step/memory limit),
   `counterexample` (only from kernel-checked `grind` values, labeled as a logical witness over raw models, not an
   execution), `error` (harness didn't compile: e.g. unconfined/total mismatch → mapped to a named classification
   when the diagnostic is recognized, else `unsupported`).
3. Classification lattice per function (requires / ensures / termination+panics / effects separately):
   equivalent (both directions proved) · stronger guarantee (forward proved, reverse refuted by witness) ·
   at-least-as-strong (forward proved, reverse unknown) · weaker/breaking (forward refuted by witness) ·
   possibly-breaking (forward not proved, no witness) · unsupported · removed/added/signature-changed.
4. Global context changes reported verbatim: axioms, `proved`, `unproved`, `logic`, extern/foreign declarations,
   `#[unconfined]`, crate marks, dependency changes → "changed assumptions" section.
Exit codes: 0 = every function compatible (forward proved or unchanged) and no assumption change; 1 = some
breaking/unknown; 2 = usage/tool error. JSON for CI/agents.

## Capability B: disposable implementations (`replacement check`)
- Authority: `CONTRACTS.lock` (per crate) pins a git revision + sha256 of each pub header and each spec file at that
  revision. Changing it is the explicit, reviewable path to change the spec ("authorize"); the semantic diff between
  old and new authority explains what changed.
- Check: build the forward harness with I = candidate (worktree, branch, or directory), A = authority revision, as a
  *full* verified build (candidate's own proofs + wrapper goals). Accept only if: harness builds with a verdict-grade
  check (no trial mode), every wrapper goal proved, no new axioms / extern / unproved / proved=False / unconfined /
  logic changes vs the authority revision, signature unchanged. Otherwise reject with the semantic report.
- Never touches the developer's tree; dry-run is the default. Adoption = normal git merge of the candidate.

## Explicit non-goals / unsupported (reported as `unsupported`, never `safe`)
Trait methods' contracts (they come from the trait), changed type definitions/models (data refinement), starred / IO
clauses beyond what the compiler's call rule proves automatically, generic functions whose bounds changed, `spec`
clauses with several triples, macros generating functions, dependency crates that differ between revisions.

## Open questions for review
1. Is the wrapper/call-rule reduction actually equivalent to `Restating`/`Follows`, or strictly weaker/stronger?
   (Wrapper goals may use type range facts; Restating quantifies over raw models.)
2. Can a wrapper's proof be vacuous (e.g. A's requires unsatisfiable) — must we check satisfiability?
3. Body-dependent contract parts (thread locals alive for total calls; `impl Trait`) — can the wrapper hide a change?
4. Is `--only`/trial mode sound enough for a "proved" claim, or must every check be a full build?
5. Does copying I's proofs risk importing a false lemma/axiom (BUILD `axioms`) that makes wrapper goals vacuous?
