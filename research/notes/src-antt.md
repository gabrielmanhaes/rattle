# AnTT as a backend for contract-relationship theorems

Scope: whether, and how, AnTT can check generated theorems such as
`old.requires → new.requires` and `old.requires ∧ new.ensures → old.ensures`; how to tell refutations apart from
"could not tell"; how axioms and the cache affect trust; and how names identify definitions.
Paths are relative to the repo root (`/home/gabriel/rattle`). `[INFERENCE]` marks a claim I did not check in source.
I ran nothing: `rattle/build/cargo/release/` holds only `build/ examples/ incremental/`, and no `antt` binary exists
anywhere on the machine yet. Every CLI form below comes from the docs or from `antt/crates/antt-cli/src/lib.rs`.

---

## 0. TL;DR for the implementer

- **Checking theorems:** generate a module of theorems and run `antt report` on it. Exit status and the verdict
  word are the coarse result. Each theorem's `status` and its structured `errors[].matter` are the fine-grained
  result (§3.4).
- **Refuted vs. ran out:**
  - Exit 3 and verdicts `step-limit`, `memory-limit` and `out-of-*` mean "could not tell". Steps are counted
    deterministically, not timed.
  - Inside a tactic, `matter.class == "BoundMet"` means "stopped at its own limit, so the goal may hold".
  - `NothingFound` with code `grind-goal-fails` or `omega-goal-does-not-follow` means "values at which the
    hypotheses hold and the goal fails". These are counterexamples, with the caveats in §3.3.
- **Equivalence and evaluation:**
  - There is no conversion-check command and no `decide`. To test definitional equality, write
    `thm : a ≡ b` with an `unfolding` line and the body `refl`.
  - To evaluate, put the term in a definition and run `antt nf FILE NAME`. The kernel confirms the result before it
    is printed.
- **Identity is by name:**
  - A kernel name is `<library>.<Module>.<decl>`.
  - Content hashes, from `antt report` and `antt-core --hashes`, hash *references by name*, so you must close them
    transitively.
  - Two revisions can share a session only under **different library names**, which makes their data and record
    types **different nominal types**. That is the main obstacle to stating old-vs-new implications (§2.4).
- **Axioms:**
  - Declared with `axiom`, accepted by whole name (project `"axioms"` or `--allow-axioms`). The verdict is then
    `accepted:with-axioms`, and an unlisted axiom is rejected.
  - Per theorem: `antt-core --show NAME` prints `axioms: …`. Per module: `rests_on`.
  - Only *names* are tracked, not statements. A changed axiom statement keeps the same name.
- **Cache:** it is trusted. For generated theorem files, use a fresh absolute `ANTT_CACHE_DIR` per run, seeded only
  with checked files of trusted libraries (as `rattle/bazel/check_antt.sh` does), or use `--no-cache`. Recheck
  verdicts of record with `antt-core`.

---

## 1. Type theory basics that matter here

### 1.1 Universes, propositions, equality
- There is no `Prop`, and no proof irrelevance. A "proposition" is any type with at most one element up to a path
  (`IsProp`).
  - Contracts therefore live in `Type 0` or `Type ℓ`, with no cumulativity (`antt/docs/primer.md:51-60`;
    "Absent by design", `antt/docs/overview.md:37`).
  - Exception: η at empty types. Any two elements of a data type with no index and no constructor in its block (such
    as `⊥`) are equal by definition, and so are two proofs of `¬ A` (`antt/docs/overview.md:37`).
- Connectives (`skills/antt/SKILL.md` "Habits to drop" table):

  | logic | AnTT |
  |---|---|
  | `∧` | `×`, which is flat (n-ary, fields `.0 .1 .2`) |
  | `∃` | `(x : A) × P x`, or its truncation `∥ … ∥₁` |
  | `∨` | `⊎`, or truncated `∨₁` |
  | `True` | `Unit {0}` |
  | `¬` | `¬` from `Prim`, i.e. `→ ⊥` |
  | `≠` | `≢` (`std.Logic`) |

  Because `×` is flat, a generated `A × B × C` is one triple, not nested pairs (SKILL.md "Slips").
- Equality is the cubical path type `x ≡ y` (`primer.md:53-56`). `refl`, `sym` and `fun_ext` are library
  definitions in `std.Path`. Function extensionality is therefore available as a theorem, which is useful for
  "equivalent spec" proofs.
- Classical logic is opt-in:
  - The axioms are `axiom pub lem {ℓ} : Lem {ℓ}` (`antt/crates/antt-elab/prelude/Axiom.antt:19`) and
    `axiom pub ac` (`Axiom.antt:29`).
  - `BUILT_IN_AXIOMS = ["Prim.Axiom.lem", "Prim.Axiom.ac"]` (`antt/crates/antt-elab/src/session.rs:396`).
  - Rattle always accepts both (`rattle/bazel/check_antt.sh:10`).
- Pattern matching compiles to eliminators, and recursion is structural only. Neither kernel checks termination,
  positivity or coverage, because they are ruled out by construction (`overview.md:55`).

### 1.2 Definitional equality and opacity ("controlled unfolding")
- **Every definition is opaque by default**, even inside its own file (`skills/antt/SKILL.md:117-127`,
  `primer.md:901-944`).
  - A shut call `f x` is stuck, and "two calls are equal when their arguments are" (`primer.md:904`).
  - So `old_f x ≡ new_f x` by `refl` fails unless both are unfolded. Conversely, two different shut functions are
    never convertible.
- The mechanisms:

  | mechanism | effect |
  |---|---|
  | `unfolding f g` (the line directly under a signature) | opens `f` and `g` in that body, never in the signature |
  | `unfold f g in e` | opens them for one expression, signatures included |
  | `abbrev f` | unfolds everywhere |
  | `unfoldable pub f` | lets any module that can name `f` say `unfolding f` |

  Only the declaring module and the modules below it may unfold a plain private or `pub` definition
  (`primer.md:917-918`, `SKILL.md:123`).
