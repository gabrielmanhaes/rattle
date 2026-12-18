# Review (Phase III): strongest existing alternatives and the simplest implementation

Reviewer: AlternativesReview. Read-only review of `research/DESIGN_DRAFT.md`, checked against the repo at 3237c1496.
Paths are relative to `/home/gabriel/rattle/rattle` unless they start with `research/`. "[INFERENCE]" marks a claim I did
not check in source or by running something. Nothing was built.

## 0. Summary

1. **Most of capability B exists today as an idiom: the facade crate.** zlib's variants are crates whose pub headers
   *are* the authority and whose bodies delegate (`examples/zlib/variants/faster/src/lib.rt:13-24`). Callers see only
   the facade's contract, and the bridge proofs are three one-liners (`variants/faster/proofs/Lib.antt:8-15`). What
   is missing is narrow: one copy of the header instead of seven, a check of every `choice` value, a trust-surface
   check of the candidate, and an explanation when someone edits the facade's header. The draft's `CONTRACTS.lock` +
   harness rebuilds this idiom with more machinery and weaker coverage (see §2.3).
2. **For capability A, the draft picks the right reduction (wrapper + compiler call rule), but the single-crate
   harness both leaks and costs too much.** It leaks because the harness takes I's constants, crate marks and
   `Allows.antt` where it should take A's, so some breaking changes come out "compatible" (§2.3). It costs too much
   because each direction re-proves all of I, and `unproved` can't avoid that (`docs/REFERENCE.md:72`). A
   **client-crate harness** (a separate crate that depends on I) gives the same soundness for pub free functions and
   reads only I's `.contracts`.
3. **Stating `Follows` directly in AnTT over two renamed crates is the wrong primary design.** It needs no wrapper,
   but crate-local traits and types become *different* types in the two copies (`f-Generics` is always a fresh
   `Declared` record: `compiler/proving/statements/src/functions.rt:518-526`). So the repo's own ground-truth example
   `separate/a::best<T: Score>` can't even be stated. It also binds the tool to binder layouts that are undocumented
   and marked provisional. It is worth keeping only as a cross-check for non-generic, primitive-typed functions.
4. **A native step is not needed to land anything.** The one native feature with standalone value is
   `contracts-print`, which closes the gap stated at `docs/THREAT_MODEL_DETAILS.md:105`. A native *compare* is close
   to infeasible: the prover refuses two crates of one name (`compiler/cli/rattle/src/proofs.rt:231-273`, per
   `src-frontend-cli.md` §4.5), and module names are baked into elaborated archives.
5. **Recommended strategy: F (combination), mostly external.** In order: a facade convention for B, a client-crate
   harness generator for A, a single-crate harness only where it is needed, and a text diff of the trust surface.
   No compiler or logic change. Note that `README.md:3` says upstream is "Not maintained and not accepting
   contributions". "Maintainer-acceptable" below therefore means "fits the repo's conventions", for a fork.

---

## 1. What a competent developer can do today, with no new tool

