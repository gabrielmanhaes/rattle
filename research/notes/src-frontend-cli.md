# Rattle: contracts from source to artifacts, the CLI, and hook points

Scope: how `requires`/`ensures`/named clauses/marks reach AnTT, what each crate build writes, how dependents read contracts, how diagnostics are printed, and where a semantic-diff / replacement tool could hook in. Paths are relative to `/home/gabriel/rattle`. "[INFERENCE]" marks claims I did not check directly in source.

## 0. TL;DR

- **Clauses never pass through typeck, elaborate, lower or MIR.** The syntax tree keeps each clause as a raw braced AnTT text span (`syntax::Clause`/`syntax::Term`). The prover's `statements` crate reads them straight from the item's syntax (`Written.syntax`) and builds AnTT `Term::Snippet`s that carry a `Location` (file id and span).
- **For each function `f`, the generated contracts library holds named AnTT definitions.** The library is `Rattle.CRATE.contracts` if `f` is exported, otherwise `Rattle.CRATE.crate.contracts`. The definitions are `f-requires`, `f-ensures`, `f-requires-NAME`, `f-ensures-NAME`, `f-*-as-written`, `f-Ghosts`, `f-total_if`, `f-panics_only_if`, `f-allows`, `f-Generics` and `f-contract : FunctionContract`. Another crate's `proofs/` can import them, and repo tests do so. `main` also has `main-guarantee`, which is pinned by `refl` in `Guarantee.antt` files.
- **None of the generated modules is ever written as text.** `types`, `contracts`, `descriptions`, `needs`, `given`, `goals` and the rest are built in memory as `antt::Module`s and checked by antt. The public ones are kept only as a binary, elaborated antt `Interface` at the tail of `NAME.contracts`. `rattle/docs/THREAT_MODEL_DETAILS.md:105` says so: "No command prints what a clause resolves to".
- **The CLI has no command that lists, dumps or compares contracts or interfaces.** `cli/header` is only the magic header of a file. `cli/listing` turns MIR into antt terms for rechecking a verdict. `cli/sparse` writes sparse files. `expand` prints macro expansions, and is the closest model for a new text-dumping step.
- **A dependent crate never re-reads a dependency's source.** It reads the `.rti` interface (names and types, and per `descriptions/src/claims.rt:118` "an interface has no clauses") and the dependency's `.contracts` file (`--contracts`).
- **There is already a "frozen obligations" mechanism.** When the `theorem` step is given its own crate's `.contracts`, it compares fingerprints (SHA-256 of the generated modules, without locations) with what the current source states, and fails with `StaleContracts` if they differ. It then reads its specs from that contracts file, not from disk. This is directly usable for capability B, under constraints (see §6.2).
- **The cheapest sound route to capability A is a "diff crate".** Build the old and new revisions as two crates with different names. A third crate's `proofs/` then states and proves AnTT implications between `Rattle.old.contracts.f-*` and `Rattle.new.contracts.f-*`. It needs no compiler change. There are blockers for crate-local types and generics (§6.1).
- **A syntax-level extractor can be built without a compiler bootstrap.** `tools/format` shows the pattern: a separate `rattle_binary` that depends only on `//compiler/syntax` and parses `.rt` files with the compiler's parser.
- **New CLI subcommands are possible but expensive.** The `rattle` binary is the compiler itself, built by a multi-hour bootstrap. A new `Step` arm in `compiler/cli/rattle/src/main.rt` is easy to write but costly to land.

---

## 1. Representation of declarations and clauses

### 1.1 Syntax (`rattle/compiler/syntax`)

- **Function item view:** `syntax::Function` (`rattle/compiler/syntax/src/view/items.rt:316-326`). Its fields are `abi`, `name`, `generics`, `parameters`, `result`, `predicates` (`where` and `logic l`), `clauses: List<Clause>` and `body: Option<BodyText>`. The body is kept as unparsed braces and parsed on demand (`BodyText`, items.rt:380+).
- **Clause:** `syntax::Clause { keyword: Ident, has_star: bool, name: Option<Ident>, text: Term }` (`rattle/compiler/syntax/src/view/signatures.rt:177-185`). The doc comment gives the forms: `keyword name { text }`, `keyword* name { text }`, `ghost name: { text }`, `for "processor" { text }`. The keyword is a plain identifier, so the clause's kind is decided later from its string:
  - `requires`, `ensures`, `total_if`, `panics_only_if`, `spec`, `ghost`, `canceled`, `always` (e.g. `always io`), `for`.
  - `requires`/`ensures` are real tokens: `TokenKind::Requires`/`Ensures` (`syntax/src/keyword.rt:18,26`).
- **AnTT text:** `syntax::Term` is a braced subtree (`syntax/src/view.rt:646-697`).
  - `Term::as_str()` is the text between the braces.
  - `Term::span()` is the span inside the braces.
  - The text is never parsed as Rattle. AnTT parses it later.
- **Source locations:** every view node has a `Span`, and `Ident::origin()` tells source from macro output (`syntax/src/view/macros.rt:245`). Macros can write clauses and marks (`changes_contracts`, macros.rt:391-398). So contracts are not always visible in the `.rt` text; `rattle expand` shows them (§4.1).
- **Contract attributes:** `is_contract_attribute(name)` is exactly `never_panics | partial | total | unconfined` (`syntax/src/view/macros.rt:237-241`). They carry no arguments, except `#![total(derives)]` on a crate.
- **Ghost imports:** `ghost { from M use a, b as c };` holds one AnTT import and serves the enclosing file, module, trait or impl. The rules are in `rattle/compiler/proving/statements/README.md`, section "Imports" (lines ~544-569). It can name only a crate's `specs`/`types` or a logic library, with no glob.
- **Parsers:** `parse_file`, `parse_borrowed`, `parse_source`, `parse_body` (`syntax/src/parser.rt:68,91,100,121`).
- **AST comparison:** `syntax::view::compare::is_same_program(left, right)` compares two files' abstract syntax, with a proved spec (`syntax/src/view/compare.rt:29`). `tools/format` uses it.

