# Source investigation: contracts in Rattle, and what a "follows" check can build on

Consolidated from `research/notes/src-frontend-cli.md`, `src-logic-contracts.md`, `src-antt.md`, `src-examples.md`
and the five `review-*.md` notes. The design chosen from this is `research/DESIGN_DECISIONS.md`.

Conventions:
- Paths are relative to `/home/gabriel/rattle`. Prefixes: `L/` = `rattle/logic/`, `C/` = `rattle/compiler/`,
  `D/` = `rattle/docs/`.
- `[INFERENCE]` = not checked line by line in source. `[✓]` = checked again against source for this document
  (16 citations; see §12).

## 1. Commit and scope

- Upstream commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56` ("Initial release"). The worktree differs only by the
  untracked `research/` folder.
- Nothing was built or run: no bazel, cargo or antt binary was used. Claims about failures come from the repo's
  negative tests (`rattle/tests/programs/variants.sh`) or are marked `[INFERENCE]`.
- Question: how a contract goes from `.rt` source to AnTT, what it means in the logic, and where a tool can check
  "contract A follows from implementation I's contract" (capability A, semantic diff) and accept a replacement
  implementation against a fixed authority (capability B).

## 2. Architecture map

| Folder / crate | Role for this work |
|---|---|
| `C/syntax` | Parser and view. `syntax::Function` (`view/items.rt:316-326`) keeps `clauses: List<Clause>`. A `Clause` is `{keyword, has_star, name, text: Term}` (`view/signatures.rt:177-185`), and `Term` is raw braced AnTT text (`view.rt:646-697`). Also `compare::is_same_program` (`view/compare.rt:29`). |
| `C/resolve` | Names, attribute checks (`attributes.rt:91-113,141-143`), `.rti` `Interface` (`interface.rt:36-60`). An interface has no clauses (`C/proving/descriptions/src/claims.rt:118`). |
| typeck / elaborate / lower / borrowck | Bodies and types only. Clauses never pass through them. |
| `C/proving/statements` | Reads clause text from syntax (`Written.syntax`, `src/stating.rt:689-700`), builds `Summary` (`src/summary.rt:80-128`) and the `f-*` AnTT definitions (`src/functions.rt:58-170`). Its `README.md` is the authority on what each word means. |
| `C/proving/descriptions` | Trusted `Rattle.C.descriptions`: each header in AnTT "much as its source has it"; claims `Contract-<id>` check the contracts against them (`src/modules.rt:28-48`, `src/claims.rt:92-115`). |
| `C/proving/goals`, `proof-terms`, `prover` | Goal statements (`needs.f-…-goal`), the default tactic's proof terms, `Prover::check_contracts` (`prover/src/contracts.rt:107-250`), fingerprints and `StaleContracts` (`contracts.rt:404-425,636-644`; `contracts/unchecked.rt:64`). |
| `C/antt`, `C/antt-facade` | Host-side AnTT modules; `Module::fingerprint` = "SHA-256 of all but its locations, and of the imports that serve it" (`C/antt/src/module.rt:245-252`). The facade wraps the kernel (Rust). |
| `C/cli` (`rattle` binary) | Steps `interface`, `contracts`, `theorem`, `typing`, `verdict`, `expand`, … (`C/cli/src/arguments.rt:10-48,154-174`; dispatch `C/cli/rattle/src/main.rt:96-121`). No step prints or compares contracts. |
| `L/specs`, `L/ownership`, `L/triples` | Program logic: `Spec`, `Run`, triples, `Row`, `Declared`, `Weakening.Implies`, `Fold`. |
| `L/descriptions` | Source-level vocabulary: `Written`/`Stated`/`Callable`/`clauses_at` (`src/Callable.antt`), `FunctionContract` (`src/Function.antt:199-205`), built-in weakenings `consequence`/`Restating` (`src/Linking/Refinement.antt`). |
| `L/statements` | Proofs about the above: `Follows`, `FollowsAt`, `restating`, `consequence_is_sound` (`src/Proofs/Refinement.antt`); link checks `ChecksFor`/`CrateChecks` (`src/Linking/Crates.antt:219-232`). |
| `L/assembly`, `L/foreign`, `L/guarantees` | `asm fn` `Implements` (`assembly/src/Body.antt:197-209`); foreign `Keeps`/`Promises` (`foreign/src/Verified.antt:44-59`); program `Claim` (`guarantees/src/Guarantee.antt:39-49`). |
| `antt/` | The AnTT checker (separate workspace). CLI commands `check print nf type fmt lsp info tokens report interface` (`antt/crates/antt-cli/src/lib.rs:198-239`); no conversion-check command. |
| `rattle/bazel` | `rules.bzl` (`rattle_library`, `rattle_binary`), `proofs.bzl` (`prove_crate`, `ProofInfo`), `dev.bzl` (`.dev` trial runs), `choice.bzl`. |
| `rattle/tools/format` | A `rattle_binary(proved = False)` over the compiler's parser: the pattern for a pure source-to-source tool (`rattle/tools/format/cli/BUILD.bazel`). |
| `rattle/tests/programs` | Example crates and the negative suite `variants.sh` (about 66 `proves`, 136 `fails`). |
| `rattle/examples` | zlib (three `codec` variants), exprc, ray_tracer, rounding, chunks. |
| `skills/rattle`, `skills/antt` | Agent-facing manuals; they state the anti-gaming rule as prose (`skills/rattle/SKILL.md:24`) `[✓]`. |

## 3. End-to-end trace: `max` in `rattle/tests/programs/separate/a`

Source (`rattle/tests/programs/separate/a/src/lib.rt`) `[✓]`:
```rattle
#[inline]
#[total]
pub fn max(x: u8, y: u8) -> u8
    ensures { result ≡ specs.larger x y }
{ if x < y { y } else { x } }
```
Spec (`a/specs/Lib.antt`) `[✓]`: `abbrev pub larger : ℕ → ℕ → ℕ; larger x y = cond (ltb x y) y x`.
`a/BUILD.bazel` is `rattle_library(name = "a")`; the crate name is the target name (`rattle/bazel/proofs.bzl:63-65`).

| Step | What happens | Generated names |
|---|---|---|
| 1. Parse | `Clause{keyword=ensures, name=None, text="result ≡ specs.larger x y"}`; attributes `#[inline] #[total]` | — |
| 2. Summarize | `summarize_clauses` (`C/proving/statements/src/functions/summarizing.rt:51-118`): `is_exported`, `is_marked_total`, `never_panics`, `has_ensures`, `written=[ensures]`, one `Wording` | `Summary` (serialized into `.contracts`) |
| 3. State (contracts step) | `state_function` → `define_clauses`; each clause becomes `Term::Snippet` with its source `Location` (`stating.rt:754-794`). Library `Rattle.a.contracts` because `max` is `pub` (`summary.rt:354-360`) | `max-Ghosts = Trivial`; `max-requires = λ these-ghosts this-call x y. Trivial`; `max-ensures-as-written = λ … result. ⟨snippet⟩` (u8 is ℕ in clauses); `max-ensures = Raised (…)`; `max-total_if`, `max-panics_only_if` (from `#[total]`: ⊤ and ⊥); `max-allows`; `max-Generics`; `max-contract : FunctionContract` |
| 4. Describe | `Rattle.a.descriptions.max`; antt checks claim `Contract-<id>` | — |
| 5. Artifact | `bazel-bin/…/separate/a/a.contracts` + `.contracts.below`, `.contracts.layouts`, `.contracts.records` (`rattle/bazel/proofs.bzl:240-248`) `[✓]` | binary only, see §5 |
| 6. Theorem (given its own `a.contracts`) | one goal, `returns`; facts include `known.if-x-y.branch` | `Rattle.a.crate.needs`: `max-needs`, `max-returns-goal`, `max-at-returns`; `Rattle.a.crate.goals`: `goals.max` |
| 7. Answer | `a/proofs/Lib.antt` `[✓]`: `pub max {𝓁} : needs.max-needs {𝓁}`, `max = record { returns = λ known. elim known.if-x-y.branch [ inl way ↦ grind_qf \| inr way ↦ grind_qf ] }` | matched by name |
| 8. Downstream | `b` calls `a::max(count, 1)`; reads `a.rti` and `a.contracts`, never a's source. b's proof uses the fact `ready.max.ensures.value` (`b/proofs/Lib.antt:51`) `[✓]` | `CALLEE.ensures.value` = first unnamed `ensures` |