| # | Mechanism | Manual steps | Establishes | Misses |
|---|---|---|---|---|
| a | **Client crate restating what it needs** (`docs/THREAT_MODEL_DETAILS.md:108`: "write a program that calls the function, with an `ensures` of your own, and get its verdict. That checks only the uses that you wrote.") | 1. Create a package and BUILD (`rattle_library` + `theorem_test`, `tests/defs.bzl:85-98`, or a binary + verdict). 2. Per function, write a wrapper: the header with the needed clauses and the body `lib::f(args)`. 3. Copy the needed spec helpers, or write them in logic-only names. 4. Answer the goals (skeletons from `.dev`). 5. Build. To compare two revisions, build once per checkout. | For one revision: lib's contract ⇒ the stated contract, through the compiler's own call rule. This is one direction of the draft's harness. | Totality and effects, unless the wrapper writes the marks or an `Allows` line. The other direction. Private items. Clauses that read private fields. It imports lib's helpers, so a helper redefinition goes unseen. |
| b | **`refl` pins / AnTT lemmas against generated parts.** A `Guarantee.antt`-style module (`tests/programs/allowing/frugal/proofs/Guarantee.antt`) does `from Rattle.lib.contracts use f-ensures …` and proves `f-ensures ≡ λ … .` *term* by `refl`. An implication lemma instead of `≡` gives refinement. | 1. Discover the binder layout of each part (undocumented and provisional; `src-frontend-cli.md` §6.1 "Exact signatures"). 2. Write a pin or lemma per part (`-requires`, `-ensures`, `-total_if`, `-panics_only_if`, `-allows`). 3. Add a private `mod` to a test crate's `proofs/Lib.antt`. 4. Build. | Definitional equality with an authority written in **logic names**. That catches helper and constant redefinitions, because `refl` unfolds them. With a lemma instead, a one-way implication. A single crate is involved, so `Generics` and trait identity cause no trouble. | Each part must be enumerated by hand, and a forgotten part goes unseen. A `≡` pin rejects any strengthening (a false alarm). It covers one revision, not a diff. It cites the same constant on both sides if the author uses lib's names (`src-examples.md` §1.3). Binder layouts break with compiler changes. |
| c | **zlib-style facade variants** | 6 steps (`src-examples.md` §5.1): new package named `codec`, copy the header text, bridge proofs, `choice`/`select` arms, processor, `--define`. | The facade contract follows from the implementation's contract, and callers are proved against the facade only. | Header equality across the variants (7 copies, nothing compares them). Unselected variants (`examples/zlib/BUILD.bazel:8-36`; only `benchmark/run.sh` loops). Edits to the facade header itself. BUILD trust attributes. |
| d | **Frozen own `.contracts` → `StaleContracts`** (`src-frontend-cli.md` §6.2; `proving/prover/src/contracts/unchecked.rt:34-72`) | 1. Archive `NAME.contracts`, `.below`, `.records`, the compiler binary and the checked logic. 2. Run `rattle theorem` by hand with ~15 flags (no Bazel rule exists). | The candidate's generated public modules are fingerprint-identical to the frozen ones (SHA-256 modulo locations), and its bodies prove against them. This is the only existing mechanism whose obligations come from frozen data rather than the candidate's source. | All-or-nothing: it rejects compatible strengthenings and respellings, and doesn't say which item changed (`unchecked.rt:59-65`). It works only with the same compiler build (`SOURCE_HASH`, `cli/src/header.rt:48-62`). Body-derived parts (constants, `impl Trait`, thread locals) can trip it spuriously. |
| e | **`CrateProofs.more_specs`** (`logic/statements/src/Linking/Crates.antt:91-94`) | None are possible. | — | Not user-reachable. The compiler fills `more_specs` with each function's non-first generated offers (`compiler/proving/prover/src/link/batches.rt:113-144`), and hard-wires `weakenings` to `nil` (`prover/src/link.rt:773`). Using it needs compiler work, and the link still matches uses by `refl` (`Crates.antt:219-232`; "Every side condition of the link is proved by `refl`", `logic/statements/README.md:3`). |
| f | **Traits as the authority for methods** | Put the clauses on a trait. Each impl takes them (`statements/src/error.rt:201`; `compiler/proving/statements/README.md:195`). | Each impl meets the trait's requires/ensures. Swapping impls needs no caller edit. | Impls can vary ghost members (vacuity: `orders/sorted/src/lib.rt:21` `λ _. 0`), termination, panics and `#[unconfined]`. |

**Best existing combination for B (zero new code): (c) + (b) + review.**
- Keep one facade crate (or a small family) whose pub headers are the spec.
- Make the implementation a dependency chosen by label or `select`.
- Pin the facade's generated parts in a downstream test crate with logic-only names, as in (b).

This already gives "spec durable, implementation disposable" for free functions. Callers never re-prove: the facade's
contract doesn't change, so its `.contracts` doesn't either [INFERENCE: dependents rerun only on changed
`.contracts` bytes, per `bazel/proofs.bzl:4-9` "Only contracts pass from crate to crate"].