- Unfolding a definition also unfolds whatever *its* `unfolding` line names (`primer.md:925`).
- Tactics obey the opacity. "To `omega` and `grind` a shut call is an unknown" (`SKILL.md:119`). This matters
  greatly for counterexamples (§3.3).
- An `abbrev` with an `unfolding` line of its own unfolds only where everything that line names also unfolds
  (`primer.md:916`).
- The kernel is intended to be decidable. Conversion is typed (`overview.md:14`), and its fall-through is "not
  equal", never "equal" (invariant I6, `antt/docs/soundness-ledger.md`).
  - A `refl` that fails is reported as `TypeMismatch`.
  - **A failed conversion does not refute propositional equality.** Never report it as "different", only as
    "not definitionally equal under these unfoldings".

### 1.3 Is there a "conversion check" command?
- **No.** The commands are `check`, `print`, `nf`, `type`, `fmt`, `lsp`, `info`, `tokens`, `report` and
  `interface` (`antt/crates/antt-cli/src/lib.rs:198-239`).
- To ask "are `a` and `b` definitionally equal?", generate:
  ```antt
  eq_test : a ≡ b
  unfolding f g h        -- every definition both sides must open
  eq_test = refl
  ```
  - Exit 0 means convertible.
  - `TypeMismatch` (exit 1) means not convertible under those unfoldings.
  - `ResourceLimit` (exit 3) means unknown.
  - The refusal shows "the two types being compared" and where they differ (`primer.md:1013-1017`).
- **A syntactic alternative** is content hashes (§2.5). Equal hashes over the whole transitive closure imply
  identical elaborated terms, which is stronger than conversion. Unequal hashes say nothing.

---

## 2. Modules, libraries, mounts, identity

### 2.1 Libraries and modules
- **A library** is a folder holding `antt-project.json` plus `src/`. Its root module is `src/Lib.antt` and carries
  the library's name (`antt/docs/packaging.md:281-300`).
  - A file becomes a module only if its parent's header has `mod X` or `pub mod X`. A file that no `mod` line
    reaches is refused as `NoModule`, exit 2 (`packaging.md:304-307`, `:371`).
- **Project file keys** (`packaging.md:340-352`): `"name"` (one segment), `"src"`, `"mounts": {path: folder}`,
  `"native-extensions"`, `"axioms"`, `"edition"`.
  - "Libraries have no versions" (`packaging.md:283`).
  - There is no manifest-free mode (`packaging.md:369-371`).
- **A scratch file** needs an `antt-project.json` of `{"name": "scratch", "src": "."}` and either a `Lib.antt` that
  says `mod X`, or the file itself named `Lib.antt` (`packaging.md:373-374`, `primer.md:118-119`).
  - Mount dependencies under `"mounts"`.
  - Add `"native-extensions": ["nat"]` for `omega`, `grind` and `grind_qf` (`primer.md:120-123`).
- **Imports:** `from M use a, b`, `use M`, whole paths `lib.Mod.name`, and `package.` to bypass shadowing
  (`primer.md:763-797`).
- **Strict dependencies:** a file may import only its own library and the libraries its project file mounts,
  nothing transitive (`packaging.md:337-340`).

### 2.2 Mounts and names
- `"mounts": {"Rattle.c.specs": "../c-specs"}` places the library in that folder at that path in the *mounting
  library's* tree. Each library has a tree of its own (`packaging.md:312-321`).
- **"A library keeps one name, by which kernel items, checked files and reports know its modules. Where it is
  mounted at another path, a text can't write that name, and AnTT prints the path. So one path can mean two
  modules in two libraries"** (`packaging.md:317-319`).
- "A module has ONE name, `<library>.<Module>`, in every session that meets it … in kernel names, messages,
  reports and the cache" (`packaging.md:358`).
- "A library is its folder … reached by two ways it is one library, and **two folders that give one name are
  refused**" (`packaging.md:345`). Also: "library names are unique among those visible from any one library"
  (`packaging.md:378`).
- Kernel names: "kernel names carry the module's name, so same-named declarations of two siblings coexist"
  (`antt/docs/tooling.md`, "Checking a library", the bullet "Verdicts are the per-file ones").

### 2.3 How Rattle names its AnTT code
- **Logic libraries** are ordinary AnTT libraries: `RattleLanguage`, `RattleSpecs`, `RattleGenerated`, … For
  example, `rattle/logic/generated/antt-project.json` has name `RattleGenerated` and contains
  `src/Prelude.antt`, so `RattleGenerated.Prelude` is a plain library module.
  - `rattle/bazel/BUILD.bazel:36-86` groups them into `compiler_logic` and `stated_logic`. The comment at line 58:
    "What a verdict and a contract are stated with. The compiler accepts no others, and editing one rebuilds it."
  - The bundled AnTT libraries are mounted as `std`, `native`, `collections`, `seplogic` and `reals`
    (`BUILD.bazel:39-42,81`).
- **Crate specs** are named `Rattle.<crate>.specs.<Module>`; generated types are `Rattle.<crate>.types.<Owner>`.
  - `rattle/compiler/proving/descriptions/src/positions.rt:66` builds `"Rattle.{krate}.types.{owner}"`.
  - `rattle/compiler/proving/prover/src/contracts/owed.rt:705` replaces `specs.` with `Rattle.{krate}.specs.`.
  - The crate's own generated modules are `Rattle.<crate>.crate.*`
    (`prover/src/generated/skeletons.rt:136`, `theorem/assembly.rt:177`).
  - **The name carries no revision.**