- Exact binder layout of `max-*` is from `functions.rt:452-469,579-620` and is not printed by anything
  `[INFERENCE]`. Order: generic slots, `these-ghosts`, `this-call`, parameters by name, `result`.
- Naming: path joined with `-` (`m::f` → `m-f`, `impl-Tally-new`), parts appended (`max-ensures`)
  (`C/proving/derivation/README.md` "Answers", lines 59-76).
- Incrementality: `separate/{study.sh,edits.sh}` record which actions rerun per edit; `rattle/bazel/proofs.bzl:4-9`:
  "Only contracts pass from crate to crate."

## 4. What a contract means in the logic

### 4.1 Spec, run, row, triple
- `Spec Out = Run Out → Type (𝓁+2)`: any predicate on a run (`L/specs/src/Spec.antt:44-53`). A `Run` is the body's
  tree with calls open, plus entry/exit ownership and the thread.
- Callers use only rows (triples) read off a spec: `Row {Ghost; claim; parameters; result; pre; post}`
  (`L/ownership/src/Formula.antt:137-144`). Call rule: "A call may use any row that is declared for the callee. No
  proof sees the callee's tree" (`L/specs/src/Contract.antt:61-71`).
- `contract_of` conjoins the signature's ownership frame to the clauses (`L/specs/src/Forms/Header.antt:141-148`), so
  type definitions are part of the meaning.