What the combination lacks:
- **Detecting edits to the facade header.** Pins catch these, but only with a `≡` that also rejects strengthenings.
- **Explaining such an edit.** This needs A.
- **Checking every variant.**
- **Checking the candidate's trust surface.**

**Best existing option for A:** (a), run by hand once per revision. Its one-revision-at-a-time limit is exactly what
the harness generator would automate.

## 2. Direct `Follows` in AnTT vs the delegating-wrapper harness

### 2.1 Three concrete designs

- **D1: direct AnTT.** Build base and head as renamed crates `a_old` and `a_new`; only their **contracts** steps are
  needed. A third crate's `proofs/` states, per function and per part,
  `old-requires → new-requires` and `old-requires × new-ensures → old-ensures`, plus `total_if`/`allows`.
  The ideal form builds a `Restating` (`logic/descriptions/src/Linking/Refinement.antt:43-62`) and applies
  `consequence_is_sound`.
- **D2: the draft's single-crate harness.** Copy I's crate, relocate A's specs into it, and add wrapper functions
  with A's headers. This is a full verified build.
- **D3: a client-crate harness** (my addition, the automated form of §1a). A new crate depends on I under I's real
  name and holds A's headers as wrappers, with types written as `i::T` and A's specs relocated into its own
  `specs/`. Only the wrappers are proved: a dependent's theorem reads its dependencies' `.contracts` only
  (`bazel/proofs.bzl:237,248-262`: `direct` contracts, no theorem input).

### 2.2 Comparison

| | D1 direct AnTT | D2 single-crate harness (draft) | D3 client-crate harness |
|---|---|---|---|
| **Soundness of "compatible"** | Only as good as the generated statement. Hand-rolled R1–R4 over `f-*` parts is unsound if a part is forgotten, e.g. `f-allows`, or starred clauses, which `Restating` requires identical (`Refinement.antt:51`). Going through `Restating` + `consequence_is_sound` is sound but heavy (`Clauses`/`Demands`/`Subtype` built per function). | Sound by construction for *what the harness states*: the wrapper is real code, proved by the ordinary compiler and AnTT, and adds no trusted rule. **But the harness states the wrong authority in several places (§2.3).** | Same by-construction soundness. A's context must be materialized explicitly (marks, allowance, constants), or the function reported `unsupported`. This is easier to audit, because nothing is inherited silently from I's crate root. |
| **Dependency sensitivity** | Automatic and correct: each side's `types.LIMIT`, specs and marks are its own, as the compiler elaborated them. | Correct only for `specs/`. `types.*` constants, crate marks and Allows are taken from I. | As D2, but the gaps are visible (`types.` has nothing to resolve to unless the tool provides it). |
| **Crate-local types** | Ill-typed per clause: `Rattle.a_old.types.P-Value` ≠ `Rattle.a_new.types.P-Value`. Only the `callable.stated` level over raw `Model` is common ground (`src-logic-contracts.md` §3.2, "Type models"), and decoding there means unfolding each crate's decode functions [INFERENCE: costly for tactics]. | Shared, because there is one crate. But a *changed* type definition is silently compared under I's definition. The draft lists data refinement as a non-goal, but detects nothing. | Shared via I. A's own type definitions are not used, so the tool must reject a changed type definition (compare `types` sources). |
| **Generics** | `f-Generics` is a fresh `Declared` record in each crate (`functions.rt:518-526`). Bounds on crate-local traits name *different traits* (`a_old::Score` vs `a_new::Score`). So `separate/a::best<T: Score>` (`tests/programs/separate/a/src/lib.rt:15-21`) **can't be stated**, and that is the repo's labelled ground truth (`tests/programs/variants.sh:513-519`). | Works: one trait. | Works: `use i::Score;` keeps the name that `T-Score` goes by (`THREAT_MODEL_DETAILS.md:118`) [INFERENCE: not built]. |
| **Methods, private items, private fields** | Same type problem; private contracts are in `Rattle.X.crate.contracts`, which other crates can't see. | Works: inherent wrappers in the same crate keep `self` verbatim, and private functions and fields are visible. **This is D2's real advantage.** | Free functions only. Inherent impls on another crate's type are impossible. A client trait whose clauses restate A's works only when the clauses don't look into `Self`'s fields [INFERENCE]. Private items: no. |
| **Cost per comparison** | Two `contracts` steps + a small proof crate. Cheapest. | A full verified build of I **per direction**. `unproved` won't skip I: "Modules that its theorem leaves out, **except for what the crate's other modules use, which still needs a proof**" (`docs/REFERENCE.md:72`), and the wrappers use every pub function. Only `--trial --only --no-callees` skips I (`compiler/cli/src/arguments.rt:78-80`), and trial writes no theorem. For zlib's `deflate` that means re-checking about 1750 proof lines plus its own callees per direction (`src-examples.md` §1.4). | I's `.contracts` (already built and cached by I's own build) + the theorem of N wrappers. Seconds to minutes [INFERENCE]. |
| **Maintainability** | Bound to generated names, binder order, `Raised` wrapping and levels, all "provisional" (`statements/README`). Breaks on compiler changes. | Bound to source syntax and goal names (`derivation/README.md`), which are user-facing and documented. Copying a crate also means rewriting BUILD attributes. | Same surface as D2, minus the crate copy. The harness is a normal crate that anyone can read and rebuild. |