### 1.2 Resolve: attributes and interface

- **Attribute checks:** `rattle/compiler/resolve/src/attributes.rt`.
  - `check_on_item` accepts `never_panics|partial|total|unconfined` only on a function, or on a type when it derives (lines 141-143).
  - `check_marks_agree` refuses `total` together with `partial` (lines 91-99).
  - `check_on_crate` takes `#![total]`, `#![never_panics]` and `#![total(derives)]` (lines 101-113).
- **`.rti` interface:** `resolve::Interface` (`rattle/compiler/resolve/src/interface.rt:36-60`). It has "a copy of every item that the crate's public names reach … no positions and no private fields". It holds names, items, macros, paths and impls, but **no clauses** (`descriptions/src/claims.rt:118`).

### 1.3 How clauses skip the middle of the compiler

- typeck, elaborate, lower and borrowck handle bodies and types. The prover gets each item's syntax through `prover::Crate`/`File { parsed: Arc<ParsedFile>, items: Vec<(ItemId, KeptItem)> }` (`rattle/compiler/proving/prover/src/source.rt:21-40`), together with resolved `Definitions`.
- `statements::Written { summaries, item, syntax: Option<syntax::Item>, closure, outer_ghosts, described_by, file }` (`rattle/compiler/proving/statements/src/stating.rt:689-700`) is the input to statement generation. Clause helpers in `statements/src/clauses.rt`:
  - `all_clauses` (:33), `plain_clauses(item, keyword)` (:82), `all_of(written, keyword)` (:215, the conjunction of all clauses of one kind), `field_names` (:263, clause names).
  - `check_keywords` (:137-160) refuses unknown keywords and duplicate clause names.
- **Per-item summary:** `statements::Summary` (`statements/src/summary.rt:80-128`) is built by `summarize_clauses` (`statements/src/functions/summarizing.rt:51-118`).
  - **Flags:** `is_exported`, `may_be_total`, `is_marked_total`, `never_panics`, `has_requires`, `has_ensures`, `has_guarantees`, `has_starred`, `has_rows`, `has_io` (= `requires io` | `always io` | `ensures io`), `is_plain`, `is_unconfined` (`#[unconfined]`, or the crate is unconfined and the function has no io clause), `has_limit`.
  - **Name lists:** `requires_fields`/`ensures_fields` (clause names), `ghosts`, `parameters`, `written` (keywords the author wrote).
  - **Text:** `wordings: Vec<Wording { part, text (on one line), nodes (AnTT parse) }>` (summary.rt:140-170).
  - **Body-derived:** `uses` (thread locals reached, inferred from MIR; see the README section "Thread locals that are alive").
  - **Why it matters:** this is the most compact machine-readable "contract header". It is serialized into `.contracts` (§4.4).
- **Library choice:** `Summary::library()` gives `Library::Contracts` if `is_exported`, else `Library::PrivateContracts` (summary.rt:354-360). `is_exported` (`statements/src/functions.rt:47-56`) is true for public items, trait or impl methods, lang items and `main`.

## 2. From clauses to AnTT

### 2.1 Meaning of each clause and mark

A contract is one `spec` (a predicate on the run). The other clauses are sugar for it (`rattle/compiler/proving/statements/README.md:1-16`). The desugaring is listed under "The spec that each word means" (README:115-149):

| Written | Means |
|---|---|
| nothing | `partial any_effects ⊤ run ⊤` |
| `requires {P}`, `ensures {Q}` | `partial any_effects P run Q` |
| `panics_only_if {K}` | `partial (panics_only_if K) P run Q` |
| `total_if {T}` | `total_if T (panics_only_if K) P run Q` |
| `#[never_panics]` | K = "some bound method may panic" (`⊥` with no bounds) |
| `#[total]` | that, plus T = "every bound method ends" (`⊤` with no bounds) |
| `ghost x: {X}` | `(x : X) → ..` around the whole spec |
| `requires*`/`ensures*` | `owning A B run` triples |
| `requires io`, `always io`, `ensures io` | starred clauses that own the syscall log |

- **Not desugared** (README:147): `total_if`, `panics_only_if`, `limited_to` and `#[unconfined]`. "Words that aren't a spec" (README:178-191) says `#[unconfined]` "is part of the signature".
- **Crate defaults:** a crate's `#![total]`/`#![never_panics]` is only a default, and `#[partial]` cancels it.
- **Module limits:** `specs/Allows.antt` limits many functions at once (README:74-113).
- **Consequence for diffing:** the effective contract depends on crate-level marks, `specs/Allows.antt`, trait clauses (an impl's method takes its trait's clauses, README:193-215), derived impls, and constants' values. Edits outside the function change its guarantee. For example, editing `types.LIMIT` changes every clause that cites it (THREAT_MODEL_DETAILS.md:110+, "Contracts that mislead").

### 2.2 What `statements` defines per function

The entry point is `state_function` (`statements/src/functions.rt:58-170`). Definitions are added by `Written::define(stated, library, part, binders, ty, body)`, which names them `ITEM-part` (`statements/src/stating.rt:797+`). Each clause snippet is `Written::snippet(text)`, which becomes `Term::Snippet(Snippet::new(text, column, Location::new(file, span)))` (stating.rt:754-794). The author's text is kept verbatim, with its location.

Definitions in `define_clauses` (functions.rt:220-268) for an ordinary function with no `spec`:

- **Clause definitions** (`define_triple_clause`, functions.rt:327-409):
  - **Named clauses:** `f-requires-NAME` and `f-ensures-NAME`, one per named clause; an unnamed clause gets `value`/`unnamed-N`.
  - **Conjunction:** `f-requires-as-written` and `f-ensures-as-written` are the conjunction, or a record of the named fields, at the body's universe level.
  - **Raised:** `f-requires` and `f-ensures` are `Raised (f-…-as-written …)` at `Type 0` (`define_raised`, :411-429).
  - **Unwritten clause:** `f-requires = λ…. Trivial`. `-as-written` exists only if `is_raised`, i.e. the author wrote that keyword (`statements/src/callable.rt:69-97`).