- **Plain `antt` cannot check crate specs as they stand**, because the compiler synthesizes `types`.
  - `rattle/bootstrap/mounts/README.md:3`: "A crate's specs normally check only with the compiler, which makes
    their `types` from its source."
  - `bootstrap/mounts/generate.sh` builds standalone stand-ins:
    - For each crate it writes a library named `Mounted_<crate>`, mounted at itself as `"Rattle.<crate>": "."`
      (`generate.sh:143`).
    - It symlinks the needed `specs/*.antt` files (`generate.sh:123-134`).
    - It translates types and constants from `.rt` with awk (`generate.sh:61-74`, `types.awk`), with hand-written
      stand-ins under `stand-ins/`.
    - It mounts other crates' `Rattle.<x>` at `../<x>` and logic libraries by name (`generate.sh:144-151`).
    - It enables `"native-extensions": ["nat","char","string"]` (`generate.sh:152`).
  - README line 11: "**Nothing checks that these types agree with the compiler's**."
  - This is a working precedent for running plain `antt` on crate specs. Its fidelity is unverified.
- **A precedent for renaming a crate** to keep two copies apart:
  `rattle/compiler/proving/statements/tests/check/src/cases.rt:189-190` does
  `source.replace("Rattle.app.", format!("Rattle.{name}."))` because "Summaries outlast their crate, so each
  section needs ids of its own."
- **Rattle guards name identity with library content hashes:**
  - `rattle/bazel/hash_library.sh` prints `NAME SHA256 PATHS…`. The hash is SHA-256 over an 8-byte
    little-endian length prefix followed by each file's bytes and a NUL (`hash_library.sh:15-25`).
  - `rattle/compiler/proving/known-logic/src/lib.rt` (header): "Keeps all the steps of a build in one logic, since
    another could change what a name means".
  - It holds AnTT to those bytes through `Project::hold_folder` (`rattle/compiler/antt-facade/src/project.rs:122-129`:
    "Fails the check if antt finds that library's folder otherwise").
  - `rattle/bazel/logic.bzl:35-36` refuses two logic libraries with one name.
  - Reuse the hash list as the identity of a revision's logic.

### 2.4 Can two revisions coexist? (critical for the diff tool)
- **Same library name: no.** Two folders with one name are refused (`packaging.md:345`), and the cache file name is
  `<library>.<module>.oantt` (`lib.rs:156`; see §5).
- **Different library names: yes.** For example, make copies named `OldFoo` and `NewFoo`, each mounting itself at
  `Rattle.foo` the way `generate.sh` does, and let a diff library mount both at different paths (`Old`, `New`).
  - Each copy's own text still resolves `Rattle.foo.…` through its own mounts. Mount resolution is decided "by the
    IMPORTING library's own file alone" (`packaging.md:356`).
  - Kernel names become `OldFoo.specs.X.f` and `NewFoo.specs.X.f`.
  - Every *transitively changed* library must also be renamed. If old and new depend on different revisions of
    `Rattle.bar`, both `bar` copies need distinct names, or the session is refused.
- **The catch: data and record types are nominal.**
  - "Records (nominal)" (`antt/docs/surface-syntax.md:180`). Kernel references are by global name: `(data D ℓ…)`,
    `(record R ℓ…)`, `(con D.c …)` (`antt/docs/listing.md`; `packaging.md:469` describes the listing).
  - So `OldFoo.types.S` and `NewFoo.types.S` are *different types*, even when their text is identical.
  - A theorem `(x : OldS) → old.requires x → new.requires x` does not typecheck. The two predicates must range over
    one shared type, or over an explicit isomorphism.
  - **Implication for the design:** rename only the *spec-definition* modules (requires/ensures helpers) and keep
    the types and logic libraries shared.
    - This is easy when types are unchanged.
    - When types changed, the result is "unknown: types changed", or the tool needs a translation.
  - [INFERENCE] A simpler construction is to emit a single generated module that inlines the transitive closure of
    both revisions' spec definitions under prefixed names (`old_requires_f`, `new_requires_f`) over one shared types
    library. This avoids library renaming but needs a faithful renamer.
- **Opacity across libraries:** a generated theorem module in a third library can unfold only `abbrev pub` and
  `unfoldable pub` definitions (`SKILL.md:123`). Specs whose predicates are plain `pub` or private definitions
  cannot be opened from the diff module, so `omega`/`grind` see them as unknowns.
  - Options:
    - a) The rewritten copies mark spec definitions `unfoldable pub`. [INFERENCE] This may trigger `Scope` errors
      such as "private in a `pub` signature", which the tool must handle.
    - b) Place generated modules *below* the spec module with a `mod` line inserted into the copy's header.
  - Under b), a child of `New` cannot unfold `Old`'s private definitions, so cross-revision theorems still need a).

### 2.5 Identity of definitions: names and hashes
- The kernel identifies items **by name**. Hashes are computed outside the kernel (`antt/docs/export-format.md:5-6`,
  `:14`):
  - "A name inside a message is only a name: no digest covers what the item named IS, so replacing an item whole
    leaves its dependents' digests valid."
  - "A definition's own NAME is in neither of its digests."
- **`antt report FILE|DIR`** gives each declaration `kernel` = {`item`, `name`, `interface_hash`, `body_hash`,
  `auxiliaries`} and `depends_on` (the kernel names of directly mentioned items)
  (`antt/docs/elaborator/s7-report-and-formatter.md:174-200`; `tooling.md:123`).
  - Rules a consumer must respect (`s7…md:199`):
    - "with every reference hashed by the referenced item's NAME. It does not move when something it names gets
      another body."
    - "compare only under one `antt.kernel_build`".
    - The transitive closure "is the consumer's to take" (`s7…md:197`).
  - `depends_on` lists what the term *names*, not what checking unfolded. A `refl` proof names nothing of what it
    unfolds (`s7…md:197`).
  - Data and record declarations have a single hash. A definition has an interface hash (its type) and a body hash.