**Verdict.** D3 is the default; D2 is for methods, private items and private-field clauses; D1 is optional.
- D3 covers pub free functions, which are the API surface for "every caller outside the crate". That is also where
  zlib's case lives.
- D2 earns its cost only for methods, private items and clauses over private fields.
- D1 is a cheap cross-check for non-generic functions over primitives, written as `Guarantee.antt`-style lemmas.
  It is never needed for a verdict.

### 2.3 Concrete defects in the draft harness (single-crate D2)

Each item gives a scenario and what the draft reports. All are [INFERENCE] from source, not built.

1. **Constants.** The draft relocates only `specs/`. `types.LIMIT` is the *crate root's* constant from `src/`
   (`THREAT_MODEL_DETAILS.md:123-124`), so in the harness A's header reads I's value.
   - Scenario: head changes `const LIMIT` from 5 to 10, and `f` has `ensures { result ≤ types.LIMIT }`.
   - Forward harness (I=head): the wrapper's ensures reads 10 and proves, so the report says **compatible**.
   - Every caller that relied on ≤ 5 breaks.
   - B's reject list doesn't mention constants either.
2. **Crate marks.** A wrapper copies A's *item* attributes, but a crate-level `#![total]`/`#![never_panics]` default
   comes from I's root.
   - Scenario: head drops `#![total]`. The forward wrapper has no mark, so it is partial, so there is no totality
     goal, so **compatible**.
   - B's reject list (axioms/extern/unproved/proved/unconfined/logic) omits crate marks, so B **accepts** a
     candidate that silently stops terminating. zlib's `zip` (`#![total]`) would then fail only downstream.
3. **`specs/Allows.antt`.**
   - (a) Relocating A's spec tree *including* `Allows.antt` is refused: "No other file or folder of `specs/` or
     `proofs/` may be named `Allows`" (`compiler/proving/statements/README.md:76`). So the harness fails for every
     crate that has a module limit.
   - (b) If the tool drops it, the wrapper's allowance comes from I's table: "what the longest path that it is in
     allows" (README:90), e.g. `("", no_more)`. A relaxed allowance in head yields no `-effects` goal, so
     **compatible**.
   - Allows appears only in the fast path's input list, not in A's "changed assumptions" or in B's reject list.
4. **Relocating unchanged specs makes equal things look different.** If every A helper is relocated, then
   `specs.reloc.Deflated` and I's `Rattle.common…Deflated` are distinct constants. Abbrevs unfold, but `unfoldable`
   or opaque definitions such as `picture` (`examples/ray_tracer/optics/specs/Picture.antt:51`) may not, which
   gives spurious "not proved".
   - Fix: relocate only the modules whose content differs, plus everything that transitively imports them.
   - Import unchanged modules from I as they are.