- **Binders, in order:** the generic slots; `these-ghosts : f-Ghosts`; `this-call : ThisCall` (`_` for `main`); each parameter by its written name with its clause-level value type; and `result` for `ensures` (`clause_binders`/`value_binders`/`parameter_binders`, functions.rt:452-469, 579-620).
- **`f-Ghosts` and `f-Ghosts-as-written`:** the ghost parameter record, `Trivial` if there are none (`define_ghosts`, :287-324).
- **Guarantees** (`statements/src/functions/guarantees.rt`):
  - `f-total_if` (+`-as-written`) and `f-panics_only_if` come from `define_guarantee` (:23-91). Their source is, in order: the written clause, the spec, the trait's, the body's (closures), or the mark's default.
  - `f-bounds-total_if`/`f-bounds-panic` give what a mark would say.
  - `f-allows : … → Effects` (the limit) comes from `define_limit` (:195+). Its `*-by_default` variants come from `define_guarantees_of_body` (:391+).
- **Other parts:** `f-spec-*` (`functions/beside.rt`), `f-defaults` (`define_defaults`), and IO clause parts (`define_io_clause`).
- **`f-Generics`:** a `Declared` record of the generic slots. "two declared records are never the same type" (functions.rt:520).
- **`f-contract : FunctionContract`** (`define_contract`, functions.rt:516-576):
  - It is `record { id (MIR item id); is_confined = !is_unconfined && !has_io; Generics; at_generics = λ decls _. { generic_args; constraints; callable } }`.
  - The type is defined at `rattle/logic/descriptions/src/Function.antt:199-205`.
  - `callable` is a `Callable` whose `stated : Ghost → Stated` holds `Requires`/`Ensures`/`IsTotal`/`Allows` over Models (`rattle/logic/descriptions/src/Callable.antt`, records `Written`/`Stated`).
- **`main`:** gets a claim instead (`entry::define_claim`). It includes `main-guarantee` (a record `{ always; ensures; may_panic; total; detaches; limit }`, see the precedent in §2.5) and `main-lock_limit` (`statements/src/entry.rt:16`).

### 2.3 Generated AnTT libraries per crate

From `statements::Library` (`statements/src/names.rt:15-44`), `goals::Library` (`proving/goals/src/library.rt:11-79`) and `descriptions::library` (`proving/descriptions/src/terms.rt:10-12`):

| AnTT module | Contents | Visible to other crates? |
|---|---|---|
| `Rattle.C.types` | values of structs/enums (`Values`), constants `types.LIMIT`, `X-stage` | yes (exported, contracts.rt:214-216) |
| `Rattle.C.specs` (+`.Lemmas` from `lemmas/`) | author's `specs/` | yes |
| `Rattle.C.contracts` | exported items: types, traits, impls, `f-*` definitions of reachable functions, `X-Value`, `X-read-Hidden`, `main-guarantee`… | yes |
| `Rattle.C.mir` | MIR of types and impls other crates can name | yes |
| `Rattle.C.descriptions` | **trusted**: each item's header in AnTT "much as its source has it" (`descriptions/src/lib.rt:4-18`) | yes, if every item is described (contracts.rt:206-211) |
| `Rattle.C.crate.contracts` | private functions' contracts | no |
| `Rattle.C.crate.closures`, `.impls`, `.impl_proofs` | closures' items; `specs/Impls.antt`; `proofs/Impls.antt` | no |
| `Rattle.C.crate.{private,src,given,invariants,goals,needs,proofs,answers,theorems,stubs,code,headers,typing,gathered,link,items,slice}` | theorem step: MIR, invariant records (`f-given`), goal statements (`goals.f`), named goals (`needs.f-needs`, `needs.f-GOAL-goal`, `needs.f-at-GOAL`), proofs, … | no (crate theorem internals) |

The skill already says these are generated and "no file has their text" (`skills/rattle/SKILL.md`, "Answering goals").

- **Descriptions vs contracts:** `descriptions` writes `function (record { signature …; triple = record { ensures = λ _ this-call x result. … }; total_if = …})`. antt checks that each generated contract is what its description means, by claims `Contract-<itemid>` (and `Spec-`, `Rows-`, `Io-`, `Async-`, `Main-`, `Ownership-`). These come from `descriptions::module_of_claims` (`descriptions/src/modules.rt:28-48`) and `claims::Kind` (`descriptions/src/claims.rt:92-115`).
- **Trust split:** the descriptions are the trusted "meaning of source". The contracts are what proofs use, and are checked against the descriptions.

### 2.4 Item naming in AnTT

From `derivation/README.md` "Answers" (lines 59-76) and `descriptions/src/terms.rt:15` (`name_of` = path below the crate):

- The path joins with `-`: `m::f` becomes `m-f`; methods are `impl-Tally-new`, `impl-Score-for-Pair-T-score`, `impl-Drop-for-Pair-T-drop`.
- Edge cases: `m::uses` becomes `m-uses-item-1`; `extern-f-2`; a type or trait clash becomes `m-item-2-f`.
- Generated parts append `-part`, e.g. `max-ensures`, `max-contract`, `pause-future-Hidden`.

### 2.5 Precedents: AnTT reasoning about generated contracts

- **Importing another crate's contracts:**
  - `rattle/tests/programs/separate/b/proofs/Lib.antt:7` has `from Rattle.a.contracts use ready-future-Hidden`.
  - Proof-terms examples import `X-Generics`, `starred-contract` and `Pile-read_maps` from `Rattle.X.contracts` (`compiler/proving/proof-terms/tests/examples/*/proofs/*.antt`).
