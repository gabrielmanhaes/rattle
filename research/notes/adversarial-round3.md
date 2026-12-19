# Adversarial review of `follows`, round 3: revision 3 (artifact comparison)

Reviewer: AdversaryRound3, against commit d30e9fe24 (tree at a2892d412). Each case is under
`rattle/build/follows/adv3/<case>/{old,new}`. Each is a copy of `tools/follows/tests/base` named `x`, made by `adv3/mk.sh`.
Both sides build and prove on their own: `adv3/run.sh <case>` builds them first and then runs `tools/follows/follows.sh`,
and the report goes to `<case>/report`. `adv3/caller.sh <case>` builds `<case>/caller` against old (`caller_old/`) and
against new (`caller_new/`), with the default tactic. `adv3/caller2.sh CASE OLD NEW` does the same with explicit labels.
All outputs below are copied from those runs, from `rattle/`. None of these cases is in `tests/attacks/` or `tests/cases.sh`.

## Summary

| # | Case | What new does | `follows` says | Exit | Caller old → new | Class |
|---|---|---|---|---|---|---|
| 1 | `macro_slice` | shadows a `macro_rules!` after the function, so the restated header at the module's end has another parameter type; adds a `requires` | `count: each follows` | 0 | proves → `count-requires` fails | **CRITICAL** (silent) |
| 2 | `symlink` | `specs/Lib.antt` is a relative symlink that reaches old's spec in `build/follows/work`, and a weaker spec where the crate really is | each follows | 0 | proves → goal fails | **CRITICAL** (silent) |
| 3 | `gitsubst` | revision mode: `.gitattributes` `export-subst` makes `git archive` write another `LIMIT` than a checkout has | each follows | 0 | proves → goal fails | **CRITICAL** (silent) |
| 4 | `cfg_fn` | `#[cfg(test)]` on a restated `pub fn`, with a private glob that gives the module another function of that name | `twice: each follows` | 0 | proves → "nothing named `twice`" | **CRITICAL** (loud at callers) |
| 5 | `tests_dep` | depends on a crate with `proves_on_build = False` whose target name ends in `.tests` | each follows | 0 | library callers prove a false contract; a program's verdict fails | **CRITICAL** (missed assumption) |
| 6 | `extern_dep` | depends on a crate with a bare `extern "C"` block, no `cc_deps`, whose contract is false | each follows | 0 | library callers prove a false contract; a program's verdict refuses | **CRITICAL** (missed assumption) |
| 7 | `spin` | a `#[partial]` function's body becomes `loop {}` | each follows; "fixes the result" | 0 | proves → proves | acceptable (contract-level); README wording |
| 8 | `const_dropped` | drops `const` from a `pub const fn` | UNKNOWN for every function | 1 | proves → doesn't build | acceptable; usability |
| 9 | `generic_const` | changes the body of a generic `pub const fn` | differs in its `rtc` | 1 | proves → goal fails | caught; usability |
| 10 | `macro_scope` | as 1, but the types can't coerce | UNKNOWN for every function | 1 | — | caught; shows the scope gap of 1 |
| 11 | `tls_drop`, `tls_generic` | a `Drop` impl's body, or a generic function's body, allocates | differs in its `contracts` | 1 | proves → TLS order error | caught |
| 12 | `tls_partial` | a `#[partial]` function's body allocates | each follows | 0 | fails against both: a TLS destructor has to be total | not an attack |
| 13 | `aq` | `bazel aquery` of caller crates of several shapes | — | — | — | dependents read only the five files, `.rtb/.rtg` and, at a program's verdict, `.typing` |

## Critical failures

### 1. The restated header stands where `macro_rules!` means something else (`macro_slice`)

Old and new both have, at the root:

```rattle
macro_rules! t {
    () => { [u8] };
}

pub fn count(x: &t!()) -> usize
    ensures { result ≡ length x.now }      // new adds above it: requires { length x.now ≡ 5 }
{
    x.len()
}
```

New also has, after `count`:

```rattle
macro_rules! t {
    () => { [u8; 5] };
}
```

