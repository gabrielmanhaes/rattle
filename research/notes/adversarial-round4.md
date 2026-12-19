# Adversarial review of `follows`, round 4

Reviewer: AdversaryRound4. Target: `tools/follows` at commit f5a599fd1. During the review, another agent moved the
driver's helpers from `follows.sh` into a new `tools/follows/lib.sh` (uncommitted). The code that the findings
below cite is unchanged by that move: line numbers are given for HEAD's `follows.sh` and for the working tree's
`lib.sh`. Every run below used the working tree's driver.

Cases are under `rattle/build/follows/adv4/<case>/`. `mk.sh`, `run.sh CASE` (builds both sides, then runs
`tools/follows/follows.sh`, and writes `CASE/report`) and `caller.sh CASE [OLD NEW]` (builds `CASE/caller` against
each side) work as they did in round 3. All outputs are copied from runs made from `rattle/`. None of these cases is in
`tools/follows/tests/attacks/`.

## Summary

| # | Case | What changes | `follows` says | Exit | Effect on a caller | Class |
|---|---|---|---|---|---|---|
| 1 | `samerev` (git mode), `samepkg2` | new calls a second crate in its own package, with `proves_on_build = False` and a false contract | each follows | 0 | a library caller proves `x::seven(8) ≡ 7`, and the run returns 8 | **CRITICAL** (missed assumption) |
| 2 | `extern_split` | new calls a dependency whose `extern "C"` block has its `{` on the next line | each follows | 0 | a library caller proves `x::seven(8) ≡ 7` from an assumed foreign contract (`abs` returns 7), and a program refuses it | **CRITICAL** (missed assumption) |
| 3 | `pins_model` | new fills a field that the model leaves out from a counter | `make`: "fixes the result" | 0 | a verified program sees two different results of `make(1)` | wrong claim (pins) |
| 4 | `pins_open` | none: old = new | `value`: "leaves the result open", at a value that the type's invariant rules out | 0 | none | wrong claim (pins) |
| 5 | `vac_abs` | new's `proofs/` is named by a whole label and exported, and gives the probes a weaker tactic than the restated function | "new is stronger", not VACUOUS | 0 | none: the old `requires` can't hold | wrong report (vacuity hidden) |
| 6 | `vis` | new's rule has `visibility = ["//build/follows/work:__subpackages__"]` | each follows | 0 | the caller's build stops: "Visibility error" | loud break, exit 0 |
| 7 | `marks_panics` | none: old = new, `panics_only_if` under `#![total]` | UNKNOWN: "says twice when it ends, or when it may panic" | 1 | — | false negative |
| 8 | `kinds` | an `ensures` named `requires_met` gets weaker | "returns-clause-requires_met (old requires doesn't give new requires)" | 1 | — | misleading words |
| 9 | `samepkg2 --json` | as 1 | `"follows": true`, and none of the notes or pins | 0 | — | the JSON leaves out the notes and the pins lines |

## Critical

### 1. A crate in the same package escapes every check below the crate (`samerev`, `samepkg2`)

The check below the crate queries the copy (follows.sh:161, lib.sh:82):

```
below="deps(//$run/$side:$name) except //$run/$side:*"
```

`except //$run/$side:*` is meant to drop the crate itself and its own generated targets (`x.tests`, `x.dev`,
`x_files`). It also drops any other `rattle_library` in the same package. The kinds check allows that library, since
its rules are of kind `_library`, `_dev` and `filegroup`. So that crate's `proves_on_build`, `proved`, `unproved`,
`axioms`, `shims` and extern blocks are never looked at. In git mode, the check that "the crates below have to be the
same" (follows.sh:174) uses `… except //$run/...`, which drops the same targets, so it doesn't see that crate change
either. The forward build then relabels `:d` to the original package's `d` and builds against it.