- **`antt-core --show NAME --hashes FOLDER`** prints `-- content hash of NAME: …` for the statement and everything
  it mentions (`antt/docs/core-checker.md:32`).
- **A cheap diff pass that works today:**
  1. Run `antt report DIR` on the old tree and on the new tree in **separate sessions, under original names**, with
     the same antt build.
  2. Per kernel name, compare `interface_hash` and `body_hash` over the closure of `depends_on`.
  3. If everything is equal, the elaborated terms are identical: **equivalent**, with no proof needed.
  - Renaming libraries changes every hash, because names are hashed. Never compare hashes across renamed copies.

---

## 3. Tactics and automation for deciding implications

All tactics are terms: `omega`, `grind (lemma, h)` and so on, written where a proof is expected. They read the
hypotheses in scope; `only (…)` restricts them to the list (`SKILL.md:179-182`).

### 3.1 What each decides
- **`omega`** does linear arithmetic over *native* ℕ (`Prim.Native.Nat`) and needs the `nat` extension
  (`antt/docs/primer-tactics.md:532-618`, `primer.md:1027-1100`).
  - It reads `≤ < ≡ ≢`, `¬(a ≤ b)`, `¬(a < b)` and `⊥`; records, pairs and functions of these; and `⊎` among the
    hypotheses and in the goal.
  - It handles `+`, numerals, scalar multiples, `-`, `pred`, `min`, `max`, and `/` and `%` (mostly bounds only).
  - Products are atoms; it multiplies out up to 64 monomials.
  - "It decides such goals … as far as its steps go" (`primer.md:1050`).
  - It does **not** read unary `std.Nat`, `std.Int`'s ℤ, or `∨₁`. `native.Int` needs `omega linear`
    (`primer.md:1085-1088`).
- **`grind`** combines arithmetic, congruence, case splits, lemma instantiation (e-matching on listed lemmas) and
  opening truncations (`primer-tactics.md:619-688`).
  - No induction. "Last of all it unrolls a recursion once."
  - It may *invent data* for fields ("may make up data", `SKILL.md:170`).
- **`grind_qf`** is the quantifier-free decision procedure: "equations, constructors, cases and linear arithmetic on
  the native ℕ together. A stuck call is an unknown" (`primer-tactics.md:690-711`).
  - Hypotheses with variables are not instantiated, except at the goal's own binders.
  - It is best for code that branches on `Bool`, enums and `Option`.
- Others: `cc` (congruence closure), `simp` and `rw` (rewriting by an explicit list), `search` (backward chaining),
  `hlevel`, `first_of (…)` (`primer-tactics.md:1-35`).
- **No `decide`, `linarith` or `ring` tactics** (`primer.md:67`, `:1027`). Ring and field solvers are AnTT functions
  in `antt/lib/solver`. Decidability is available as functions into `Dec` (`dec_le`, `dec_lt`, `ℕ_discrete` in
  `native.Decide`) and Bool tests (`leb`, `ltb`, `eqb` in `native.Bool`) (`SKILL.md` "Two kinds of ℕ").
- **Opacity again:** a definition that is not unfolded is an atom. The generated theorem must carry an `unfolding`
  line for every spec helper, or the tactic proves less and refutes spuriously. When a tactic fails and the goal
  names a shut definition, AnTT itself retries with an `unfolding` line and adds a note
  (`primer-tactics.md:610-611`, `:681-682`). The tool should still write the line explicitly.

### 3.2 Limits, and how a failure says which kind it is
- **Declaration-level limits** are deterministic step counts: "Every declaration's elaboration and kernel check run
  under a deterministic limit, fifty million steps by default" (`primer.md:1011`).
  - Steps are counted the same on every machine and in every run (`antt/docs/slow-checks.md:33`).
  - `--step-limit N` (and `--memory-limit`, `--arena-nodes`, `--process-memory`) are listed in the table at
    `slow-checks.md:35-49`.
  - Exceeding one gives `ResourceLimit`, exit 3: "says nothing against the text" (`SKILL.md:235`).
  - Changing the step limit re-checks every import (`primer.md:1012`).
- **Tactic-level limits:**
  - Each call has 10,000,000 steps by default (`slow-checks.md:44`), changed only by `steps n` at the end of the
    call, not by a flag.
  - `grind_qf`'s search has 4,000,000 steps (`primer-tactics.md:707`).
  - `omega` first tries the nearest 64 atoms, 128 facts and 24 splits, then everything for 1,000,000 steps
    (`primer-tactics.md:546-547`).
  - `grind` allows 600 case splits and a split depth of 60 (`primer-tactics.md:685`).
  - Hitting one of these is a *refusal of the declaration* (`TacticRefused`, exit 1), **not** exit 3. The tool must
    read the finding's class (§3.4) to know it was a limit.
- **Verdict words** (`antt/crates/antt-cli/src/lib.rs:159`): `accepted | accepted:with-axioms | accepted:with-holes |
  rejected:user | rejected:elaborator-bug | out-of-memory | out-of-stack | memory-limit | step-limit |
  body-not-handed | no-module`.
- **Exit statuses** (same line):

  | status | meaning |
  |---|---|
  | 0 | accepted, including with axioms, and with holes under `--allow-holes` |
  | 1 | `rejected:user` |
  | 2 | wrong call, unreadable file, or `no-module` |
  | 3 | "could not tell": the four limit verdicts, `body-not-handed`, `rejected:elaborator-bug` |

- There is **no wall-clock timeout** in AnTT. The tool must impose one externally (kill the process) and map it to
  "unknown".