- Source level: `Written` (clauses over `T.Value`) → `Stated` (over raw `Model`) via `T.decode this.ends`
  (`L/descriptions/src/Callable.antt:42-111`). `clauses_at it wanted floor` `[✓]` (`Callable.antt:142-157`) is the
  precondition a caller shows:
  `it.Requires × (wanted.is_total → it.IsTotal) × AreCovered (it.Allows) wanted.may × AllOutlive it.outlives`.
- `FunctionContract {id; is_confined; Generics; at_generics}` `[✓]` (`L/descriptions/src/Function.antt:199-205`).
  `Generics` is a fresh declared record per crate: "two declared records are never the same type"
  (`C/proving/statements/src/functions.rt:520`) `[✓]`.

### 4.2 Desugaring (`C/proving/statements/README.md:115-127`) `[✓]`

| Written | Means |
|---|---|
| nothing | `partial any_effects ⊤ run ⊤` |
| `requires {P}`, `ensures {Q}` | `partial any_effects P run Q` |
| + `panics_only_if {K}` | `partial (panics_only_if K) P run Q` |
| + `total_if {T}` | `total_if T (panics_only_if K) P run Q` |
| `#[never_panics]` | K = "some bound's method may panic" (⊥ with no bounds) |
| `#[total]` | that, and T = "every bound's method ends" (⊤ with no bounds) |
| `ghost x: {X}` | `(x : X) → …` around the whole spec |
| `requires*`/`ensures*` | the same triples of `owning A B run` |
| `requires io`, `always io`, `ensures io` | starred clauses owning the syscall log |

Not a spec: `#[unconfined]` is part of the signature (`permissions_if`, `Function.antt:207-209`). Crate
`#![total]`/`#![never_panics]` are defaults that `#[partial]` cancels. `specs/Allows.antt` limits many functions at
once. Named clauses are record fields; the first unnamed one is `value`.

### 4.3 The existing "follows" machinery
- `Restating` `[✓]` (`L/descriptions/src/Linking/Refinement.antt:43-62`):
  `follows : ∀ g m π. Requires g m π → (strong (which g) (pick g)).Requires m π × (∀ r. Ens_strong m r π → Ensures g m r π)`.
  Comment at `:50`: "The weaker contract has the same starred clauses." `weak_contract` reuses the strong
  `needs` (`:78`).
- `Follows` `[✓]` (`L/statements/src/Proofs/Refinement.antt:74-78`): `requires`, `ensures`,
  `is_total : type.IsTotal → code.IsTotal`, `allowed : DoesNoMore code.Allows type.Allows`. `FollowsAt` at `:169-171`.
- `Consequence = Restating ⊎ Descent ⊎ Supposition` (`Linking/Refinement.antt:131-132`); every program lists
  `consequence` as a weakening (`L/descriptions/src/Linking/Builtins.antt:64,72`) `[✓]`.
- `consequence_is_sound : IsSound consequence` `[✓]` (`L/statements/src/Proofs/Refinement.antt:354-364`).
- General criterion: `Weakening.Implies` `[✓]` (`L/specs/src/Weakening.antt:52-56`), "only ghost steps", used by
  `Declared.by_weakening` `[✓]` (`L/ownership/src/Stored/Setting.antt:151-154`).