- **Pinning a guarantee by `refl`:**
  - `rattle/tests/programs/separate/c/proofs/Guarantee.antt` proves `its_claim {𝓁} : main-guarantee {𝓁} ≡ λ _. record { always = NoIo; ensures = λ status _. status ≡ 42; may_panic = false; total = some usual_assumptions; detaches = false; limit = none }` by `refl`. Its comment: "fails if `main` loses a mark or a clause".
  - It is included as a private `mod Guarantee` in `c/proofs/Lib.antt:6`. The bootstrap does the same (`compiler/cli/bootstrap/proofs/Guarantee.antt`).
  - THREAT_MODEL_DETAILS.md:103-108 recommends this for programs. For libraries it recommends "write a program that calls the function, with an `ensures` of your own, and get its verdict".
- **Recheck with standalone AnTT:**
  - `rattle/bootstrap/recheck/claims/cat.antt` states a program's claim in AnTT.
  - `claim.sh` lays out crates' specs as antt projects, and `*.same` checks the compiler's copy prints identically.
  - `bootstrap/recheck/types/*.antt` are hand-written copies of generated `types` modules: "The compiler makes those types from a crate's source. Here they are written out, to be read beside it" (`claim.sh`, `written()`).
  - Generated `contracts` modules have no such text copies.

## 3. End-to-end trace: `max` in `rattle/tests/programs/separate/a`

**Build file:** `a/BUILD.bazel` is just `rattle_library(name = "a")`. Root `src/lib.rt`, `specs/Lib.antt`, `proofs/Lib.antt`; the crate name is the target name, `a`.

**Source** (`a/src/lib.rt`):
```rattle
#[inline]
#[total]
pub fn max(x: u8, y: u8) -> u8
    ensures { result ≡ specs.larger x y }
{ if x < y { y } else { x } }
```
**Spec** (`a/specs/Lib.antt`): `abbrev pub larger : ℕ → ℕ → ℕ; larger x y = cond (ltb x y) y x`.

**Steps:**

1. **Parse.** `syntax::Function` gives `clauses = [Clause{keyword=ensures, name=None, text=Term("result ≡ specs.larger x y")}]`, and the attribute list `#[inline] #[total]`.
2. **Summarize.** `summarize_clauses` gives `is_exported=true` (pub), `is_marked_total=true`, `never_panics=true`, `has_ensures=true`, `written=[ensures]`, `ensures_fields=[]`, `wordings=[ensures: "result ≡ specs.larger x y"]`.
3. **State** (contracts step, `Prover::check_contracts`, `proving/prover/src/contracts.rt:107-250`). In library `Rattle.a.contracts`:
   - `max-Ghosts = Trivial`.
   - `max-requires = λ these-ghosts this-call x y. Trivial`, since no requires is written.
   - `max-ensures-as-written = λ these-ghosts this-call x y result. ⟨snippet "result ≡ specs.larger x y" @ a/src/lib.rt span⟩`, with `x y result : ℕ` (u8 is ℕ in clauses).
   - `max-ensures = λ …. Raised (max-ensures-as-written …)`.
   - `max-total_if`/`max-panics_only_if` come from the `#[total]` mark defaults (no bounds, so ⊤ and ⊥).
   - `max-allows`, `max-Generics`, `max-contract : FunctionContract`.
   - Description `Rattle.a.descriptions.max`, with the claim `Contract-<id>` checked in antt.
   - [INFERENCE: exact binder layout per functions.rt:452-469; not observed in output, since nothing prints it.]