5. **Type definitions, `impl Model`, `specs/Impls.antt`, `proofs/Impls.antt`** (read by the contracts step,
   `bazel/proofs.bzl:177-183`), trait clauses and ghost members are all I's in the harness. The draft must detect
   such a difference and report `unsupported`, not compare silently.
6. **Copying I's BUILD attributes into the harness** (draft "Core idea") inherits `axioms`/`unproved`/`proved` from
   the side under test. Draft open question 5 is real: an `axioms = [...]` entry on the candidate lets its specs
   prove the wrapper goals vacuously. The harness should use a fixed, minimal BUILD with no `axioms`, and run the
   trust-surface diff separately.
7. **Adoption semantics in B.** The draft adopts the candidate by merge, so callers end up linked to *I's* contract,
   not A's. The link compares uses by `refl` (`Crates.antt:219-232`), so callers' proofs re-run against a
   possibly different header. Hand proofs that cite clause fields (`known.f.ensures.value`) can break even when the
   change is a semantic strengthening. Keeping A as the facade's header (§1 c) avoids this entirely.

## 3. Native compiler step vs external tool

**Native step: print contracts.**
- It would be modelled on `expand` (`compiler/cli/rattle/src/expand.rt`): a `Step` variant in
  `compiler/cli/src/arguments.rt:154-174` and an arm in `compiler/cli/rattle/src/main.rt:96-121`.
- **What it could emit, from data the prover already holds:**
  - `Summary.wordings` (the clause text), the flags and the effective marks (`statements/src/summary.rt:80-170`);
  - per-function `f-*` names;
  - per-function fingerprints of the contract and its spec closure. Today there is only one fingerprint per module
    (`compiler/antt/src/module.rt:246-254`), so per-function closure fingerprints are new work.
- **Value:**
  - it closes the stated gap "No command prints what a clause resolves to" (`THREAT_MODEL_DETAILS.md:105`);
  - it would make the draft's fast path precise per function, where today any spec edit forces a harness for every
    function.
- **Cost:**
  - a multi-hour bootstrap per iteration (`bootstrap.sh`);
  - the CLI crate is itself proved (`cli/proofs/*`);
  - no host-side printer for `antt::Term` exists (`compiler/antt-facade/src/term.rs` only builds terms;
    `src-frontend-cli.md` §6.4). Printing the *wordings* (already strings) is cheap; printing elaborated terms is not.

**Native step: compare.**
- This would mean loading two `.contracts` of the same crate name in one session. `read_contracts` refuses that,
  and module names live inside `antt_elab` archives (`src-frontend-cli.md` §4.4-4.5). Renaming on load means
  changes to antt-facade.
- It also brings no soundness gain over a harness, which already uses the compiler's call rule.
- **Not recommended.**

**External tool.**
- No bootstrap, and it can change as fast as the research needs.
- It can parse headers with the compiler's own parser via a `rattle_binary(proved = False)` over
  `//compiler/syntax`. `tools/format/cli/BUILD.bazel` is the precedent: it needs a built compiler, not a rebuilt one.
- Its outputs (harness crates) are plain Rattle that Bazel checks, so the tool itself stays out of the trusted base:
  - a bug in the tool can yield "unsupported" or a wrong *question*;
  - it can't yield a false *proof* of the question it states.

  This is the decisive argument, and it holds only if §2.3's context-materialization is done, because a wrong
  question is precisely what the constant and crate-mark defects are.

## 4. Smallest useful implementation a maintainer could accept

Scope: one crate, two revisions, pub free functions, the dependency set unchanged. Anything else is reported as
`unsupported`. This is the draft's list plus methods, which move to a v2 using D2.

1. **Extractor.**
   - Parse both revisions' `src/**/*.rt` with `//compiler/syntax`, or fall back to the `rattle expand` output when
     a macro touches contracts (`syntax/src/view/macros.rt:391-398`).
   - Collect per pub fn: the header, item marks, crate marks, ghost imports, and the cited `types.*` names.