**`samerev` (the README's own workflow: a revision against the working tree, same package).** The package has two
crates. Between the revision and the working tree, only `d` changes:

```diff
 rattle_library(
     name = "d",
     root = "dsrc/lib.rt",
     srcs = ["dsrc/lib.rt"],
     specs = [],
     proofs = ["proofs/Lib.antt"],
+    proves_on_build = False,
 )
--- dsrc/lib.rt
 pub fn lie(x: u8) -> u8
     ensures { result ≡ 7 }
 {
-    7
+    x
 }
```

`x` is unchanged on both sides: `rattle_library(name = "x", deps = [":d"])`, and
`pub fn seven(x: u8) -> u8 ensures { result ≡ 7 } { d::lie(x) }`. I made the revision without touching the repository's
`.git`. `samerev/mkcommit.sh` writes HEAD's tree plus `samerev/old/pkg` at `samerev/pkg`'s path, with
`GIT_OBJECT_DIRECTORY`, `GIT_ALTERNATE_OBJECT_DIRECTORIES` and `GIT_INDEX_FILE` pointing into `samerev/git`. It uses
`git commit-tree`, and no ref names the commit.

```
$ export GIT_OBJECT_DIRECTORY=$PWD/build/follows/adv4/samerev/git/objects GIT_ALTERNATE_OBJECT_DIRECTORIES=/home/gabriel/rattle/.git/objects
$ tools/follows/follows.sh aa940cb6ef944e1c298298c2c3d1d4d0e8ec60df://build/follows/adv4/samerev/pkg:x //build/follows/adv4/samerev/pkg:x
Public functions of the old crate:
  seven: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same

Every old contract follows from the new one, as far as the restated clauses say.
exit 0
$ adv4/caller.sh samerev //…/samerev/old/pkg:x //…/samerev/pkg:x     (caller: use_it() ensures result ≡ 7 { x::seven(8) })
caller against old: PROVES
caller against new: PROVES
$ bazel run //build/follows/adv4/samerev/prog:prog_unproved            (main returns x::seven(8))
prog_unproved exit: 8
```

A verified program (`samerev/prog:prog`) stops at `d`'s theorem: "`lie` has goals that its tactic doesn't prove … goal
returns, line 7 : ⟦result ≡ 7⟧ where result = args.x". As in round 2's `unchecked_dep` and round 3's `tests_dep`,
library callers get no sign of it. The README says that a crate "that depends on such a crate outside the library" isn't asked.

**`samepkg2` (two working-tree packages).** Old depends on `//…/samepkg2/dh:d`, an honest crate. New depends on
`:d.v2`, a crate in its own package with `proves_on_build = False`, whose `lie` returns `x`. Its crate name is also `d`
(the compiler takes what precedes the first dot: `rattle theorem --crate-name d`). The check that "one name has to be one
crate" (follows.sh:150) takes the target name (`d` against `d.v2`), so it doesn't fire. Only a note is printed.

```
Accounted for:
  the crates depend on different crates; a clause that cites one the implementation lacks doesn't build
  seven: each follows from the other
exit 0
$ cat build/follows/work/new.flagged     (kept with --keep; copied to samepkg2/new.flagged)
//library/core:core
//library/core:core.tests
$ bazel query "attr('proves_on_build', 0, deps(//build/follows/work/new:x))"
//build/follows/work/new:d.v2
//build/follows/work/new:d.v2.tests
caller against old: PROVES      caller against new: PROVES
samepkg2 prog_old: VERIFIED, exit 7
samepkg2 prog_new: FAILS   error: `lie` has goals that proofs/ doesn't answer … ⟦result ≡ 7⟧ where result = args.x
prog_unproved exit: 8
```

`samepkg` (new adds `:d`, old has no dependency) is caught: the `.contracts.below` file differs, so every function is
UNKNOWN. A dependency that only one side has is visible to dependents. A sibling crate in git mode, or a sibling with
the same crate name, isn't.

Fix: drop only the crate's own targets: `except (//$run/$side:$name + //$run/$side:$name.tests)` (and its `.dev` and
`_files`). Better, refuse a package with any `_library` other than those that `rattle_library(name = NAME)` writes. In
git mode, compare the package's other crates too. Key the name check on the crate name (the target name up to the first
dot), or refuse a dependency whose target name has a dot (round 3 suggested this).

### 2. An extern block that the text check doesn't match (`extern_split`)