- Today `Follows` is used for coercions (fn pointers `L/checker/src/Meaning/Pointers.antt:640-700`, `dyn` hiding,
  generic `promising_less`), not across revisions.

### 4.4 The link is by `refl`
`ChecksFor`/`CrateChecks` `[✓]` (`L/statements/src/Linking/Crates.antt:219-232`): "every use and export is found …
`refl` proves it". A caller's goal names the callee's exact `FunctionContract`. A stronger new contract therefore
does not relink an old caller proof through `consequence`; callers are re-proved against the new term
`[INFERENCE: caller proofs are parametric in IsOffered, L/descriptions/src/Use.antt:118-121, so a bridge is possible
in principle but does not exist]`.

### 4.5 What "follows" covers and what it does not
- Quantifies over raw models, not decoded values: no type invariants or ranges unless a clause states them
  (`D/THREAT_MODEL_DETAILS.md`, "Contracts that mislead").
- `x.new` (last value of a `&mut`) is one universally bound `π` shared by pre and post; a precondition can cite it
  and become empty.
- Not covered by `Restating`: starred/IO clause changes, account-binding (`Changing`) triples, `needs`,
  permissions, bounds. These need `Weakening.Implies`.
- Not monotone: `AlwaysReturns` and limit theorems read every declared row (`L/contracts/src/Returning.antt:66-69`;
  `rattle/logic/README.md:141,167`).
- Slack in every contract: stack overflow, heap exhaustion unless a limit bans it, `table_overflow`,
  `type_overflow` (`rattle/logic/README.md:128-130`).

## 5. Build/CLI artifacts and the dev loop

| File `bazel-bin/PKG/NAME.*` | Step | Content |
|---|---|---|
| `.rti` | `interface` | names, items, macros; no clauses, no positions |
| `.contracts` | `contracts` | header `rattle <SOURCE_HASH> proof`, logic stamp (plain-text library hashes and `axiom:` lines), encoded `(Inputs, prover::Contracts)` + checksum, then a binary antt `Interface` tail (`C/cli/rattle/src/proofs.rt:743-831`) |
| `.contracts.below` / `.layouts` / `.records` | beside it | passed-on parts; layouts with private fields; what antt read |
| `.theorem`, `.typing`, `.verdict`, `.verdict.axioms` | later steps | theorem, typed theorem, executable, accepted axioms |
| `*.cache/` | each prover step | antt cache (trusted) |

- No generated AnTT module is written as text. "No command prints what a clause resolves to"
  (`D/THREAT_MODEL_DETAILS.md:105`) `[✓]`. `.contracts` decoding requires parsing the MIR `Unit` first, and the
  header ties a file to one compiler build (`C/cli/src/header.rt:48-62`).
- Library wiring: `contracts` → `theorem` (given its own `.contracts`) → `typing`. Bazel always passes
  `--untracked` (`proofs.bzl:218-219`), so `Inputs` checks are off in builds.
- Dev loop: `bazel run //PKG:NAME.dev [-- --only PREFIX]` runs `theorem --trial --untracked` with a persistent cache,
  prints open goals and skeletons; "no build reads what it writes" and it gives no verdict (`rattle/bazel/dev.bzl:1-6`).
  Only `bazel build` counts (`skills/rattle/SKILL.md:20`) `[✓]`.
- Diagnostics: `TacticFailed`/`Unanswered` carry goal names; `Unsupported` includes antt step/memory exhaustion,
  detected by string match (`C/proving/prover/src/generated.rt:709-723`). `grind_qf`/`omega` print values that
  break a goal; `grind` stopping at its limit "says nothing of the goal". No JSON output exists anywhere.
- The `rattle` binary is the compiler, built by a multi-hour bootstrap; a new CLI step is cheap to write, expensive
  to land.

## 6. Trusted computing base relevant to this work

- Trusted by the project (`D/THREAT_MODEL_DETAILS.md`, "What is trusted"): how the compiler reads a contract
  (`statements` + `descriptions`), MIR semantics, theorem statements, the logic text (the compiler refuses other
  logic text), the AnTT kernel and its cache.