2. **Client harness generator (D3), one per direction.** Contents:
   - BUILD: `rattle_library` + `theorem_test`, with `deps = [I, I's deps]` and no `axioms`/`unproved`;
   - `specs/`: A's *changed* spec modules (transitively) relocated; unchanged ones imported from I;
   - one wrapper per function. Each copies A's header, with:
     - **explicit effective marks** (A's crate default applied, `#[partial]` cancellation respected);
     - A's constants copied into a harness module, with `types.X` rewritten to `types.harness-X` (README form
       `types.window-LIMIT`, `THREAT_MODEL_DETAILS.md:124`); or `unsupported` if a constant isn't a literal;
     - a generated `specs/Allows.antt` giving each wrapper path A's allowance for `f`'s path, or `unsupported` if
       A's table isn't a plain list.
3. **Runner.**
   - Run `bazel test` on the harness.
   - Map the prover errors per goal: `TacticFailed`/`Unanswered` → not proved; `Unsupported` with a limit →
     limit (`proving/prover/src/generated.rt:709-723`); anything else → error.
   - Use no counterexamples in v1.
4. **Trust-surface diff (text).**
   - BUILD attributes: `axioms`, `proved`, `unproved`, `processor`, `logic`, `needs_type_depth`, `deps`.
   - Source items: crate marks, `#[unconfined]`, `extern` blocks.
   - `specs/Allows.antt`, `proofs/Impls.antt`, `proofs/Invariants.antt`, constants, and type definitions.
   - Any difference goes to "changed assumptions", and B rejects it.
5. **B = facade convention + the same runner.** The authority is the in-tree facade crate at HEAD, not a lock file.
   - A *candidate* is a dependency label.
   - Check it by building the facade against the candidate, for every `choice` value.
   - Run 4 on the candidate vs the current implementation.
   - When the facade itself changes in a PR, run A (base vs head of the facade) to explain the change.
6. **Tests: the repo's labelled edits, replayed as harness runs.**
   - `variants.sh:516-517`: equivalent.
   - `variants.sh:519-520`: weaker.
   - `variants.sh:192-196`: a helper respelled vs a helper changed.
   - `variants.sh:233-238`: equivalent vs changed.
   - Plus three new ones for §2.3: a constant, a crate mark and an Allows relaxation, each of which must *not*
     come out compatible.

Size: roughly 600–1000 lines of tool code plus fixtures [INFERENCE]. It touches no compiler, logic or `bazel/`
file. A maintainer would recognise every piece: `tools/` with the parser (`tools/format`), `theorem_test`, the
`variants.sh` style of paired edits, and `Guarantee.antt`-style pins (optional D1).

## 5. Cost of strategies A–F

| Strategy | Build or land cost | Trusted-base change | Coverage ceiling | Maintenance | Verdict |
|---|---|---|---|---|---|
| **A. External tool** (generator + runner) | Low: no bootstrap; needs a built compiler | None; harness checked by AnTT | Pub free functions (D3); + methods and private items with D2 at full-build cost | Tracks source syntax and goal names (stable, documented) | **Core.** |
| **B. CLI subcommand** in `rattle` | High: hours of bootstrap per iteration; the CLI crate is proved; upstream closed | Adds code to the compiler binary, but a printer needn't be trusted | Same as A, plus exact effective marks and names | Must follow every compiler change | Not for the prototype. |
| **C. Compiler-supported extraction** (`contracts-print`, per-item closure fingerprints) | Medium–high: printing wordings is cheap, closure fingerprints new, plus a bootstrap | None if output is advisory | Precise fast path, effective marks, body-derived parts (`uses`, `impl Trait`) visible | Low once landed | **Phase 2, optional.** The best upstream-style patch: it fixes a documented gap on its own. |
| **D. AnTT library** (a `rattle_logic` add-on, `bazel/proofs.bzl:333-341`, e.g. turning clause-level lemmas into `Restating`) | Medium: no compiler change (custom logics are allowed; base logic text is pinned, `logic/README.md:76`) | The add-on is checked; it adds no axioms | D1's: blocked by distinct `Generics`/traits for crate-local types | High: bound to provisional generated forms | Only as a D1 helper. |
| **E. Language syntax** (`refines` / `implements spec::f`, or a link that accepts a `Restating` instead of `refl`) | Very high: parser, statements, link (`Crates.antt:219-232`), plus the logic's soundness proofs | Changes the link's "every side condition by `refl`" principle (`logic/statements/README.md:3`) | Highest: callers survive refinement without re-proof | High | Out of scope. Argue for it only after A–C show demand. |
| **F. Combination** | A now, C later, D optional | None in phase 1 | — | — | **Recommended.** |