### 3.3 Counterexamples: what is printed, and when it is real
- **`omega`**, code `omega-goal-does-not-follow`, class `NothingFound`
  (`antt/crates/antt-elab/src/elab/forms/omega.rs:18`, wording at `:563-629`;
  `antt/docs/elaborator/codes/tactic-omega.md:11`).
  - Text: ``"`omega`: the goal does not follow from what it read. All of that holds, and the goal fails, at `x` = 3,
    `y` = 0"``.
  - Variants of the text:
    - "…, and 0 for every other atom"
    - "…: it has no unknown, and computes to `9 ≤ 5`" (closed goal)
    - "These values may be no real counterexample: `omega` takes `f x` for a number of its own, and may not know
      how it depends on `x`" (the `untied` field)
  - Caveats (`primer-tactics.md:599-609`):
    - Values are **of atoms**. Atoms include stuck calls and products.
    - If it left hypotheses out at a bound, it says so, and the values may break those.
    - "Over products and powers they may be no real counterexample" (`primer.md:1053`).
- **`grind`**, code `grind-goal-fails`, class `NothingFound`
  (`antt/crates/antt-elab/src/elab/forms/grind/told.rs:19-22`, `:285-300`; `codes/tactic-grind.md:11`).
  - "**The kernel has checked that the hypotheses hold, and the goal fails, at closed values for all the
    variables**".
  - Text: ``"`grind`: the goal does not follow[ as it is posed here, where nothing but the type is known of
    `rec_call`]. The hypotheses hold, and …"``.
  - `unnamed` lists terms that are known only by their type, such as recursive-call results. "A true statement can
    get it" (`primer-tactics.md:678-680`).
  - This is the strongest counterexample available. It is real for the *posed* goal: opaque calls are free.
- **`grind_qf`**, code `grind-qf-not-from-the-facts`, class `NothingFound`.
  - "fails at these values, if nothing more is known of the terms that are named" (`codes/tactic-grind.md`). This is
    relative to unknowns.
  - `grind-qf-beyond-the-fragment` (`TacticRefused`) says "finds no proof, but the goal may hold" (`told.rs:345`).
    **Not** a refutation.
- **Not counterexamples:**
  - `grind-not-looked-into`: "Any values that it shows may not respect what it did not look into: no
    counterexample" (`codes/tactic-grind.md`).
  - `grind-count-met`, `omega-reading-stopped`, `omega-solving-stopped` and `omega-goal-has-too-many-parts`: all
    class `BoundMet`, "so the goal may hold" (`told.rs:269-274`).
  - Under `only (…)` with variables in scope, grind and grind_qf "check no values: the refusal says that no proof
    was found, not that the goal does not follow" (`primer-tactics.md:696`). **Don't use `only` when you want
    counterexamples.**
  - Under `first_of`, `omega` drops the `untied` and `closed` caveats (`primer-tactics.md:609`). Don't wrap calls in
    `first_of` when you want diagnostics.

### 3.4 Machine-readable results
- `antt report FILE.antt` gives one JSON document (`tooling.md:109-122`;
  `s7-report-and-formatter.md` §7.1).
  - Each declaration has a `status`: `admitted | axiom | has-holes | unsolved | rejected | skipped`
    (`s7…md:32`), its steps, and its errors.
- Each error carries **`matter`** (`antt/crates/antt-elab/src/report.rs:3209-3235`).
  - It has a `code`, which "is never renamed" (the stable key).
  - Tactic findings also carry `class`, `tactic` and `found` (the variant's fields).
  - Terms appear as `{"term": k}`, indexes into the error's `terms` array.
  - So `fails_at[i] = {atom: {term:k}, value: "3"}`. Signed numbers are decimal strings.
  - The class vocabulary is shared across tactics (`codes/README.md:65`). Use `class ∈ {BoundMet}` for "limit" and
    `NothingFound` together with the codes above for "refuted".
  - The cap is `MATTER_CAP` = 16 KiB. Lists are truncated, with `"cut": true` (`report.rs:3209`, `:3228-3230`).
- Every code, its meaning and its fields are catalogued in `antt/docs/elaborator/codes/*.md`, which is generated
  from source.
- `antt info --json FILE:L:C` gives per-position diagnostics (`tooling.md` "What exists").

### 3.5 Evaluation and bounded checking
- **`antt nf FILE NAME`** computes the normal form of `NAME`.
  - It unfolds abstract definitions too (`lib.rs:207-209`).
  - Proofs are left as written unless `--proofs` is given (`tooling.md:107`).
  - Past 1 MiB, only a prefix is printed, with exit 3, unless `--whole` is given (`lib.rs` FLAGS `--whole`).
- **The result is kernel-confirmed**: "computed by the elaborator's evaluator, and given out only after the kernel
  has judged the definition equal to the result" (`antt/docs/what-accepted-says.md:7`).
- Exit 0 from `nf`, `type` or `print` "says only that it was printed: `antt check` says whether the file is
  accepted" (`lib.rs:419-421`).
- **Bounded testing:** emit `probe_k : Bool; unfolding …; probe_k = <decide old.requires at input k>` and run
  `nf`. Or emit `t_k : P a ≡ …` proved by `refl`: closed native arithmetic computes, e.g.
  `2 * 3 + 1 ≡ 7` by `refl` (`SKILL.md` ℕ table).
  - Caveats:
    - Terms that use `lem` or `ac` do not compute; canonicity fails over axioms (soundness-ledger I11).
    - Native operations on non-literals are stuck (`tooling.md` `--allow-native-ext` section).
    - Large unary numbers are slow.
- A concrete refutation can be stated *as a theorem*: `cex : ¬ (old.requires a → new.requires a)`. That turns a
  tactic's (or a fuzzer's) counterexample into a kernel-checked witness. [INFERENCE] `refl`, `grind` or `omega` at
  closed values should discharge it when the predicates compute.

---

## 4. Axioms and the trusted base

