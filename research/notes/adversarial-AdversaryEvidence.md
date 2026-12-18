# Adversarial review of `follows`: evidence, the driver's parsing, canaries, pins and exit status

Reviewer: AdversaryEvidence. Every case is a pair of crates under
`rattle/build/follows/adv/AdversaryEvidence/<case>/{old,new}`. Each crate is named `x` and proves on its own with
`bazel build`. Each was run as `tools/follows/follows.sh //build/follows/adv/AdversaryEvidence/<case>/old:x
//build/follows/adv/AdversaryEvidence/<case>/new:x` from `rattle/`. The outputs below are copied from those runs.

## Summary

| # | Attack | Result | Class |
|---|---|---|---|
| 1 | Old public function written by `macro_rules!` | it is never listed; `exit 0` | **CRITICAL** |
| 2 | `root` outside `src/` in BUILD | no functions are found; "Every old contract follows", `exit 0` | **CRITICAL** |
| 3 | Two different dependency packages that both build a crate named `d` | "each follows from the other", `exit 0` | **CRITICAL** |
| 4 | `lemmas/` read by a clause through a ghost import | "each follows from the other", `exit 0` | **CRITICAL** (AdversaryMeaning E/D found this too) |
| 5 | Unconfined crate: `#![dialect(Rust)]` root, and new's `main` has no clause | "each follows from the other", `exit 0`, though new's `same` does IO and a confined caller breaks | **CRITICAL** (missed IO/effect change) |
| 6 | New calls a dependency function in a module that the dependency's BUILD lists as `unproved` | "each follows from the other", `exit 0` | **CRITICAL** (missed unproved-code assumption) |
| 7 | `rattle_library(name = "x", axioms = [...])` written on one line | the axiom isn't seen; `exit 0` | **CRITICAL** (missed axiom) |
| 8 | One-line `proved = False`, plus a genrule in `srcs` that prints fake canary errors | "each follows from the other", "fixes the result", `exit 0`, and nothing is proved | **CRITICAL** (hostile BUILD; driver misparse) |
| 9 | Prefix-scoped tactic (`restated-same-default_tactic`) in new's proofs | VACUOUS missed: "new is stronger", `exit 0` | wrong report: vacuity hidden, though "follows" is still true |
| 10 | Two functions named `get`, in different modules | "fixes the result" printed for a contract that leaves the result open | wrong report (pins) |
| 11 | Function named `uses` (AnTT name `restated-uses-item-1`) | UNKNOWN for every function in that round, blamed on "the implementation's own proofs" | usability |
| 12 | `proved = False` on one line, without the genrule | VACUOUS ("requires returns can't hold") | acceptable result, misleading reason |
| 13 | `root` override on one side only | the reason says "only the authority's crate has `#![targets]`" and also "only the implementation's crate has" | usability (the two directions' role words are mixed) |
| 14 | Hand answer `pub restated-same-returns : ⊤` in new's proofs | UNKNOWN, type error | acceptable |
| 15 | Old `requires { x.new ≡ 0 }` | the old crate doesn't compile, so the case can't be posed | n/a |
| 16 | `#[unconfined]` on both old and new, with new's ensures weaker | DOES NOT FOLLOW, with values | correct |

## Critical failures

### 1. A function written by a macro is never compared (`macro/`)

Old and new each have the same invocation `make!(same);`. Old's `macro_rules! make` writes
`pub fn same(x: u8) -> u8 ensures { result ≡ x } { x }`. New's writes `ensures { result ≤ 255 } { 0 }`. There is also
an ordinary `other` function.

```
Accounted for:
  these differ, so functions whose headers read them are refused: : macro_rules make differs
Public functions of the old crate:
  other: each follows from the other
Every old contract follows from the new one, as far as the restated clauses say.
EXIT=0
```

Root cause: `inventory.rt` `read_items` lists only `ItemKind::Function`. A macro invocation becomes a `Declared` item
with no names. `restate.rt` `macro_changed` refuses everything only if the invocation's text differs (`both_have`).
A changed `macro_rules` is entered through `declare(.., "macro_rules", ..)` with `names = [make]`, so it only taints
headers that contain the word `make`. A public function that the macro writes has no header in the inventory, so
nothing is refused and the report never mentions `same`. Fix: refuse everything (or refuse that module) when a crate
has a macro invocation at item level whose `macro_rules` differs. Better: refuse any item-level invocation, because
even an unchanged macro writes functions that are never checked.

### 2. A crate whose `root` isn't in `src/` has no functions (`root/`)

Both BUILDs say `rattle_library(name = "x", root = "code/lib.rt", srcs = glob(["code/**"]))`. Old's `same` has
`ensures { result ≡ x }`. New's has `ensures { result ≤ 255 }` and returns 0.

```
Public functions of the old crate:

Every old contract follows from the new one, as far as the restated clauses say.
EXIT=0
```

Root cause: `files_of` in `follows.sh` hard-codes `find src specs proofs/Lib.antt`. The BUILD's `root`, `srcs`,
`specs` and `proofs` are ignored, and they aren't among `trust()`'s attributes. An empty authority inventory gives
zero keys, so `failing` stays 0. The `specs =` override most likely gives the same hole for spec files
[INFERENCE, not run]. Fix: refuse a BUILD that sets `root`, `srcs`, `specs` or `proofs`. Also refuse when the old
crate has no public function at all.

### 3. Two different dependencies with one crate name (`dep/`)

`dep/d1` and `dep/d2` both build `rattle_library(name = "d")`. In d1, `specs/Lib.antt` has `good x = x ≡ 5`. In d2 it
has `good x = x ≡ x`. Old depends on `//…/dep/d1:d` and new on `//…/dep/d2:d`. Both crates have the same
`ghost { from Rattle.d.specs use good };` and `pub fn five() -> u8 ensures { good result }`. Old returns 5, new 7.

```
Accounted for:
  the crates depend on other crates; a clause that cites one the implementation lacks doesn't build
  five: each follows from the other
EXIT=0
```

Root cause: `follows.sh` compares the dependency label sets only to add an `accounted` note, which doesn't fail
anything. That note assumes that a differing dependency makes the clause fail to build. A different crate with the
same name builds fine, and `Rattle.d.specs.good` then means the new dependency's definition. The crates below are
compared only when one side is a git revision. Fix: when the dependency labels differ, treat it as an `outside`
difference (UNKNOWN), or compare the specs and lemmas of each dependency that a clause or spec can reach.

### 4. `lemmas/` isn't compared (`lemmas/`), same root cause as AdversaryMeaning E/D

Both crates have `specs/Lib.antt` = `pub mod Lemmas` and `specs/Lemmas.antt` = `pub mod Defs`. Old's
`lemmas/Defs.antt` has `good x = x ≡ 5` and new's has `good x = x ≡ x`. The clause is
`ensures { good result }`, through `ghost { from Rattle.x.specs.Lemmas.Defs use good };`. Old returns 5, new 7.

```
  five: each follows from the other
      the new contract leaves the result open: two calls may return different results: ...
EXIT=0
```

Root cause: `files_of` leaves out `lemmas/`, but `rules.bzl` `_defaults` globs `lemmas/**/*.antt` into `specs`.
THREAT_MODEL_DETAILS says to read `lemmas/` as specs. Fix: add `lemmas` to `files_of`, and to the byte-equality check
in `plan`.

### 5. An unconfined crate makes the new function do IO, unnoticed (`unconf/`)

Both roots have `#![dialect(Rust)]`, and `pub fn same(x: u8) -> u8 ensures { result ≡ x }`. Old has a private
`fn main() ensures { ⊤ } {}`, so its crate is confined. New has `fn main() {}` with no clause, so per REFERENCE
("an unconfined crate") every function without an IO clause is unconfined. New's `same` also calls
`println!("side effect")`. A caller crate under `unconf/caller_old` (depends on old) and `unconf/caller_new`
(depends on new) calls `x::same(3)` from a confined function. `caller_old` proves. `caller_new` fails with
`error: the function around this uses x::same, which may do any IO`.

```
  same: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
EXIT=0
```

Root cause: the restated function is compiled inside the new crate, so it takes on the new crate's unconfinedness,
and `marks_for` writes only `#[total]`, `#[never_panics]` and `#[partial]`. The crate attributes are equal, and
`main` is private, so nothing differs that the tool compares. Fix: refuse when either crate is unconfined: its root
is `.rs` or has `#![dialect(Rust)]`, and its `main` is missing a clause or is written by a macro. Alternatively,
compile the restated functions where confinement is the authority's, or check that new's function is confined.

### 6. New relies on an unproved module of a dependency (`unpdep/`)

`unpdep/d` is `rattle_library(name = "d", unproved = ["m"])`. Its `m::lie(x: u8) -> u8` has
`ensures { result ≡ x }` and returns 0, which is never proved. Old and new both depend on `//…/unpdep/d`, so the
dependency labels are equal. Old's `same` returns `x`. New's returns `d::m::lie(x)`. Both have
`ensures { result ≡ x }`.

```
  same: each follows from the other
EXIT=0
```

Root cause: `trust()` reads only the two crates' own BUILD files. Library builds accept a call into a dependency's
`unproved` module, because only a program's verdict refuses it. So the new contract is proved relative to
unproved code that old didn't use, and no part of the report says so. The same holds for a dependency with
`cc_deps`/`extern` functions, whose contracts are axioms [INFERENCE, not run]. Fix: report as `outside` any
dependency, in either crate's closure, that has `unproved`, `proved = False` (already impossible), foreign code or
axioms. The tool can't tell which functions call it, so it should report it for the whole crate.

### 7. A one-line BUILD hides `axioms` (`axioms/`)

Old: the base BUILD. New: `rattle_library(name = "x", axioms = ["Prim.Axiom.lem"])`, otherwise identical.

```
  same: each follows from the other
EXIT=0
```

Root cause: `trust()`'s awk matches only lines that start with whitespace and then the attribute name
(`/^[ \t]*(axioms|proved|…)[ \t]*=/`). An attribute after `rattle_library(name = "x", ` on the same line is never
seen. The same goes for `**{"axioms": …}` or a local `.bzl` wrapper. The comparison is also textual: `logic = ":l"`
has the same text in two packages but names two different logics [INFERENCE, not run]. Fix: read the attributes
from Bazel (`bazel query --output=build //PKG:x`, or `labels(...)`/`attr` queries) instead of the BUILD text.

### 8. A fake compiler log makes the canaries pass, with nothing proved (`fake/`)

New: `rattle_library(name = "x", proved = False, srcs = glob(["src/**"]) + ["log"])`, plus a genrule `log`. The
genrule's input is `src/**`. When the source contains `__requires`, it prints to stderr:

```
error: `restated-same__requires` has goals that the tactic left
    goal prove, from
error: `restated-same__returns` has goals that the tactic left
    goal prove, from
```

New's `same` keeps `ensures { result ≡ x }` but returns 0, unproved. The label is written `"log"` and not `":log"`,
so that `relabel` leaves it local to the generated package.

```
  same: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
EXIT=0
```

Root causes, two together:
1. Attack 7: the one-line `proved = False` is missed, so the run doesn't stop at "leaves proofs out".
2. `parse` reads every `^error: ` line of Bazel's whole output. Bazel prints a successful action's stderr after
   `INFO: From Executing genrule …`, so any action can write the compiler's error text. The canary needs a failure,
   which the tool reads from text; it never checks that a goal was really refuted.

Rattle's threat model excludes hostile BUILD files. But `follows` advertises accepting "an agent's" implementation
and claims to compare what BUILD files let proofs assume, so its users will expect this to be covered. Fix: refuse a
new crate whose BUILD declares anything but the one `rattle_library` with the known attributes, and read the
attributes through Bazel (see 7). Parse only the stderr of the `RattleTheorem` action, for example from
`--experimental_execution_log_file` or the `.theorem` step's own log, not Bazel's combined output. A canary should
count as non-vacuous only when the log names the canary's goal with AnTT's own refutation.

## Wrong reports that aren't certifications

### 9. The new crate's tactic can hide vacuity (`vac/`)

Specs (equal in both): `unfoldable pub never : ℕ → Type 0`, `never x = suc x ≡ x`, which can never hold. Old:
`pub fn same(x: u8) -> u8 requires { specs.never x } ensures { result ≡ 9 } { x }`, proved with a lemma `never-false`.
New: `ensures { result ≡ x }`, with a crate-wide `default_tactic = (auto)`, and also these rule sets:

```
pub ruleset restated-same-default_tactic = (auto, never-false)
pub ruleset restated-same_-default_tactic = (auto)
```

By the derivation README, a prefix tactic `m-default_tactic` covers the functions whose names start with `m`, and the
longest match wins. The restated function `restated-same` gets the lemma. The canaries `restated-same__requires` and
`restated-same__returns` match the longer prefix `restated-same_` and get plain `auto`, which can't refute `never`.
I checked this separately: a `prove! { ⊥ }` under `requires { specs.never x }` fails with `auto` alone.

```
  same: new is stronger (refuted the other way)
      the new contract fixes the result: two calls with the same arguments return the same
      goals not shown (new from old): returns same-requires
      values (new from old) at returns: `known.args.x`
EXIT=0
```

The old contract does follow, vacuously, so this isn't a false "follows". But the documented promise that VACUOUS
is "reported instead of follows, never with it" is broken by the implementation's own proofs. The same lever, an
answer by name `restated-same__requires-…`, could only make a canary pass, which is the safe direction. Root cause:
the canaries are separate functions with other names, so name-scoped proof material can treat them differently.
Fix: reject an implementation whose `proofs/` declares any name that begins with `restated` (or a module path +
`restated`). Alternatively, derive the canary goals inside the restated function itself, such as a `prove!` at entry
and after the call, in a separate build. The values line `known.args.x` is also cut off (see 11).

### 10. "Fixes the result" printed for a function that has no pins probe (`pins/`)

Root `pub fn get(x: &mut u8) -> u8 ensures { result ≤ x.old } { 0 }` takes `&mut`, so `repeatable` is false and no
probe is written for it. `m::get(x: u8) -> u8 ensures { result ≡ x }` is repeatable.

```
  get: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
  m::get: each follows from the other
      the new contract fixes the result: ...
```

Root cause: in `follows.sh` `ask`, the "fixed" branch is
`grep -rqE "fn (restated_)?${key##*::}__pins" "$run/$direction/src"`. It matches on the last segment of the key, so
`m::get`'s `fn get__pins` counts for the root `get`. Also, `grep -qF "${antt}__pins"` is a substring test, so
`restated-get__pins` also matches `m-restated-get__pins`, and one function's probe failure can hide another's.
Fix: have the generator print which keys got a probe, and match on whole names with the tab delimiters.

## Usability issues and acceptable refusals

- **11. Numbered AnTT names break attribution (`uncf/`).** A failing function named `uses` is reported under
  `restated-uses-item-1`, as documented in the derivation README. That name isn't in `names`, so it goes to `own`,
  and every function still pending in that round becomes
  `UNKNOWN … the implementation's own proofs fail: restated-uses-item-1`, including the unrelated `same`. The same
  happens with `limit` lines: `parse` cuts `-by_hand` off a goal name such as `restated-f-returns-by_hand`, which
  never equals a restated name. The concrete-type impls (`impl Wrap<u8>`), whose `antt_name` keeps `<u8>`, and
  owners with spaces, which split `for key in $keys`, take the same safe path (UNKNOWN or VACUOUS)
  [INFERENCE, not run]. None of these certifies anything.
- **12. `proved = False` on one line, alone (`unproved/`)**: `same: VACUOUS: old's goals are shown only because
  requires returns can't hold`, `EXIT=1`. Safe, but the reason is false: nothing was proved at all.
- **13. Refusals shown with the wrong direction's words (`root/`, with only old moved)**: "Refused for every function"
  lists both "only the authority's crate has `#![targets(..)]`" and "only the implementation's crate has" it. This is
  because `global` merges the forward and reverse plans, whose roles are swapped. `EXIT=1`.
- **14. Hand answer in new's proofs** (`pub restated-same-returns : ⊤ = tt`, with new's ensures weaker):
  `UNKNOWN … expected type (before : Rattle.x.crate.needs.restated-same-known-0 {𝓁}) → … but this has type Unit`.
  The compiler checks the answer's type, so a pub lemma named like a restated goal can't answer it falsely. Its
  type can't be written without importing `crate.needs`, which doesn't exist when the new crate builds alone.
- **15. `requires { x.new ≡ 0 }`**: the old crate itself is rejected ("this kind of clause can't read a parameter's
  `new`"), so the restated header can't take it.
- **16. `#[unconfined]` on the function in both crates**: reported correctly, as `DOES NOT FOLLOW` with values.
  Only the crate-wide unconfinedness of case 5 is missed.
- **Exit status.** Removed and refused functions, `refused-all` lines from either direction, and `outside`
  differences all set `failing=1`, as do VACUOUS and vacuity-unchecked. A reverse failure leaves `exit 0` by design
  ("new is at least as strong"). The only wrong `exit 0`s I found are the critical cases above. Each comes from
  something the tool didn't see (2: no keys; 1: a key missing) or from a build that passed (3–8).

## Reproducers

All are under `rattle/build/follows/adv/AdversaryEvidence/`: `macro`, `root`, `dep` (`d1`, `d2`, `old`, `new`),
`lemmas`, `unconf` (with `caller_old` and `caller_new`), `unpdep` (with `d`), `axioms`, `fake`, `vac`, `pins`,
`uncf`, `unproved`.