## 6. Recommended strategy

**F, phased.**

**Phase 1** is all external and changes no compiler, logic or `bazel/` file:
- the client-crate harness (D3) for A, run in both directions;
- B as the existing facade idiom, made checkable:
  - one header copy;
  - all `choice` values built;
  - trust-surface rejection;
  - A run on facade edits;
- the single-crate harness (D2) only for methods, private items and private-field clauses, labelled as a full
  build;
- `Guarantee.antt`-style D1 lemmas as an optional cross-check for primitive-typed, non-generic functions.

**Phase 2**, only if phase 1 shows it is needed: a `contracts-print` step (strategy C) for exact effective
contracts and a per-function fast path.

Never: a native compare, new syntax, or a link-level refinement bridge, within this project's budget.

## 7. Changes I would require to the design, ranked

1. **(Soundness) Materialize A's context in the harness, or report `unsupported`.**
   - Constants: relocate A's cited `types.*` constants.
   - Effective crate marks: written on each wrapper.
   - A's `Allows` allowance for the wrapper paths, generated; never a relocated `Allows.antt` (refused by
     statements README:76).
   - Type definitions, `impl Model`, `specs/Impls.antt`/`proofs/Impls.antt` and trait clauses: these must be
     *identical*, or the function is `unsupported`.
   - Add an explicit test for each of these where "compatible" must not be reported.
2. **(Soundness) Extend B's reject list and A's "changed assumptions".** Add crate marks, `specs/Allows.antt`,
   constants, `processor`, `needs_type_depth`, `proofs/Impls.antt`, `proofs/Invariants.antt`, and macro-generated
   contract changes. The harness BUILD must be fixed and minimal, never copied from I (no `axioms`).
3. **(Cost) Make the client-crate harness (D3) the default**, and confine the single-crate harness to methods,
   private items and private-field clauses. State in the design that `unproved` can't avoid re-proving I
   (`REFERENCE.md:72`), and that trial mode writes no theorem.
4. **(Completeness) Relocate only spec modules that differ** (with their transitive importers), and import
   unchanged modules from I. Otherwise equal-but-distinct constants produce spurious "not proved".
5. **(Design of B) Replace `CONTRACTS.lock` hashes with an in-tree facade crate as the authority.**
   - The facade's header is the spec artifact, so callers never re-link to a candidate's own contract.
   - An edit to the facade is the "authorize" step, explained by A.
   - Hashes of header text miss constants and crate marks anyway.
   - Build every `choice` value.
6. **(Honesty of the claim) Say exactly what "compatible" establishes.** It means "a function with A's contract
   exists, built from I by one delegating call". That is stronger than `Restating` in one way (the wrapper's goals
   may use range facts) and coarser in others (pub surface only). It is not "callers' existing proofs re-check
   against I's header" (§2.3 item 7).
7. **(Scope) Drop direct AnTT `Follows` as a primary path.** Keep it as an optional pin and lemma cross-check
   limited to non-generic, primitive-typed functions; generics and crate-local types are blocked by
   `functions.rt:518-526`.
8. **(Later) A `contracts-print` compiler step** as a separate, self-justifying patch (closes
   `THREAT_MODEL_DETAILS.md:105`). It is not a prerequisite for anything above.