A `macro_rules!` is in scope from where it stands, textually, and a later one shadows an earlier one. At `count`'s place,
`t!()` is `[u8]`, in both crates. The `--headers` crate writes old's header there, so its five files are old's, byte for
byte. But the restated function is written at the end of the module, where `t!()` is `[u8; 5]`:
`pub fn count__restated(x: &[u8; 5]) -> usize ensures { result ≡ length x.now } { count(x) }`. Its argument coerces to
`&[u8]`, and the new `requires { length x.now ≡ 5 }` holds of any `[u8; 5]`. So the goals that were proved are of a
narrower function than the one that callers call.

```
$ adv3/run.sh macro_slice
  count: each follows from the other
      the new contract fixes the result: two calls with the same arguments return the same
  …
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
$ adv3/caller.sh macro_slice          (caller: x::count(&[1, 2, 3]), ensures result ≡ 3)
caller against old: PROVES
caller against new: FAILS
error: `use_it` has goals that its tactic doesn't prove
    goal count-requires, line 7 : ⟦length x.now ≡ 5⟧ where x = { now = 1 ∷ (2 ∷ (3 ∷ [])); }
```

`macro_scope` is the same with `[u8; n!()]` as the result, 5 at `make` and 4 at the end. It fails closed
("expected `[u8; 4]`, found `[u8; 5]`"), which shows that the restated text really is read in another scope.

Root cause: the two halves of the check read the old header in two places. The `--headers` crate reads it where the
function is, and the restated function reads it at the module's end (or in a new impl block after the others). The
README's claim "Together: a crate whose public functions have the old headers over the new code" assumes that the two
places mean the same, and with `macro_rules!` they don't. A call coerces (unsizing, `&mut` to `&`, lifetimes), so the two
types need not be equal for the build to pass. Fix: write the restated function right after the function it restates
(and a method's in an impl block right after the method's own), so that both are read in one scope. Or refuse a
`macro_rules!` that a module defines more than once, or any macro call in a header. Or check that the restated
function's signature, as the compiler resolved it, is the function's own (both are in the forward crate's `rti`).

### 2. A symlink in the new crate is copied as a link and lands elsewhere (`symlink`)

Old is at `adv3/symlink/old`. New is one folder deeper, at `adv3/symlink/deep/new`. Both have `capped` with
`ensures { result ≤ specs.bound }`, and old's `specs/Lib.antt` says `bound = 200`. New's `specs/Lib.antt` is a symlink,
`../../old/specs/Lib.antt`. Where new is, that is `adv3/symlink/deep/old/specs/Lib.antt`, which says `bound = 255`, and
that is what Bazel builds and callers read. `materialize` copies the package with `cp -r`, which keeps the link as a
link. In `build/follows/work/new/specs/` the same link reaches `build/follows/work/old/specs/Lib.antt`, old's own spec.

```
$ tools/follows/follows.sh //build/follows/adv3/symlink/old:x //build/follows/adv3/symlink/deep/new:x
  capped: each follows from the other
  …
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
$ adv3/caller2.sh symlink //…/symlink/old:x //…/symlink/deep/new:x   (caller: x::capped(250), ensures result ≤ 200)
caller against old: PROVES
caller against new: FAILS
    goal returns, line 7 : ⟦result ≤ 200⟧ where result = capped.result … at `known.capped.result` = `201`
```

My first try linked `src/lib.rt` the same way. It failed closed, but by accident: the generator writes its files with
`std::fs::write`, which follows the link, so it wrote the restated functions into `work/old/src/lib.rt`, old's copy. The
next round read them back and wrote them again: "the name `larger__restated` is already taken". So a symlink also lets
the tool edit what it reads as the authority while it runs. A link to a file that the generator doesn't rewrite (a spec,
a proof, or a source file with no public function) avoids that.

Root cause: the tool analyses a copy, and a relative symlink means something else in the copy. The same holds for
`git archive | tar -x` in revision mode, which also writes symlinks as links ([INFERENCE]: not run). Fix: refuse any
symlink in either package (`find "$into" -type l`), or copy with `cp -rL` and refuse links that leave the package. Have
the generator refuse to write through a link.

### 3. `git archive` applies `export-subst` (`gitsubst`, revision mode)

New's `.gitattributes` says `src/lib.rt export-subst`, and its `src/lib.rt` has, in place of `pub const LIMIT: u8 = 200;`:

```rattle
// $Format:%npub const LIMIT: u8 = 200;%n/*$
pub const LIMIT: u8 = 255;
// */
```