- Escape hatches a candidate could use: `axioms = [...]` (`D/REFERENCE.md:383-395`; listed in `.verdict.axioms`),
  `unproved` modules, `proved = False`, `extern`/foreign functions ("each foreign function's contract becomes an
  axiom", `D/THREAT_MODEL.md:45`), `#[unconfined]`, `processor` (verdict holds only there), `-by_hand` answers.
- A follows-tool built per DESIGN_DECISIONS D8 adds no trusted code: the generator only writes source; a wrong
  generator asks a wrong question but cannot forge a proof. The question it asks (verbatim headers, environment
  comparison) becomes part of what a reader must trust.

## 7. Existing capabilities related to comparing / replacing contracts

| Capability | Evidence | What it gives | Gap |
|---|---|---|---|
| zlib variants: wrapper with A's header, body delegating to an implementation | `rattle/examples/zlib/variants/{faster,assembly,lean_zip}/src/lib.rt:13-21`; proofs byte-identical, `variants/faster/proofs/Lib.antt:8-15` `[✓]` (`known.requires`; `rw known.end-out known.deflate.ensures.value`) | The compiler's call rule states "A's header follows from callee's contract"; three one-line answers | Headers copied by hand to 7 places; only the `select`ed variant is built (`examples/zlib/BUILD.bazel:8-36`); no CI loop over variants |
| `asm fn` `Implements` | `L/assembly/src/Body.antt:197-209` `[✓]`: "The contract allows just one answer… the code gives it" (`is_only`) | Two implementations, one contract, checked | Only for deterministic contracts; only assembly |
| `Guarantee.antt` pins | `rattle/tests/programs/allowing/frugal/proofs/Guarantee.antt`; `its_claim : main-guarantee ≡ λ_. record{…} := refl`; recommended in `D/THREAT_MODEL_DETAILS.md:107` | Detects any change to `main`'s claim | Only `main`; equality, not direction; named constants on both sides are not unfolded [INFERENCE] |
| `StaleContracts` | `C/proving/prover/src/contracts/unchecked.rt:64`; message `C/cli/rattle/src/sources.rt:187-189` `[✓]`; specs-or-own-contracts exclusivity `proofs.rt:345-356` `[✓]` | Theorem against a frozen own `.contracts`: fingerprints of `values`, `contracts`, `descriptions` must match | All-or-nothing, says nothing of what changed; same compiler build only; body-derived parts trip it |
| Traits as frozen spec | "A method's clauses are its trait's" `C/proving/statements/README.md:195` `[✓]`; error `src/error.rt:201` `[✓]` | Every impl is checked against the trait's `requires`/`ensures` | Impl picks ghost members (`orders/sorted/src/lib.rt:12-26`: `key_of = λ _. 0`), termination, panics, `#[unconfined]` |
| Hidden `impl Trait` | `tests/programs/impl_trait/cards/src/lib.rt:45-49`; `variants.sh:1148-1158` | Swap the hidden type, callers unchanged | Hidden type is body-derived contract |
| `spec defaults { proof }`, `more_specs` | `C/proving/statements/src/functions/guarantees.rt:425-450`; `L/statements/src/Linking/Crates.antt:91-94` | Hand-proved further specs of the same body | Same crate, same revision |
| Negative suite | `variants.sh:130-160` (`edit`/`proves`/`fails`) | Labelled equivalent/weaker edits (e.g. `:513-527`, `:192-196`, `:233-238`) | Ground truth, not a tool |

## 8. Missing capabilities

1. No command lists, prints or compares contracts; generated modules exist only in memory or as binary interfaces.
2. No cross-revision relation: two revisions' `f-contract` terms have distinct `Generics` and type constants.
3. No check that variants' headers agree; consumers check only the conjuncts they use (`variants.sh:520` analogue).
4. No diff of the spec closure: `specs/` helpers, `types.CONST` values, trait ghost members, `Allows.antt`
   (`D/THREAT_MODEL_DETAILS.md:123`: editing a constant "changes each claim that cites it, with no edit to a contract").
5. No trust-surface diff of `BUILD.bazel` attributes, `extern` blocks, `#[unconfined]`.
6. No vacuity check (an unsatisfiable `requires` proves anything, `D/THREAT_MODEL_DETAILS.md:93-99`).
7. No structured (JSON) output; no witness reporting beyond tactic text.

## 9. Extension points

| Hook | Cost | Use |
|---|---|---|
| Harness crate with A's headers over I's code (zlib idiom) | no compiler change | chosen: DESIGN_DECISIONS D1-D2 |
| `rattle_binary(proved = False)` over `//compiler/syntax` (as `tools/format`) | small | generator of the restated module (D8) |
| Diff crate importing `Rattle.old.contracts`/`Rattle.new.contracts` and stating `Follows` | no compiler change, blocked on nominal types for generics/local types | rejected (D1) |
| `theorem --contracts <frozen own .contracts>` | no compiler change | equality-only authority; not chosen |
| New CLI step modelled on `expand` (`C/cli/rattle/src/expand.rt`) | bootstrap | printing contracts; out of scope |
| Link bridge accepting a `Restating`-refined offer in `ChecksFor` | logic change; against "every side condition of the link is proved by `refl`" (`L/statements/README.md:3`) | out of scope |
| AnTT `antt report` / `nf` on generated files | standalone | witnesses and definitional-equality tests (`src-antt.md` §1.3, §3.4) |

## 10. Important limitations

- The wrapper check is relative to typed direct calls: goals carry range/invariant facts, so it is strictly weaker
  than `Follows` over raw models (`review-SoundnessAdversary.md` §1). It does not cover use as a fn pointer, `dyn` or
  `Unconditional` by-name closure, where `Follows` itself is the goal.
- A restated module inside I's crate reads A's header in I's environment (I's constants, marks, `Allows.antt`,
  traits, dependencies); D3 compares those and refuses on difference.