### 4.1 Declaring and accepting
- An axiom is `axiom f : T`: a name, a type and no definition (`primer.md:62-64`). The kernel admits it through
  `add_assumed_definition` (soundness-ledger I1, I11).
- **Acceptance is by whole name**, from the project's `"axioms": ["lib.M.f"]` or `--allow-axioms NAME,…`
  (`tooling.md:569-575`).
  - `--allow-axioms` is taken only by `check`, `report` and `interface` (`lib.rs:5793`).
  - The dependencies' project files are **not** consulted (`tooling.md:571`).
  - An unlisted axiom that is declared or rested on gives `rejected:user`, exit 1, and an `AxiomNotAccepted` line
    (`tooling.md:572`).
- When accepted, the verdict is `accepted:with-axioms`. `antt check` "ends with a line for each axiom that what was
  checked declares or rests on", and `antt report` has `"axioms"` (`tooling.md:558`; `lib.rs:159`).
  - `axioms_reached` lists axioms imported but not rested on.
  - `axioms_only_in_dependencies` covers outside dependencies (`tooling.md:341`, `:574`).
- **Only names are tracked**: "The list has names and no statements: an accepted axiom whose type changes stays
  accepted" (`what-accepted-says.md:9`). Without `--recheck-links`, "an axiom is trusted by its name"
  (`overview.md:58`).
  - The B tool must diff axiom **statements** itself: hash them, or print them with
    `antt print --standalone` / `antt-core --show`.
- `Ac` implies `Lem`, so a proof by `ac` lists `ac` alone (`what-accepted-says.md:9`).
- Rattle's Bazel gate (`rattle/bazel/check_antt.sh:31-40`) strips every accepted name from all project files and
  fails if any other `"axioms"` remains. Crates pass `--axiom NAME` (`rattle/bazel/proofs.bzl` `axiom_words`), and
  "A crate still has to list those that it uses" (`proofs.bzl` `rattle_logic` docstring).

### 4.2 Querying which axioms a theorem depends on
- **Per module:** `rests_on` in the report and in `antt print --json X.oantt` (`tooling.md:452`;
  `s7…md` line 115 of the module entry).
  - The report's `"axioms"` is per *file*. For a per-theorem answer, put one theorem per module, or use the next
    option.
- **Per theorem:** `antt-core --show NAME --allow-axioms A,B --allow-native-ext nat,char,string FOLDER` prints the
  statement's whole closure, then a final line
  `-- it rests on N other items; items that took an answer from native code: K; axioms: lem, …`
  (`antt/crates/antt-core/src/shown.rs:224-229`; `core-checker.md:30-31`).
- **Per item** in a checked file: `shows`/`reads` entries of kind `rests-on` give "`hash` of the axioms that the
  item is or rests on" (`tooling.md:468`). This is a hash, not names.
- **Alternatively**, close `depends_on` over the per-module reports. Any reached declaration with `status: axiom`
  is an axiom.

### 4.3 Trusted base (what a "yes" rests on)
From `antt/README.md` "Trusted base" and `overview.md` "What a verdict rests on":
- the main kernel (`kernels/judge`, about 17k lines, "days old");
- the code that hands terms to the kernel;
- the cache, if used;
- enabled native extensions;
- `num-bigint`, `mimalloc`, `libc`, and the Rust toolchain;
- the elaborator, for "this text means this term" (about 410k lines).

Further points:
- `antt-core` rechecks with the **proved kernel**. A Lean theorem says it accepts no proof of ⊥ that rests on no
  axiom; the proof is unpublished (`core-checker.md:1-6`, `overview.md:12`).
- Honest risk record (`overview.md:79-80`): 31 "false statement was checked" cases since August, 21 of them over the
  cache and 5 by the elaborator; 167 cases of "text meant another term".
- **For the B tool:** the elaborator decides which statement is proved. Surface `antt print --standalone FILE NAME`
  (the kernel term and its whole closure) for human audit of frozen obligations (`primer.md:331-333`, `SKILL.md:35`).
- "A fault in the elaborator or a tactic cannot get an ill-typed term past a sound kernel … but it can change which
  statement is proved" (`overview.md:56`).

---

## 5. Caching

- **Location** (`lib.rs:155`, `:5480-5512`): `$ANTT_CACHE_DIR` if it is absolute. Otherwise
  `$XDG_CACHE_HOME/antt`, else `~/.cache/antt`. A relative or empty value is ignored with a note.
- **It is trusted** (`what-accepted-says.md:11-13`; `lib.rs:152-154`):
  - A module whose source, imports and build are unchanged is loaded from `<library>.<module>.oantt` and **not
    re-checked by the kernel**.
  - Unchanged declaration groups are installed from per-declaration "record packs" on trust, even inside the file
    being checked.
  - "Whoever can write to the directory is taken at their word" (`lib.rs:156`).
- **Keys:**
  - the kernel build id ("antt goes by the build id the linker wrote"; `antt report` prints `antt.kernel_build`,
    `lib.rs:4005`);
  - the module's source sha256 and its content hash (`packaging.md:454`);
  - the step limit, memory limit and arena size it was checked under (`lib.rs:166-167`).
  - Files are named by library and module "wherever the module's source lies". Two trees with different texts of the
    same module thrash each other but stay correct (`lib.rs:156`).
- **Known stale yeses:** 84 cases of "the cache gave a stale yes", 21 still open (`overview.md:80`).
  - The advice: "For a verdict of record, use an empty cache folder of its own (`ANTT_CACHE_DIR`, an absolute path;
    **never a folder that holds sources, since a check deletes there**), or `--no-cache`" (`overview.md:58`).
- **`--no-cache`** reads and writes nothing and elaborates everything, imports included. It is costlier
  (`lib.rs` FLAGS, `primer.md:131-132`).