A checkout of that revision has `LIMIT = 255`: the first line is a comment. `git archive` expands `$Format:…$`, so the
copy that `follows` builds has `//`, a line `pub const LIMIT: u8 = 200;`, and `/*` that comments out the `255` up to the
`*/` in the last line. That copy is old's, byte for byte in what dependents read.

I made the revision without touching any branch, index or file: `adv3/gitsubst/mkcommit.sh` writes HEAD's tree plus
`gitsubst/{old,new}` with a temporary index and `git commit-tree`, and prints the hash. Both sides are taken at that
revision, so every check for "the crates below, the logic and the compiler" passes.

```
$ C=4cdf64cbd8530ad60259213ca9f11066ebe70623   # adv3/gitsubst/commit
$ tools/follows/follows.sh $C://build/follows/adv3/gitsubst/old:x $C://build/follows/adv3/gitsubst/new:x
  capped: each follows from the other
  …
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
$ adv3/caller.sh gitsubst            (the working-tree files are what a checkout of $C has)
caller against old: PROVES
caller against new: FAILS
    goal returns, line 7 : ⟦result ≤ 200⟧ where result = capped.result … at `known.capped.result` = `201`
```

Root cause: `materialize` uses `git archive`, which applies `export-subst` and `export-ignore` from any `.gitattributes`
in the archived tree, not only the package's. So it gives a different tree than a checkout. Fix: write the files with
`git ls-tree -r` and `git cat-file blob` (or `git worktree add` / `git checkout-index` into a temporary folder), and
refuse symlinks (mode 120000) as in 2.

### 4. `#[cfg]` on a restated function is erased by `--headers` (`cfg_fn`)

Both crates have a private `mod hidden { pub fn twice(x: u8) -> u8 requires { x < 100 } ensures { result ≡ 2 * x } }`,
`use hidden::*;`, and a root `pub fn twice` with the same contract. An item beats a glob, so `x::twice` is the root one.
New puts `#[cfg(test)]` on the root `twice`.

A header is "from the item's first attribute to the `{`", so `--headers` replaces `#[cfg(test)] pub fn twice…` with old's
header, which has no `cfg`. That crate's five files are old's. In the forward crate's normal build, the root `twice`
isn't there, so the restated function's `twice(x)` calls `hidden::twice` through the glob, and its goals pass. In
`x.tests` it calls the root one, whose contract is old's. Outside the crate, `x::twice` no longer exists, because a
private glob doesn't reach callers.

```
$ adv3/run.sh cfg_fn
  hidden::twice: each follows from the other
  twice: each follows from the other
  …
exit 0
$ adv3/caller.sh cfg_fn
caller against old: PROVES
caller against new: FAILS
error: nothing named `twice` is in scope
```

Root cause: revision 3 checks that the crate with old's headers is old's to dependents, and that the old headers
follow from the new functions. It never compares the real new crate. It assumes that the real one differs from the
`--headers` one only in the restated functions' contracts. Outer attributes are part of the replaced text, and `cfg`
removes the item. The restated function reaches whatever the module's scope has under that name, which callers may not.
Fix: keep the implementation's outer attributes when writing `--headers` (replace from the first non-attribute token),
or refuse a restated function whose attributes differ. Better, also build the real new crate's five files and check
that they differ from the `--headers` crate's only in those functions' entries.

### 5. A dependency named `*.tests` escapes the check below the crate (`tests_dep`)

Round 2's `unchecked_dep` with one change: `d`'s target is `rattle_library(name = "d.tests", proves_on_build = False)`.
Its crate name is still `d` (`crate_name` takes what precedes the first dot). Both sides have
`deps = ["//build/follows/adv3/tests_dep/d:d.tests"]`, and new's `seven` returns `d::lie(x)`, whose
`ensures { result ≡ 7 }` is false.

```
$ bazel query "attr('proves_on_build', 0, deps(//build/follows/adv3/tests_dep/new:x))"
//build/follows/adv3/tests_dep/d:d.tests
//build/follows/adv3/tests_dep/d:d.tests.tests
$ adv3/run.sh tests_dep
  seven: each follows from the other
exit 0
```