Round 3's `extern_dep`, with one change: the dependency's block is

```rattle
unsafe extern "C"
{
    #[total]
    safe fn abs(x: u32) -> u32
        ensures { result ≡ 7 };
}
```

It builds as before. The check for extern blocks below the crate is a grep, one line at a time (follows.sh:168,
lib.sh:89): `'^\s*(pub\s+)?(unsafe\s+)?extern\s*("[^"]*"\s*)?\{'`. That needs the `{` on the same line.

```
$ adv4/run.sh extern_split
  seven: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
caller against old: PROVES      caller against new: PROVES
extern_split prog_new: FAILS   error: the program needs `d::abs`, which is foreign or which its crate's theorem leaves out
```

(`prog_old` fails the same way, because `d` is below old too.) Of these forms, the regex matches only the first and the
last. I checked that by grep alone; only the split form was compiled.

```
unsafe extern "C" {                          matched
unsafe extern "C"⏎{                          missed (compiled: extern_split)
#[allow(dead_code)] unsafe extern "C" {      missed
pub(crate) unsafe extern "C" {               missed
unsafe extern "C" /* libc */ {               missed
extern "C"{                                  matched
```

Fix: don't judge from text. The inventory's parser already finds `ItemKind::Extern`, so run the generator's inventory
over each dependency's sources. Better, refuse a dependency whose interface has a foreign function (round 3's fix),
or ask the verdict's check for foreign imports.

## Wrong claims by the probes

### 3. "Fixes the result" means equal models, not equal results (`pins_model`)

Both crates have, beside `static CALLS: AtomicU8` (`const_eval = True` on both):

```rattle
#[derive(Drop)]
pub struct Token { id: u8, salt: u8 }

impl core::marker::Model for Token {
    ghost Value = { ℕ };
    ghost Token = { λ id salt. id };
}

impl Token {
    pub fn salt(&self) -> u8 { self.salt }
}

pub fn make(id: u8) -> Token
    ensures { result ≡ id }
{
    Token { id, salt: 0 }                                          // new: salt: CALLS.fetch_add(1, Ordering::Relaxed)
}
```

```
  Token::salt: each follows from the other
      the new contract leaves the result open: two calls may return different results: at `known.salt-first.result` = `1`, …
  make: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
exit 0
$ bazel build //build/follows/adv4/pins_model/prog:all      (two verified programs)
prog_old (verified) exit: 0
prog_new (verified) exit: 1        (main: `make(1)` twice; 1 if the two salts differ)
```

The probe proves `first ≡ second` (restate.rt:199), and `≡` compares models. Equal models can differ in any field
that the model leaves out, which callers can read through methods whose clauses say nothing about it. The report states
this as "return the same". No caller's proof breaks, but Phase II's determinacy question ("could two calls give
different outputs?") gets a false "no", with no witness to show. Fix: say "fixes the result's model". Or ask for equal
results only where the result type's model is known to be injective (numbers, `bool`, `char`, references to those,
and types with no `impl Model`), and otherwise say that only the model is fixed.

### 4. "Leaves the result open", at values that the type's invariant rules out (`pins_open`)

```rattle
#[derive(Drop)]
pub struct Small { v: u8, ghost small: { v < 10 } }
impl core::marker::Model for Small { ghost Value = { ℕ }; ghost Small = { λ v. v }; }

pub fn same(x: u8) -> u8 ensures { (result ≡ x) ⊎ (256 ≤ x) } { x }
pub fn value(s: &Small) -> u8 ensures { (result ≡ s.now) ⊎ (10 ≤ s.now) } { s.v }
```

```
  same: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
  value: each follows from the other
      the new contract leaves the result open: two calls may return different results: at `known.value-first.result` = `10`, `known.value-second.result` = `0`, `known.args.s.now` = `10`
exit 0
```

A `u8`'s bound is among the probe's facts, so `same` is right. `Small`'s invariant isn't, so the probe can't prove that
`value` is fixed. AnTT's values have `s.now = 10`, which no `Small` can hold. The README warns that values ignore
invariants for DOES NOT FOLLOW, but states "leaves it open" as a fact. Fix: print the pins values with the same caveat.
Or, where the probe fails with values, say "not shown to be fixed".