- **Interfaces** (`--interfaces`, `--recheck-links`, `.iantt`) are another trusted cache. Interfaces "from different
  builds … can prove ⊥ together" (`overview.md:58`). Avoid them for diff verdicts.
- **Rattle's pattern** (`rattle/bazel/check_antt.sh:42-48`): make a fresh `mktemp -d` cache, symlink the dependency
  libraries' checked `.oantt` files into it (trusted, built by Bazel), and run
  `ANTT_CACHE_DIR=$work/cache antt check -j N folder/src`.
  - `proofs.bzl` `_run_step`: "antt trusts the cache beside a step's output. Declaring it has Bazel empty it first."
  - Library identity is `hash_library.sh`'s SHA-256 lines (`rattle/bazel/logic.bzl:44-56`).
- **Avoiding stale reuse for generated theorem files:**
  - Use one fresh absolute `ANTT_CACHE_DIR` per diff run, never containing sources. Seed it only with checked files
    of the frozen, trusted logic, keyed by the hash list.
  - Give every generated module a run-unique library name, or delete the directory afterwards.
  - For a published verdict, re-run with `--no-cache`, or follow the `antt-core` recipe (§6e).
  - Pin the antt build, and record `antt.kernel_build` in the diff output.

---

## 6. Exact CLI invocations

All forms are from `lib.rs:144-150` (usage text). FILE must be a module of a library (§2.1).

```sh
export ANTT_CACHE_DIR=$(mktemp -d)        # absolute, fresh

# (a) check a file / a whole library (exit 0/1/2/3)
antt check [--step-limit N] [--allow-axioms A,B] [--allow-native-ext nat,char,string] [--no-cache] FILE.antt
antt check -j 8 DIR                       # DIR = project folder, library src root, or folder below it
antt report FILE.antt  > r.json           # same check, one JSON doc: verdict, per-decl status, errors.matter, kernel hashes, depends_on, axioms, trust
antt report --declared DIR > r.json       # library-level; also lists names each module declares

# (b) evaluate
antt nf [--proofs] [--whole] [--shared] FILE NAME       # kernel-confirmed normal form

# (c) print a definition / its type
antt type FILE NAME                       # declared type; NAME may be imported or a whole path (std.List.map)
antt print FILE NAME                      # kernel term (core text), nothing unfolded
antt print --standalone FILE NAME         # + everything it mentions: a .core.antt that checks alone
antt print X.oantt | antt print --json DIR_OR_FILES   # cached module files as listing / JSON (incl. rests_on)
antt info --json FILE:LINE:COL            # type/definition site/diagnostics at a position

# (d) axioms used
antt report FILE.antt | jq '.axioms, .axioms_reached'                   # per file (field names per tooling.md:341)
antt check DIR && antt-core --show Lib.Mod.thm --allow-axioms Prim.Axiom.lem \
     --allow-native-ext nat,char,string "$ANTT_CACHE_DIR"                # per theorem: "... axioms: …" line
antt-core --show NAME --hashes "$ANTT_CACHE_DIR"                       # content hashes of statement closure

# (e) verdict of record (proved kernel, no elaborator)
ANTT_CACHE_DIR=/tmp/empty antt check DIR       # NB a check of one FILE leaves no checked file for antt-core
antt-core [--kernel proved|new|both] --show NAME --allow-axioms … --allow-native-ext … /tmp/empty
```

- `antt-core` reads no project file. Extensions and axioms must be passed as flags (`core-checker.md:39`, `:41`).
- `antt-core` status 0 does **not** mean the project is accepted or that the files match today's source. "So ask
  for the theorem by name, and read its statement" (`core-checker.md` "What it does not say").
- Rattle-side equivalent: `bazel run //PACKAGE:NAME.dev` stands for `antt check --allow-holes`, with a fixed step
  limit (`SKILL.md:37`).

---

## 7. Implications for the semantic-diff / replacement tool

### 7.1 Extension points
1. **The obligation generator** should emit one AnTT module per diff, inside a scratch project whose
   `antt-project.json` mounts the frozen logic and both revisions' spec libraries.
   - Write one theorem per relation per function, so each gets its own `status` in `antt report`. A rejected
     declaration does not stop independent ones; dependents are `skipped` with `depends_on_unadmitted`.
   - Theorem shapes:
     - `pre_relaxed_f : (x : T) → Old.req_f x → New.req_f x`
     - `post_kept_f : (x : T) (r : R) → Old.req_f x → New.ens_f x r → Old.ens_f x r`
     - the converses, to classify a change as strengthened or weakened.
   - Each theorem gets `unfolding <closure of spec helpers>`, and a proof term from a fixed portfolio:
     `grind_qf`, `omega`, `grind`. Use **separate declarations per tactic** rather than `first_of`, which suppresses
     diagnostics (§3.3).
2. **Result classification** reads `antt report` JSON:

   | observed | classification |
   |---|---|
   | `status: admitted` and file-level `axioms` = ∅ | **proved** |
   | `admitted` with axioms | proved, relative to the listed axioms (report them) |
   | error `matter.code ∈ {grind-goal-fails}` | **refuted**, kernel-checked values; caveat if `unnamed` ≠ [] |
   | `omega-goal-does-not-follow` without `untied` | refuted modulo atoms; real only if every atom is a variable |
   | `grind-qf-not-from-the-facts` | refuted relative to the listed unknowns |
   | `class == BoundMet`, `ResourceLimit`, exit 3, or the external timeout | **unknown (limit)** |
   | everything else | **unknown** |

   - Then **confirm** a refutation by generating `cex : ¬ (…)` at the concrete values and checking it (§3.5).
     That is the only way to turn "values" into a kernel-checked counterexample for opaque or atom-ridden goals.
3. **Bounded checker:** `antt nf` over generated Bool probes, or `refl` theorems at concrete inputs, for spec
   predicates that compute (§3.5).