4. **Contracts artifact.** The contracts step writes `bazel-bin/tests/programs/separate/a/a.contracts`. It holds a header, the logic stamp, encoded `(Inputs, prover::Contracts)` (which has `max`'s `Summary` in `summaries`) and a checksum. The tail is the antt `Interface` exporting `Rattle.a.{mir,types,specs,contracts,descriptions}` (proofs.rt:76-138; contracts.rt:206-218).
   - **Beside it:** `a.contracts.below` (passed-on parts), `a.contracts.layouts` and `a.contracts.records` (`bazel/proofs.bzl:240-248`).
5. **Theorem** (step `theorem`, given `--contracts a.contracts` of its own crate):
   - It derives goals. `max` has one goal, `returns`. The facts record has `known.if-x-y.branch` from the `if x < y` test (naming rules: `derivation/README.md` "What a goal knows", 78-139).
   - **Goal library:** `Rattle.a.crate.needs` defines `max-needs {𝓁}` (a record type with field `returns`), `max-returns-goal`, and `max-at-returns` (the facts record type).
   - **Statement library:** `Rattle.a.crate.goals` defines `goals.max`, the statement that max's MIR meets `max-contract`.
   - **Answer:** `a/proofs/Lib.antt` answers it as `pub max {𝓁} : needs.max-needs {𝓁}` with `max = record { returns = λ known. elim known.if-x-y.branch [ inl way ↦ grind_qf | inr way ↦ grind_qf ] }`. `answers.rt` matches it by name.
6. **Downstream use.** `b/src/lib.rt` calls `a::max(count, 1)`. b's contracts and theorem steps read `a.rti` (`--interface`) and `a.contracts` (`--contracts`), never a's source.
   - In b's proof, the callee's ensures is the fact `ready.max.ensures.value` (`b/proofs/Lib.antt`, `baseline`, `returns` branch): call step `max`, the first unnamed `ensures` clause as field `value`.
7. **Incrementality study.** `tests/programs/separate/{study.sh,edits.sh}` show which actions rerun per edit. The edits include "A stronger contract on best", "The inline body of max" (`if x < y` becomes `if x <= y`) and "The contract in Score". `bazel/proofs.bzl:4-9` states the principle: "Only contracts pass from crate to crate."

## 4. CLI and build artifacts

### 4.1 Steps (`rattle/compiler/cli/src/arguments.rt:10-48`, `Step` enum :154-174; dispatch `compiler/cli/rattle/src/main.rt:96-121`)

| Step | Input → output | Notes |
|---|---|---|
| `build NAME=ROOT[,DEP]…` | crates, unproved | `--incremental` (stdin-driven rebuild) and `--watch` work only here (arguments.rt:435) |
| `interface ROOT` | → `.rti` (+`--codegen-output` `.rtc`) | `cli::steps::interface` (`cli/src/steps.rt:27-46`); "what other crates are checked against" |
| `codegen-interface`, `shims`, `mir` (`.rtm`), `bodies` (`.rtb`), `export` (`.rtg`), `object`, `imports`, `link` | compilation | |
| `interpret` | runs main | |
| `expand ROOT` | writes macro output **as text** "for a reader" | `compiler/cli/rattle/src/expand.rt`: `// path:line` + printed expansion; **template for a text-dumping step** |
| `logic` | checks the logic into a folder | |
| `contracts ROOT` | checks `specs/`, writes `NAME.contracts` + 3 files beside it | `proofs::contracts` (`cli/rattle/src/proofs.rt:77-138`) |
| `theorem ROOT` | checks `proofs/`, writes theorem | `proofs::theorem` (:315-399); `--trial`, `--only PREFIX`, `--no-callees`, `--records` |
| `typing THEOREM` | type-checks theorem MIR | |
| `verdict THEOREM…` | links theorems, compiles; writes `.axioms` beside the executable if any (`list_axioms`, :603+) | `--axiom PATH`, `--image` gives a conditional verdict |
| `test-list ROOT` | test ids and names | |

**Other flags:**
- **Proof inputs:** `--contracts FILE` (a dependency's, or the crate's own: "given its own, a theorem reuses them"), `--antt NAME=FILE`, `--spec NAME=FILE`, `--interface FILE`, `--logic`, `--logic-hashes`, `--checked-logic`.
- **Trust and tracking:** `--axiom MODULE.NAME`, `--untracked`, `--unproved-module`.

There is **no** `print`/`dump`/`contracts-list`/`diff` step.

**Other binaries in `compiler/cli`:**
- **`bootstrap/`**: the compile steps only.
- **`verified/`**: a filter with its own proved spec (`verified mir … | verified compile`).
- **`listing/`**: `listing mir|file|terms` turns MIR into antt terms for `bootstrap/recheck` (`compiler/cli/listing/src/main.rt:1-10`, `terms.rt`). It covers MIR, not contracts.
- **`header/`**: the library for the first line `rattle COMPILER KIND` (`compiler/cli/header/src/lib.rt`).
- **`sparse/`**: a sparse-file writer.
- **`source-hash/`**: the compiler's source hash.

### 4.2 `.dev` mode (`rattle/bazel/dev.bzl`)

- **Command:** `bazel run //PKG:NAME.dev -- [--only PREFIX]` runs one `rattle theorem --trial --untracked …` with the crate's specs as `--spec`. It does not use its own `--contracts`.
- **Inputs:** the dependencies' `--interface`/`--contracts`/`--records`.
- **Cache:** it keeps the antt cache in `$RATTLE_DEV_STATE` (default `$0.state`).
- **Verdict:** it prints open goals and paste-ready skeletons (`proving/prover/src/generated/skeletons.rt`). "Only a build checks the rest".

### 4.3 Files per crate (`rattle/bazel/rules.bzl:109-147` `_compile`, `rattle/bazel/proofs.bzl:226-285` `prove_crate`)

| File (`bazel-bin/PKG/NAME.*`) | Made by | Content |
|---|---|---|
| `.rti` | `interface` | resolve `Interface` (names, items, macros; no clauses, no positions) |
| `.rtc` | `interface --codegen-output` | layouts for codegen |
| `.rtb`, `.rtg`, `.rto`/`.baseline.rto`, `.rts`, `.crates.rts`, `.program.rts`, `.rtm`, `.test-list` | compile steps | bodies, exports, objects, MIR, tests |
| `.contracts` | `contracts` | header + logic stamp + encoded `(Inputs, Contracts)` + checksum, **then the antt Interface tail** (§4.4) |
| `.contracts.below` | beside | `PASSED`: what its interface reaches of the crates below |
| `.contracts.layouts` | beside | layouts for dependents' typing (shows private fields) |
| `.contracts.records` | beside | antt's records of what the step read (only own theorem and trials) |
| `.theorem` | `theorem` | `(Inputs, (Ids, Layers), records)` + interface tail (`write_theorem`, proofs.rt:402-416) |
| `.typing` | `typing` | typed theorem (shared libraries only) |
| `.linked-theorem` | `theorem` for `keeps_tests` | |
| `.verdict` → published executable; `.verdict.axioms` | `verdict` | axioms list text |
| `*.cache/` | each prover step | antt's cache dir (declared directory, `proofs.bzl:165-168`) |

**Provider `ProofInfo`** (proofs.bzl:17-30) carries:
- **Contracts:** `contracts`, `passed_on`, `all_contracts`.
- **Records:** `all_records`.
- **Theorems:** `theorem`, `theorems`.
- **Other:** `checks`, `layouts`, `library`.

**How the steps are wired:**
- **Library crate (shared):** `contracts` → `theorem` (given its own `contracts`) → `typing`.
- **Program or `.tests` crate:** a single `theorem` with `--spec`, then `verdict`.
- **`_run_crate_step`:** always adds `--untracked` (proofs.bzl:218-219).

### 4.4 `.contracts` file format (`compiler/cli/rattle/src/proofs.rt:743-831`)

1. **Header:** `rattle <SOURCE_HASH> proof\n` plus an 8-byte LE length and versions (`compiler/cli/src/header.rt`).
   - `header::check` refuses a file "written by another version of the compiler" (header.rt:48-62).
   - **So a frozen `.contracts` is valid only with the exact same compiler build.**
2. **Logic stamp:** `KnownLogic::stamp`, i.e. the logic's library list (`name hash` lines), then `axiom: NAME` lines, `\0`, then the contents (`rattle/compiler/proving/known-logic/src/lib.rt:36-91`). `contents_of` refuses files made with another logic or an unaccepted axiom.
   - The axiom lines are plain text, so an external tool can grep accepted axioms from any proof file.
3. **Contents:** `encoding::to_bytes(((StoredInputs, Contracts), checksum16))`.
   - `prover::Contracts` (`proving/prover/src/contracts.rt:55-95`) has these fields: `krate`, `fingerprints`, `declarations: Unit` (MIR), `summaries: Named<Summary>`, `unstated`, `hidden_types`, `hidden_parts`, `taking`, `definitions`, `passers`, `kinds`, `private_fields`, `unvarying`, `rules`, `in_specs`, `returned`, `for_tests`, `claimed`, `specified`.
   - The byte format is specified in AnTT at `rattle/compiler/proving/prover/specs/Formats/Contracts.antt`.
   - **Decoding cost:** `declarations` (a whole MIR `Unit`) comes before `summaries`, so a decoder must parse the MIR format first.
4. **Tail:** an antt `Interface`, split into records and the rest (`compiler/antt/src/project.rt:111-154`). The layout is in `compiler/antt-facade/src/interface.rs:1-15`: checksum, lengths, `Floors`/`Homes`, then per-module parts with block checksums, then a hash.
   - Parts are `antt_elab` archives (elaborated terms), not text. They are readable only through the antt-facade (`Project::add_stored`).
5. **Footer:** an 8-byte tail length (`cli/src/disk.rt:296-318`).

**`Inputs`** (`compiler/cli/rattle/src/inputs.rt`) records checksums of source and antt files, options, and read and own interfaces. `read_before` calls `Inputs::check`, which refuses the file if any recorded source changed (inputs.rt:173-205). With `--untracked`, which Bazel always uses, nothing is recorded or checked (THREAT_MODEL_DETAILS.md:279).

### 4.5 How a dependent consumes contracts

- **Names and types** come from the dependency's `.rti` (`--interface`).
- **Statements** come from `--contracts`. `read_contracts` (proofs.rt:231-273) decodes each file plus the `PASSED` file beside it. It refuses two crates of one name, or one named like the reader. It registers the antt interface per crate (`Interfaces`). `Contracts::load` injects summaries (contracts.rt:427-449).
- **Antt project:** `Prover::project_over` (contracts.rt:255-277) adds each dependency's `StoredInterface` to the project. The dependent's own specs and proofs can then `from Rattle.dep.contracts use …`.
- **Which contracts are read:** direct dependencies, plus the standard library's crates (`contracts_below`, proofs.bzl:78-84). Transitive parts reach a dependent through `passed_on`.

### 4.6 Change detection that already exists

- `Contracts.fingerprints = fingerprints_of([values, contracts, descriptions], imports)` (contracts.rt:164-167, 636-644).
- `antt::Module::fingerprint` is "The SHA-256 of all but its locations, and of the imports that serve it" (`compiler/antt/src/module.rt:246-254`).
- **This identity is syntactic modulo locations, not semantic.** Snippets keep the author's text, so reformatting a clause changes it [INFERENCE: whitespace in snippet text is hashed]. Moving a clause to other lines does not.
- **Where the identity is checked:**
  - `Contracts::are_of` (contracts.rt:404-425) compares `krate`, `kinds`, `claimed` and `fingerprints`.
  - `Unchecked::unless_known` (`proving/prover/src/contracts/unchecked.rt:34-72`) returns `Error::StaleContracts` if the crate's own given contracts don't match its source.
  - The message is "the crate's own contracts are out of date; run the contracts step again" (`compiler/cli/rattle/src/sources.rt:187-189`).
- **What in a body can change a contract:** the value of a public constant or static, the real type of an `impl Trait`, the thread locals reached (contracts.rt:53-54 comment; statements README "Thread locals that are alive"), and opaque or hidden types (`has_types_from_bodies`, proofs.rt:212-223).

## 5. Diagnostics conventions

- **Front-end errors:** `cli::render::errors` (`compiler/cli/src/render.rt:11-112`).
  - Format: `error: MSG\n  --> path:line:col\n   |\nN | text\n   | ^^^\n`, plus `note: … at` excerpts for macros, borrows and moves. It ends with `found N errors` (`with_count`, :71).
  - `render::diagnostic` maps an empty span at an item to its header, skipping attributes (:77-88).
- **Prover errors:** `Sources::render` (`compiler/cli/rattle/src/sources.rt:109-345`) matches on `prover::Error`. Kinds relevant to a tool:
  - **`Antt(Rejected|Undefined{location,message})`:** a type or proof error at a location in source, specs or proofs.
  - **`Unanswered(loc, name, goals)`:** "has goals that proofs/ doesn't answer".
  - **`TacticFailed(loc, name, goals)`:** "has goals that its tactic doesn't prove". The goal text repeats the clause's own text (THREAT_MODEL_DETAILS.md:105).
  - **`Unsupported(loc, name, what)`:** this includes **resource exhaustion**. `limit_in` (`proving/prover/src/generated.rt:709-723`) string-matches antt's reason for `"step limit"`, `"outgrew the memory limit"` or `"deep recursion"`. It reports "a function whose proof exceeds antt's step or memory limit". That is a limit, not a refutation.
  - **`GeneratorBug`:** a compiler bug.
  - **`StaleContracts`, `MissingContract`, `NeedsTypeDepth`, …**
- **Tactic outcomes:**
  - "If `grind` stops at its own limit, that says nothing of the goal."
  - `grind_qf`/`omega` print values that break the goal (`skills/rattle/SKILL.md` "Answering goals"). These are the only counterexample-like output.
  - `grind`'s "list a lemma about the terms … grind found no proof" also appears "when the code is wrong" (`skills/rattle/references/errors.md`). **So "failed to prove" cannot be read as "refuted" without a model from `grind_qf`/`omega`.**
- **Antt limits:** they are step and memory meters (`antt_meter`, `compiler/antt-facade/src/check.rs:476`), not wall-clock [INFERENCE: no wall-clock timeout in the facade; Bazel or test timeouts are external].
- **Exit codes:** `cli::finish` prints the report to stderr and exits with `ExitCode::FAILURE` (`compiler/cli/src/lib.rt:50-60`). There is no structured (JSON) output anywhere.

## 6. Hook points, by cost

### 6.1 External "diff crate" (capability A, recommended first)

**Layout:**
- Build the old and new revisions as crates `a_old` and `a_new`: two `rattle_library` targets over copies of the sources. The crate name is the target name (`proofs.bzl` `crate_name`, :63-65).
- A third crate `a_diff` depends on both. Its `proofs/` (or `specs/`) holds obligations such as:
  - requires relaxed: `(c : ThisCall) (x y : ℕ) → Rattle.a_old.contracts.max-requires g c x y → Rattle.a_new.contracts.max-requires g' c x y`;
  - ensures strengthened: `… → old-requires → new-ensures … r → old-ensures … r`;
  - guarantees: `old-total_if → new-total_if`, and the new `allows` within the old.
- These are proved by `refl`/tactics or left as goals.
- Pinning (`refl` equality like `Guarantee.antt`) gives an "equivalent" check.

**Why it is sound:**
- antt checks everything, and no compiler change is needed.
- Precedents for importing `Rattle.X.contracts` across crates are listed in §2.5.

**Constraints and risks:**
- **Name clashes:** `_check_names` (rules.bzl) and `read_contracts` refuse two crates with one name, hence the renaming. Item ids hash the crate name [INFERENCE]; `SameId` errors exist (sources.rt `Error::SameId`).
- **Distinct type instances:** each crate's `types` and `f-Generics` are distinct declared types ("two declared records are never the same type", functions.rt:520).
  - Clauses over primitives (ℕ, ℤ, Bool, List ℕ) compare directly.
  - Crate-local structs, enums, models or generic functions need a user- or tool-supplied correspondence (e.g. via `X-Value` models), or comparison through the logic's `descriptions` vocabulary [open problem].
- **Parameter names:** binder names come from the source, but definitions take arguments positionally. Renaming a parameter does not change the meaning, while reordering does. `spec` conditions require "each parameter … with its own name" (statements README:13).
- **Exact signatures** (binders, levels `{𝓁}`, the `ThisTarget` instance, `Raised` wrapping) are not printed anywhere. A tool must discover them via antt error messages, e.g. `record { zzz = tt }` tricks [risk; see the SKILL's tips]. Proof files need `mod NAME ⦃this_target : ThisTarget⦄ where`.
- **Implication direction:** `f-requires`/`f-ensures` are `Type 0` predicates (propositions-as-types), so implication is a function type. Proving "new ensures implies old ensures" may need the `ranges` facts of parameter types (u8 < 256), which live in goals, not in `f-requires` [INFERENCE].
- **Unchanged ensures text with a changed meaning:** this happens when a cited spec, a constant (`types.LIMIT`), a trait clause or the crate mark changes. The diff crate catches it only if the obligation is stated against both libraries, which it is by construction. A textual diff of `wordings` would miss it.
- **Cost:** a contracts and theorem step of a small crate is seconds to minutes. It needs the built compiler, the same one for all three crates.

### 6.2 Frozen-contracts theorem (capability B)

**Mechanism:**
- Save the original's `NAME.contracts` + `.contracts.below` (+ `.contracts.records`) together with the compiler binary and checked logic.
- For a candidate, run `rattle theorem --crate-name NAME --contracts <frozen NAME.contracts> --contracts <deps…> --interface <deps.rti> --antt Lib.antt=proofs/Lib.antt … --untracked --logic-hashes … --checked-logic … --output OUT ROOT`. This is what `prove_crate` does for shared crates (proofs.bzl:263), with the file swapped.

**Guarantees:**
- **Spec change is detected:** if the candidate's stated contracts differ from the frozen ones, the step fails with `StaleContracts`.
- **The frozen specs stay authoritative:** specs come from the frozen interface. `--spec` beside one's own contracts is refused: "give the crate's own contracts or its specs, and not both" (proofs.rt:345-356).
- **Goals are the frozen obligations:** the theorem proves the candidate's MIR against frozen `contracts` and `descriptions`.

**Caveats:**
- **One compiler:** `SOURCE_HASH` and the logic stamp tie the frozen file to one compiler build (§4.4).
- **No reason given:** the fingerprint check is all-or-nothing and says nothing of *what* changed.
- **Spurious "spec changed":** body-dependent contract parts (constants, `impl Trait`, thread-local `uses`, opaque types) can trigger `StaleContracts` for a pure reimplementation.
- **Proofs are re-read from the candidate.** A candidate can't add `proofs/` axioms unless `--axiom` is passed, since the stamp refuses unknown axioms (known-logic lib.rt:105-125). But `proved = False`, `unproved = [...]` modules, `-by_hand` answers, foreign/`extern` functions (contracts assumed: `is_assumed`, functions.rt:68-75) and `#[unconfined]` must be surfaced separately (§7).

**Bazel integration:** a custom rule in a new `.bzl` outside `rattle/bazel` can wrap this without touching the compiler [INFERENCE: needs access to `_rattle` and the logic attributes as in `proofs.bzl`/`dev.bzl`].

**Complement:** a client-side authority (THREAT_MODEL_DETAILS.md:107-108): keep a frozen *client* crate or `Guarantee.antt` that imports the library and states what it needs. Its proof re-runs against each candidate.

### 6.3 Syntax-level extractor (moderate cost, no bootstrap)

- **Pattern:** `tools/format` (`rattle/tools/format/BUILD.bazel`, `cli/BUILD.bazel`). A `rattle_binary(proved = False)` depending on `//compiler/syntax` and `//compiler/base` parses files with `parse_borrowed`/`parse_file`.
- **What it would emit:** walk `Function.clauses()` and attributes, and emit JSON of `{path, fn, params, result, marks, clauses:[{keyword, star, name, text, span}]}`, plus `ghost` imports.
- **Gives:** a fast textual contract diff, change localization (spans), and classification hints (clause added or removed, mark removed).
- **Misses:** macro-generated items (needs `rattle expand` output too), crate marks (`#![total]` in the root), `specs/Allows.antt`, trait-inherited clauses, cited spec definitions and constants. **It is heuristic only and must never claim "equivalent" by itself.**

### 6.4 New compiler step (`rattle contracts-list` / `semantic-diff`)

- **Shape:** modelled on `expand` (`cli/rattle/src/expand.rt`): open the session, `resolve_for_proofs`, run `check_contracts` (or decode `.contracts`), then print `Summary` wordings and flags per exported item, with the `f-*` names. Add a `Step` variant in `cli/src/arguments.rt` and a dispatch arm in `cli/rattle/src/main.rt:96-121`.
- **Gives:** exact names, the effective marks, and transitively cited items (from `Stated`).
- **Cost:** the CLI crate is itself proved (`cli/proofs/*`), and the bootstrap takes hours (`rattle/bootstrap.sh`). A printer for host `antt::Term` does not exist (`compiler/antt-facade/src/term.rs` builds terms only).

### 6.5 Decoding `.contracts` externally (not recommended)

- The format is specified (`prover/specs/Formats/Contracts.antt`), but `declarations: Unit` (MIR) precedes `summaries`.
- The antt tail needs `antt_elab`.
- Everything breaks on every compiler change (SOURCE_HASH).
- **The one cheap, robust part** is reading the stamp's plain-text logic list and `axiom:` lines.

## 7. Implications for the semantic-diff / replacement tool

### Concrete extension points
1. **Obligation generator (A).** Emit a diff crate (`BUILD.bazel` + `proofs/*.antt`) importing `Rattle.<old>.contracts` and `Rattle.<new>.contracts` per changed function. Prove with the default tactic.
   - **Statuses:** proved, then "stronger", "weaker" or "relaxed precondition". `TacticFailed`/`Unanswered` gives "unknown". `Unsupported` with a step or memory limit gives "unknown (limit)", never "refuted".
   - **Counterexamples:** only from `grind_qf`/`omega` printed values or an explicit AnTT disproof, i.e. proving the negation for concrete arguments.
2. **Equivalence pin.** Generate `Guarantee.antt`-style `refl` equalities between old and new `f-ensures-as-written` and the other parts. A failure prints both computed forms (THREAT_MODEL_DETAILS.md:107). For `main`, compare `main-guarantee` directly.
3. **Frozen-obligation runner (B).** Archive `{compiler binary, checked logic, NAME.contracts, .contracts.below, .contracts.records, dependency .rti/.contracts}`. Run the `theorem` step on candidate sources with the frozen own contracts. `StaleContracts` means a spec or contract change was detected. Fall back to the diff crate to explain *what* changed.
4. **Fast pre-pass.** A syntax extractor (`//compiler/syntax`-based tool, or a regex fallback) over `src/**/*.rt` (+`rattle expand` output) and `specs/**/*.antt`. It localizes changes and lists the affected `f-*` names, which follow `derivation/README.md` naming.
5. **Trust surface diff (B).** Diff these between revisions:
   - **Build attributes:** `axioms`, `proved`, `unproved`, `logic`, `needs_type_depth` and `processor` in BUILD files.
   - **Accepted axioms:** the `axiom:` lines in proof-file stamps.
   - **Verdict axioms:** `.verdict.axioms`.
   - **Assumed or unconfined code:** `extern`/foreign functions with clauses (assumed), `-by_hand` answers, `#[unconfined]`, `#![total]`/`#![never_panics]`.
   - **Spec files:** `specs/Allows.antt`, `proofs/Impls.antt` (part of the contracts per `read_by_contracts`, proofs.bzl:177-183), `proofs/Invariants.antt` (descriptions of statics are author-chosen, THREAT_MODEL_DETAILS.md:156), `lemmas/`.

### Risks
- **Weak contracts still prove:** a weaker `ensures` or an unsatisfiable `requires` still proves (THREAT_MODEL_DETAILS.md:93-99). Semantic diff must flag "precondition became unsatisfiable" as a weakening.
- **Name capture:** `Some LIMIT` binds a variable, operators without spaces form names, and a renamed import changes `T-Trait` (THREAT_MODEL_DETAILS.md:110+). Two texts that look alike can differ, so only AnTT-checked comparisons count.
- **Changes outside the function:** contracts change through cited `specs` definitions, `types.CONST` values, trait clauses, crate marks and Allows tables. Transitive references must be included in the comparison, which happens automatically when comparing generated definitions in AnTT.
- **Version lock:** generated names, binder layouts and file formats are compiler-version-specific and undocumented as an API ("This form is provisional" appears throughout statements README). Pin the compiler.
- **Fingerprint over-strictness:** reformatting clause text likely changes the hash [INFERENCE]. Body-derived contract parts can make a pure reimplementation look like a spec change.
- **Same-name crates:** the old and new revision can't both be dependencies under one name, so renaming is mandatory.
- **Exhaustion vs failure:** antt's step or memory exhaustion is reported through string matching (`limit_in`). The tool must keep "unknown (resource)" apart from "fails".

### Open questions
- Can specs (not just proofs) of a third crate import `Rattle.X.contracts`? The README "Imports" section says ghost imports name only `specs`/`types`/logic. Proofs do import `contracts` (precedents). Putting obligations as `pub` lemmas in `proofs/` (checked by the theorem step, like `Guarantee`) seems to suffice.
- What are the exact types of `f-requires`/`f-ensures`/`f-allows` at levels, and is `Raised` transparent enough for `grind`? Verify by building the diff crate for `separate/a` once the bootstrap ends. The first experiment is a pin `max-ensures` old ≡ new by `refl`.
- How should crate-local types be related across two renamed crates? Options: via models (`X-Value`), via `descriptions` (trusted, closer to source), or by not supporting them and reporting "unknown".
- Does `are_of` tolerate a candidate whose private items differ? The fingerprints cover `values`, `contracts` and `descriptions`. The private contracts live in another library [INFERENCE: private changes don't trip StaleContracts, but body-derived public parts do].
- Is there any way to get the theorem step to report *which* definition's fingerprint differs? Today it reports none (one boolean, unchecked.rt:59-65). A small compiler patch could list them, but it needs a bootstrap.