- "Equivalent" ≠ drop-in: caller rules read contract form (`Unconditional` refuses any `requires`; total fn pointers
  need no `total_if`), and the link is `refl` (`review-SoundnessAdversary.md` S3).
- Body-derived contract parts: thread locals alive (`C/proving/statements/README.md:477`), returned `impl Trait`
  (`:295`), derived drop marks, `const fn` values, ranks/cycles.
- Tactic incompleteness: most failures will be "not shown"; witnesses from `grind_qf`/`omega` are over atoms with
  opaque calls free, so they can be spurious (`review-SoundnessAdversary.md` S6).
- Version lock: generated names, binder layouts, file formats are provisional and tied to one compiler build.
- Cost: real examples are large (zlib ≈ 20k `.antt` lines); first build of logic + std ≈ 5 min on 12 cores
  (`rattle/README.md:38`).

## 11. Recommended implementation boundaries

See `research/DESIGN_DECISIONS.md`. In short:
- Mechanism: restate A's headers verbatim over I's code; the unchanged compiler states and checks the goals (D1).
- Harness: copy of I's package + one `restated` module (D2); environment differences refuse (D3).
- Only a full `bazel build` counts as shown; no `.dev`/`--trial`/`--only` (D4).
- Report per direction and goal kind; words derived mechanically; never "equivalent" (D5); vacuity canaries (D6).
- Authority = a git revision or another crate, no lock file; acceptance requires no added trust surface (D7).
- Package: `rattle/tools/follows/` + `follows.sh`; no change to `compiler/`, `logic/`, `bazel/` (D8).

## 12. Citation spot-check (this document)

Re-read against source on 2026-12-18; all matched: `Restating` `Linking/Refinement.antt:43-62`; `Follows`
`Proofs/Refinement.antt:74-78`; `consequence_is_sound` `:354-364`; `ChecksFor` `Linking/Crates.antt:219-232`;
desugaring `statements/README.md:115-127`; `FunctionContract` `Function.antt:199-205`; `Builtins.antt:64,72`;
`StaleContracts` `sources.rt:187-189`, `unchecked.rt:64`; trait rule `README.md:195`, `error.rt:201`; `Implements`
`Body.antt:197-209`; `functions.rt:520`; `proofs.rt:345-356`; `THREAT_MODEL_DETAILS.md:105`; `clauses_at`
`Callable.antt:142-157`; `Implies` `Weakening.antt:52-56`; `by_weakening` `Setting.antt:151-154`; zlib
`variants/faster/proofs/Lib.antt:8-15`; `separate/a` source, spec and proof; `b/proofs/Lib.antt:51`;
`proofs.bzl:240-248`; `SKILL.md:19-24`.
Corrections: `Module::fingerprint` doc comment is at `module.rt:245` (notes said 246-254 / 245-253); the
`tools/format` binary also depends on `//compiler/base` and `//library/std`, not only `//compiler/syntax`.