### 5. Vacuity hidden by a proofs file that the WRITTEN check never reads (`vac_abs`)

AdversaryEvidence's `vac` (tests/attacks/evidence_vac) was fixed by refusing new proofs whose words name the written
functions (restate.rt:52, 68). The generator reads only the files that the rule lists as `":…"` labels (follows.sh:128,
lib.sh:71). New's BUILD:

```
exports_files(["proofs/Lib.antt"])
rattle_library(name = "x", proofs = ["//build/follows/adv4/vac_abs/new:proofs/Lib.antt"])
```

and its `proofs/Lib.antt` ends with

```
pub ruleset default_tactic = (auto)
pub ruleset same__restated-default_tactic = (auto, never-false)
pub ruleset same__restated__requires-default_tactic = (auto)
pub ruleset same__restated__returns-default_tactic = (auto)
```

The whole label is neither relabeled nor listed, so the generator sees no proofs, and the forward crate reads the
original package's file. `exports_files` writes no rule (the file is still a `source file`), so the kinds check
allows it. Old's `requires { specs.never x }` (`never x = suc x ≡ x`) can't hold.

```
  same: new is stronger (refuted the other way)
      the new contract fixes the result: two calls with the same arguments return the same
      goals not shown (new from old): returns same-requires
      values (new from old) at returns: `known.args.x`
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
```