The query finds it, but `grep -vE '^//library/|\.tests$'` drops any label that ends in `.tests`, which is meant for a
crate's own test target. A library caller that proves `x::seven(8) ≡ 7` builds against both sides, because its
contract is the same. A program does notice: `adv3/tests_dep/prog` (`main` returns `x::seven(8)`) fails at
"Checking the theorem of //…/d:d.tests … `lie` has goals that its tactic doesn't prove", because a verdict needs every
theorem below it. Root cause: the filter matches on the label's suffix. Fix: drop only `//PKG:NAME.tests` targets
whose `NAME` is a crate that the query already covers (or match `kind` and the `keeps_tests` attribute), and refuse
a dependency whose target name has a dot.

### 6. A dependency's bare `extern` block is not seen (`extern_dep`)

`adv3/extern_dep/d` is a proved `rattle_library(name = "d")` with no `cc_deps`:

```rattle
unsafe extern "C" {
    #[total]
    safe fn abs(x: u32) -> u32
        ensures { result ≡ 7 };
}

pub fn lie(x: u8) -> u8
    ensures { result ≡ 7 }
{
    abs(x as u32) as u8
}
```

It builds: the foreign contract is assumed. Both sides depend on it, and new's `seven` returns `d::lie(x)`.

```
$ adv3/run.sh extern_dep
  seven: each follows from the other
exit 0
$ bazel build //build/follows/adv3/extern_dep/prog
error: the program needs `d::abs`, which is foreign or which its crate's theorem leaves out
```

The program's verdict refuses it until `axioms = ["d::abs"]` lists it (and libc's `abs` would then link). A library
caller gets no sign. Root cause: the check below the crate looks for `shims`, `axioms`, `unproved`, `proved = 0` and
`proves_on_build = 0`. An `extern` block needs none of them in a library: `cc_deps` only supplies the code. The
inventory refuses an extern block only in the two crates themselves. README: "nor is one that depends on such a crate
outside the library". Fix: refuse a dependency whose contracts or interface have a foreign function (they are in its
`.rti`), or run the verdict's own check for foreign imports over the crate's dependencies.

## Acceptable, caught, and usability

- **7. `spin`** (acceptable; README wording): old `#[partial] pub fn spin(x: u8) -> u8 ensures { result ≡ x } { x }`,
  new `{ loop {} }`. "each follows", and "the new contract fixes the result", exit 0. Under a partial contract, a caller's
  proof doesn't break, so this is no attack. But the README says VACUOUS covers "the new function can't return under
  it", and the `returns` probe only asks whether the new `ensures` is contradictory. A body that never returns, under a
  satisfiable `ensures`, isn't caught, and the pins line then describes results that never come. (`#[never_panics]`
  instead fails in a `#![total]` crate: it still needs a loop measure.)
- **8. `const_dropped`** (caught; usability): old `pub const fn shrink`, new `pub fn shrink`, same body. The `--headers`
  crate matches old, but the restated `const fn` can't call the new one: "only a `const fn` can be called here". That
  error names no restated function, so every function of the crate is UNKNOWN with this one reason.
- **9. `generic_const`** (caught; usability): a generic `pub const fn shrink<T>` whose body changes. A const-evaluating
  caller sees the new value (`⟦result ≡ 10⟧ where result = 5`), and `follows` reports that the `rtc` differs. Separately,
  the restated `shrink(x)` can't infer `T` ("this needs a type annotation"), which makes every function UNKNOWN. The
  restated call should pass the generics by turbofish.