4. **Structural fast path:** run `antt report` on the old and new trees separately, under one `kernel_build`, and
   compare `kernel.interface_hash`/`body_hash` over the `depends_on` closure. All equal means **equivalent** with no
   theorem needed (§2.5). Works for contracts, spec definitions and axioms (an axiom's interface hash is its
   statement).
5. **Axiom and trust surfacing (B):**
   - Diff the per-theorem `axioms:` line from `antt-core --show`, the module `rests_on`, the project `"axioms"`
     lists, and **axiom statement hashes** (names alone are not enough, §4.1).
   - Also diff `trust.native_extensions`, `assumed` (holes) and `on_trust_by_module` from `antt report`
     (`tooling.md:360`).
   - Refuse `accepted:with-holes`, and never pass `--allow-holes`.
6. **Freezing obligations (B):**
   - Store the original theorem statements as `antt print --standalone` core text, plus the logic hash list
     (`hash_library.sh` format) and `antt.kernel_build`.
   - Re-check the candidate against the frozen core text with `antt-core`, which needs the candidate's checked
     `.oantt` files (`core-checker.md` "Inputs": a `.core.antt` must follow the modules it uses).
7. **Embedding instead of the CLI:**
   - AnTT is a Rust library. `antt_elab::session`, `report::kernel_views`, `report::library_kernel_views` and the
     plugin API (`crates/antt-elab/src/plugin.rs`) are all available (`s7…md:176`, `README.md` "Embedding").
   - Rattle already embeds it through `rattle/compiler/antt-facade` (`Project::add_folder`, `hold_folder`,
     `check_whole`).
   - A host can register a plug-in library whose modules come from code (`packaging.md:322-330`). This is a cleaner
     way to inject generated obligations, with no temporary files.

### 7.2 Risks
- **Nominal types across revisions** (§2.4): renamed copies of the type libraries make old and new predicates range
  over different types. Share the type and logic libraries. Declare "unknown/incomparable" when types differ, or
  generate an explicit translation.
- **Opacity across libraries:** a diff module outside the spec's library cannot unfold non-`unfoldable` definitions.
  Tactics then treat them as atoms, which leads to spurious "does not follow" values and missed proofs. Unfold
  explicitly, and mark copies `unfoldable pub` if needed.
- **Plain antt cannot load crate specs** without the compiler's generated `Rattle.<crate>.types`.
  `bootstrap/mounts/generate.sh` stand-ins are unchecked against the compiler (README line 11). A sound tool should
  run inside the compiler's AnTT host, or obtain the generated `types` modules from the build.
- **Timeout vs refutation:**
  - Tactic limits come back as exit 1 (`TacticRefused`, class `BoundMet`), not exit 3. Classify by class and code,
    never by exit status alone.
  - Conversion failure (`TypeMismatch` on `refl`) is not refutation.
  - `grind-not-looked-into` values are explicitly "no counterexample".
- **Counterexample fidelity:** omega's values are over atoms, may omit hypotheses at a bound, and are not real over
  products and powers. grind's values are kernel-checked only for "the goal as posed". Confirm by a `¬` theorem.
- **Cache staleness:** this is the largest documented source of false yeses (21 of 31). Use a fresh cache per run,
  avoid interfaces, and use `--no-cache` or `antt-core` for records.
- **Elaborator risk:** "which statement is proved" depends on the elaborator. Show users `antt print --standalone`
  of the frozen obligations. Hashes and kernel terms are the ground truth for "the spec did not change".
- **Hashes are name-based:** equal statement hashes can hide a changed callee. Always take the transitive closure.
  Hashes also move across antt builds; pin `kernel_build`.
- **Axioms by name:** an axiom whose statement changed but whose name stayed the same is silently accepted. Hash its
  statement.
- **Holes and `--allow-holes`** admit definitions by their signature. They must never count as proved. The
  `.dev` Bazel target runs under `--allow-holes` (`SKILL.md:37`), so do not reuse it for verdicts.
- **Determinism:** verdicts do not depend on `-j`, except at arena or memory edges (`lib.rs:170`). The step limit is
  part of the cache key: always pass the same `--step-limit`.

### 7.3 Open questions
1. Are Rattle's `requires`/`ensures` predicates emitted as definitions with stable kernel names (for example
   `Rattle.<crate>.crate.*`), and are their helper definitions `unfoldable pub`? This decides whether a diff module
   can unfold them. (Ask SrcLogicContracts / SrcFrontendCli.)
2. Can the compiler emit `Rattle.<crate>.types` for an *old* revision into a folder, so that plain `antt` can load
   both revisions without `generate.sh` stand-ins?
3. Does `antt report` on a scratch FILE give enough per-theorem axiom information, or must the tool run `antt check
   DIR` plus `antt-core --show` per theorem, which costs one session per theorem? [INFERENCE] One theorem per module
   with the module-level `rests_on` is probably the cheapest.
4. Can a renamed copy (`OldFoo` mounted at `Rattle.foo`) coexist with the unrenamed `Mounted_foo` stand-in
   libraries of other crates that mount `Rattle.foo` at `../foo`? Mount paths are per library, but "Where a mount
   meets a child that another library declares … the session is refused" (`packaging.md:320`). This needs an
   experiment once `antt` is built.
5. Do `grind_qf`'s counterexample values carry enough structure (`TermAt.value` as `ShownTerm`) to rebuild AnTT
   terms for the `¬` confirmation theorem automatically, or must they be re-parsed from text?
   `report.rs:3216` suggests that terms come as printed strings in `terms[]`. [INFERENCE] They should re-parse,
   since printing aims to read back.
6. How expensive is it to load Rattle's whole logic (about 182k items, `overview.md:70`) per diff run when the cache
   is seeded from Bazel's checked folders versus `--no-cache`? It cannot be measured until the bootstrap produces
   `antt`.