Exit 0 promises "nothing … vacuous". Without `exports_files`, the copy can't read the other package's file ("Visibility
error"), and the result is UNKNOWN (`vac_abs/why`). The old contract still follows, vacuously, so no caller breaks.
Fix: refuse a `srcs`, `specs` or `proofs` entry that isn't in the crate's own package, and an `exports_files` (or
`package()`) in it. Or have the probes ask for `⊥` inside the restated function itself, so that no tactic can tell them
apart.

## Loud breaks and usability

- **6. `vis`: visibility isn't compared.** `assumed` (follows.sh:136) drops `visibility`. With
  `visibility = ["//build/follows/work:__subpackages__"]`, the tool's own copies can still depend on new, and nothing
  else can: "each follows", exit 0. `caller.sh vis`: "caller against old: PROVES", "caller against new: FAILS …
  Visibility error". This is loud, and needs a contrived rule, like AdversaryMeaning's H (`pub mod m` → `mod m`). Fix: compare
  `visibility` (and a `package(default_visibility)`), or check that `//visibility:public` is kept.
- **7. `marks_panics`: a `panics_only_if` or `total_if` under the same crate mark refuses identical crates.**
  `#![total]` and `pub fn checked(y: u8) -> u8 panics_only_if { y ≡ 0 }`, the same on both sides: `checked: UNKNOWN`
  "the restated crate doesn't build: this says twice when it ends, or when it may panic". `marks_for` (restate.rt:146)
  writes `#[total]` over a header that already has a clause that replaces the crate's mark. `#![total]` with
  `total_if { y ≢ 0 }` (`marks_ends_total`) gives the same UNKNOWN. `#![never_panics]` with `total_if` (`marks_ends`)
  passes ("each follows"), so `#[never_panics]` with `total_if` is accepted. So every function under `#![total]` that
  has either clause is UNKNOWN, even against itself. Fix: write no mark when the header has `total_if` or
  `panics_only_if`.
- **8. `kinds`: wrong words for a named clause.** `kinds()` (follows.sh:447) tests `*-requires*` before `returns*`. So
  a weakened `ensures requires_met { result ≤ 10 }` reads
  "goals not shown (old from new): returns-clause-requires_met (old requires doesn't give new requires)". That points a
  reader at the wrong clause. Fix: test `returns*` first, or match whole goal names.
- **9. JSON leaves things out.** `json_items` (follows.sh:517) has no field for the pins lines, the "Accounted for"
  notes, or why the other way wasn't asked. For `samepkg2`, `--json` gives `"follows": true` and a function entry, but
  not the note that the dependencies differ, which the text report does print. A CI job that reads the JSON can't see
  it. Fix: add `notes`, `accounted`, `pins` and `reverse_detail`.
- In git mode, a reverse direction of `unknown` gives no reason in the text report. My first `samerev` try
  printed "old follows from new; the other way: unknown". The cause was that old's `d` had no tactic, and only
  `--keep` shows that.

## Tried and found closed

| Idea | Result |
|---|---|
| New dependency only on one side (`samepkg`) | caught: `.contracts.below` differs → UNKNOWN, exit 1 |
| `proofs/` by whole label, without `exports_files` (`vac_abs`, first try) | the copy can't read another package's file: Visibility error → UNKNOWN |
| Git mode: `ls-tree -- PKG` also matching `PKG_suffix/` | no: `git ls-tree -r HEAD -- …/attacks/meaning_` lists nothing, so paths match whole components |
| `#![never_panics]` + `total_if` (`marks_ends`) | correct: each follows |
| `u8` bound in a pins probe (`pins_open::same`) | correct: fixes the result |
| Interior mutability in a pins probe (`&Cell<u8>`) | by reading: `Cell`'s `Owns` has `Value = Unit` ("A contract sees nothing of it"), so a contract can't make a result depend on it |
| Callers importing the crate's `proofs/` | by reading `bazel/proofs.bzl` `read_by_contracts`: the contracts step reads `specs/`, `lemmas/` and only `proofs/Impls*`, and those are in the compared `.contracts` |
| `sliced = True` dependency, to skip proofs | by reading `prove_crate`: its typing step is still in `checks` when `proves_on_build`, so its theorem is checked |
| `--define checked=take` (`bazel/checked.bzl`) | applies only to `//library/NAME:NAME` and the logic, and only with that flag |
| A library crate with extern blocks, axioms or skipped proofs that a new crate could call | `grep` over `library/`: only `proved = False` test crates, which a proved crate can't depend on, and the `unproved` modules of core, alloc and std, which are trusted by design. A new package under `library/` would escape the `^//library/` filter. Not run, since that is outside the scratch folder |
| adequacy.sh and follows.sh racing for one work folder | no: `build/follows/adequacy` with its own lock |
| Trait methods, default bodies, associated types and `final fn` | by reading: not inventoried. Their contracts are in the five compared files, and their bodies are in new's theorem. I found no part of a trait method's contract that is outside both |
| `&'a mut` parameter counted as repeatable (`written.starts_with("&mut")` misses `&'a mut`) | by reading: the probe's two calls see the first call's write, and a proof that they agree means the result is fixed by the value before the call, so no false claim follows |

## Common thread

Both critical findings are in the driver's checks of what the crates assume, which sit beside the byte-identical
comparison. Neither touches the comparison or the restated proofs, which held against every attempt this round. The
two checks share one design: they decide from text and labels (`except //PKG:*`, a target-name key, a one-line regex)
what Bazel and the compiler decide from structure. Each mismatch between the two is a bypass. Asking the build itself
would close the class: the crates' theorems in `checks`, the interfaces' foreign imports, the crate names that the
compiler uses. The three probe findings share another design: "fixed" and "open" are stated about results, but they are
proved or refuted about models, and with values that ignore invariants.

## Reproducers

Under `rattle/build/follows/adv4/`:

- `extern_split` (`d`, `old`, `new`, `caller`, `prog`)
- `samepkg2` (`dh`, `old`, `new` with `dsrc/`, `caller`, `prog`, `report.json`, `new.flagged`, `new.kinds`)
- `samerev` (`old/pkg` is the revision's copy, `pkg` is the working tree's, plus `caller` and `prog`; `mkcommit.sh` and
  `commit`; `git/` holds the commit's objects)
- `pins_model` (`prog` has `prog_old` and `prog_new`)
- `pins_open`, `vac_abs` (`why`), `vis` (`caller`), `marks_panics`, `marks_ends`, `marks_ends_total`, `kinds`, `samepkg`

Each has `report`, with its exit status. `samerev` runs only with the two `GIT_*` variables above. None of these was
added to `tools/follows/tests/attacks`, since that is outside this review's scope.