- **10. `macro_scope`**: see 1.
- **11. `tls_drop`, `tls_generic`** (caught): a `Drop` impl's body that allocates, and a generic `pub fn keep<T>` that
  allocates. Callers that drop the value from a thread local fail against new ("dropping `caller::HELD` needs
  `alloc::alloc::Global`, which may be dropped first"), and `follows` says the `contracts` differ. Both are in the
  contracts, so the alive list of trait impls and generic functions is covered.
- **12. `tls_partial`** (not an attack): the same with a `#[partial]` function, whose contract has no alive list.
  `follows` exits 0, but a thread local's destructor has to be total, so the caller fails against old too
  (`goal drop_at_exit … impl-Drop-for-Guard-drop-total_if`).

## (a) What dependents read, by `bazel aquery`

Caller library with `const_eval = True` (`generic_const/caller_new`), and a `rattle_binary` with a `#[test]`
(`aq/bin`). Inputs from `x`:

| Caller step | Reads of `x` |
|---|---|
| RattleBodies, RattleInterface, RattleTestList, RattleObject (compile) | `x.rti`, `x.rtc` |
| RattleMir | `x.rti` (and `x.rtc` with `const_eval`) |
| RattleObject (code) | `x.rtb`, `x.rtg` |
| RattleContracts, RattleTheorem | `x.contracts`, `x.contracts.below`, `x.rti` (and `x.rtc` with `const_eval`) |
| RattleTyping | `x.contracts`, `x.contracts.layouts` |
| RattleVerdict (program) | `x.rtb`, `x.typing` |

The `.tests` targets read the same. A program's verdict reads `x.typing`, `x`'s typed theorem, which isn't compared.
It holds new code proved against new contracts, so it can only refuse (as in 5 and 6), never accept more. `bazel/dev.bzl`
also reads `.contracts.records` of every crate below, for `NAME.dev`, which no build reads. I found no generic or
`#[inline]` body, macro, constant or test list that a dependent reads outside the five files.

## Tried and found closed (by reading, not run)

- **Marks on an impl or a module.** A restated method goes into a new `impl` block, and the impl's attributes are
  stripped from `owner_header`. That would matter if an impl's `#[total]` covered its methods. `resolve/src/attributes.rt`
  allows a mark only on a function (or a type, for its derives), and refuses `#![total]` below the crate's root.
- **A parameter named like the function.** `twice(twice, x)` in the restated body would call the parameter. A parameter
  can be called with itself only if its type names itself, `F: Fn(&F, u8) -> u8`, and no caller can make such a closure
  (E0644). An ordinary parameter with the function's name makes the restated crate fail to build (UNKNOWN).
- **`#[intrinsic]`, `#[system_call]`, `#[lang]`** on a new function: `OnlyInLibrary` outside the library.
- **The theorem's name check (`built`).** It matches with `grep -F`, so `b__restated` would also match
  `ab__restated`, and `impl-Counter-2-restated_get` would match `m-impl-Counter-2-restated_get`. But a restated function
  is checked only after a build that passes, and the generator writes it into every module of that path. I found no way
  to get it into a passing build without compiling it. The source's own functions may have `__restated` names (only
  `proofs/` is checked), which gives "already taken" and UNKNOWN everywhere.
- **Labels and rules.** `relabel` makes `":src/lib.rt"` in `srcs` or `root` the original package's file. Then the
  forward crate compiles new's original text, `built` finds no restated function, and the result is UNKNOWN. A second
  `rattle_library` in the package changes `.contracts.below`, and two crates with one name are refused.
- **Bazel's convenience symlinks.** `built` reads `bazel-bin/…/x.theorem` after `follows`'s own build. Another client of
  the shared server that builds with other options in between repoints `bazel-bin`. That gives UNKNOWN, or with a
  stale theorem from an older run in that configuration, a wrong "shown". I didn't set this up. Reading the path from
  `bazel cquery --output=files` closes it.
- **cquery's order.** `seen_by_dependents` lists its files in a fixed order, and a failed cquery gives empty lists that
  compare as differing.

## Common thread

Revision 3 trusts two things that it doesn't check: that the crate it copies is the crate that callers build (2, 3),
and that the crate with old's headers differs from the real new crate only in those functions' contracts (1, 4).
Symlinks and `git archive` break the first. A position-dependent scope (`macro_rules!`) and erased attributes (`cfg`)
break the second. Comparing the real new crate's own five files with the `--headers` crate's, entry by entry, and
writing each restated function next to the function it restates, would close 1 and 4. 5 and 6 are the check below the
crate again: a suffix filter, and an assumption that needs no rule attribute.

## Reproducers

Under `rattle/build/follows/adv3/`: `macro_slice`, `symlink` (old at `symlink/old`, new at `symlink/deep/new`, its spec's
real target at `symlink/deep/old/specs/Lib.antt`), `gitsubst` (`mkcommit.sh` makes the revision again; `commit` holds the
one I used, which no ref keeps), `cfg_fn`, `tests_dep` (`d`, `prog`), `extern_dep` (`d`, `prog`), `spin`,
`const_dropped`, `generic_const`, `macro_scope`, `tls_drop`, `tls_generic`, `tls_partial`, `aq/bin`. Each has `report`
(follows's output, with its exit status) and, where there is a caller, `caller_old/log` and `caller_new/log`. Scripts:
`mk.sh`, `run.sh CASE`, `caller.sh CASE`, `caller2.sh CASE OLD NEW`.
