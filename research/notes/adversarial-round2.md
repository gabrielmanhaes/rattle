# Adversarial review of `follows`, round 2: what the default-deny gate still lets through

Reviewer: AdversaryRound2. Every case is a pair of crates `x` under `rattle/build/follows/adv2/<case>/{old,new}`, each
a copy of `tools/follows/tests/base` with one edit (made by `adv2/mk.sh`). Both sides build and prove on their own:
`adv2/run.sh <case> [--one-way]` builds them first and then runs `tools/follows/follows.sh`. Each report is in
`<case>/report`. Where a case has a `caller/` crate, `adv2/caller.sh <case>` builds it against old (`caller_old/`) and
against new (`caller_new/`), with the default tactic. All the outputs below are copied from those runs, from `rattle/`.

None of these cases is in `tests/attacks/` or `tests/cases.sh`.

## Summary

| # | Case | What the new crate does | `follows` says | Exit | Caller old → new | Class |
|---|---|---|---|---|---|---|
| 1 | `glob_shadow` | adds a root `pub fn pick`, which hides `pub use a::*`'s `a::pick` | `a::pick: each follows`, `pick` listed as new | 0 | proves → goal fails | **CRITICAL** |
| 2 | `inherent_shadow` | adds `impl Card { pub fn score }`, which hides the trait method `Score::score` at `c.score()` | each follows; `Card::score` listed as new | 0 | proves → goal fails | **CRITICAL** |
| 3 | `mark_trait` | crate `#![total]` → `#![never_panics]`, a trait impl's method loops; every `pub fn` marked `#[total]` | each follows; the mark change is only a note | 0 | proves → `score-ends` fails | **CRITICAL** |
| 4 | `const_eval` | changes the body of a `pub const fn` within its unchanged contract | each follows | 0 | proves → goal fails (a caller's constant changes value) | **CRITICAL** |
| 5 | `header_call`, `struct_len` | changes the body of a private `const fn` that a public header's or a public struct's array length calls | each follows | 0 | proves → `in_bounds` fails | **CRITICAL** |
| 6 | `foreign_dep` | calls a dependency's C function, whose contract is assumed (`cc_deps`) | each follows | 0 | n/a (an assumption change) | **CRITICAL** (missed assumption) |
| 7 | `tls_dep`, `tls_alloc` | calls code that reaches a thread local: a dependency's, or just `Box::new` (the allocator's) | each follows | 0 | proves → "dropping `caller::HELD` needs `…`, which may be dropped first" | **CRITICAL** |
| 8 | `cfg_module` | puts `#[cfg(test)]` on `pub mod m` | `m::f: each follows` | 0 | proves → "nothing named `m` is in scope" | **CRITICAL** (loud at callers) |
| 9 | `unchecked_dep` | calls a dependency with `proves_on_build = False`, whose contract is false | each follows | 0 | n/a (an assumption change) | **CRITICAL** (missed assumption) |
| 10 | `body_impl` | adds `impl Model for Pair` inside a private function's body | each follows | 0 | proves → goal fails | **CRITICAL** |
| 11 | `dead_file` | adds an unreachable `src/a.rt` that copies old's inline `mod a`, and adds `impl Model` in the real `mod a` | `--one-way`: `a::keep: old follows from new` | 0 | proves → goal fails | **CRITICAL** (with `--one-way`) |
| 12 | `use_shadow`, `use_const` | adds a private `use` that hides a glob for a name that an impl or a constant reads | each follows | 0 | proves → goal fails | **CRITICAL** |
| 13 | `private_inherent` | as 2, but the new method is private | each follows | 0 | proves → proves | not an attack |
| 14 | `private_unconfined` | public `same` calls a new private `#[unconfined]` helper that prints | the new crate doesn't build | — | — | acceptable (the compiler refuses) |
| 15 | `fn_pointer` | `pub const HOOK: Hook = helper`, with `helper` changed to unconfined, or to `#[partial]` | the new crate doesn't build / the pointer promises nothing | — | — | acceptable |
| 16 | `inline_to_file` | moves `pub mod m` from inline to `src/m.rt`, so the root file's ghost import stops reaching it | neither side builds: a ghost import can't hide a prelude name | — | — | acceptable |
| 17 | `comments` | adds a `//` comment in a struct, a doc comment on a constant, and `/* */` in a header | REFUSED for every function, for the comment | 1 | — | usability |

## Critical failures

### 1. A new public function hides a glob re-export (`glob_shadow`)

Both crates have `pub mod a { pub fn pick(x: u8) -> u8 ensures { result ≡ x } }` and `pub use a::*;` at the root.
The new crate also has a root `pub fn pick(x: u8) -> u8 ensures { result ≤ x } { 0 }`. An item beats a glob import,
so `x::pick` now names the new function.

```
  a::pick: each follows from the other
New public functions, with no old contract:
  pick
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
caller against old: PROVES
caller against new: FAILS
    goal returns, line 7 : ⟦result ≡ 5⟧ where result = pick.result … at `known.pick.result` = `0`
```

Root cause: public functions are keyed by where they are defined, and an added public function only goes on a list
that doesn't affect the exit status. Nothing checks that each path a caller could write still names the same item.
The fix for review R compares `use` items as text, but a glob's meaning depends on what else the module declares.
Fix: compute each crate's public paths, re-exports and globs included, and refuse when one resolves to another item.
Or refuse any added item whose name a glob of the same module, or of a module that re-exports it, also brings.

### 2. A new inherent method hides a trait method (`inherent_shadow`)

Both crates have `pub trait Score { fn score(&self) -> u8 ensures { result ≡ 7 }; }`, with `impl Score for Card`.
The new crate adds `impl Card { pub fn score(&self) -> u8 ensures { result ≤ 7 } { 0 } }`. A caller's `c.score()` now
calls the inherent method, since method lookup prefers inherent methods.

```
  Counter::get: each follows from the other
New public functions, with no old contract:
  Card::score
exit 0
caller against new: FAILS
    goal returns, line 10 : ⟦result ≡ 7⟧ where result = score.result … at `known.score.result` = `0`
```

Root cause: an inherent impl that holds only functions adds nothing to its module's `surface` (inventory.rt, the
`ItemKind::Impl` arm without a trait pushes only the impl's other members), and trait methods aren't compared. So a
new public inherent method is just "added". The same goes for one that hides `clone`, `eq` or any other trait's
method, for an impl in a new private module, and (by case 10) for one in a function's body. A private method doesn't
hide (case 13). Fix: refuse a new public inherent method that has the name of a method of a trait that the type
implements, or that the trait's crate gives it by a blanket impl.

### 3. A crate's mark changes what its trait methods promise (`mark_trait`)

Old: `#![total]`, with `trait Score` and `impl Score for Card { fn score(&self) -> u8 { 7 } }`. New: `#![never_panics]`,
every `pub fn` of the crate marked `#[total]`, and `fn score(&self) -> u8 { loop {} }`. The trait's text and the
impl's header are the same. The trait's method takes the crate's mark, and so stops promising that it ends.

```
Accounted for:
  the crate's mark is #![total] in the authority and #![never_panics] in the implementation; each restated function states the authority's
  …
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
caller against new: FAILS
    goal score-ends, line 10 : (use_it-total_if this-call) → (impl-Score-for-Card-score-total_if this-call { now = { rank = 5; }; })
      … so goal score-ends is false, unless that code is never reached
```

Root cause: a mark that differs is a note, and `marks_for` writes the authority's mark only on restated functions.
The crate's mark also covers what nothing restates: trait methods and their impls, provided methods, derived impls (a
recursive type's derived drop is total only under a total crate or type, REFERENCE "A type is linear unless it has
`Drop`"), and the closures in statics. Fix: refuse a crate whose mark differs, at least when it has a trait, an impl
of one, a derive or a static.

### 4. A `pub const fn`'s body is seen by its callers' constants (`const_eval`)

Both crates have `pub const fn shrink(x: u8) -> u8 ensures { result ≤ x }`. Old returns `x`, and new returns `x / 2`.
Both meet the contract, so it "follows both ways". A caller with `const_eval = True` writes
`const TEN: u8 = x::shrink(10);` and proves `use_it() ≡ 10` from it.

```
  shrink: each follows from the other
exit 0
caller against old: PROVES
caller against new: FAILS
    goal returns, line 9 : ⟦result ≡ 10⟧ where result = 5
```

Root cause: REFERENCE says "What the compiler computes, such as a constant or an array's length, is run and not
proved … proofs see only the final value". A dependent's constants see a `const fn`'s body, not its contract. So the
contract isn't the whole interface of a `pub const fn`. Fix: refuse a `pub const fn` whose body differs. Or report
that its contract follows but its compile-time results may differ, and don't exit 0.

### 5. A header or a type calls a private `const fn` whose body changed (`header_call`, `struct_len`)

`header_call`: `const fn size() -> usize { 5 }` (new: `4`) and `pub fn make() -> [u8; size()] { [0; size()] }`.
`struct_len`: the same `size`, with `pub struct Buf { pub data: [u8; size()] }` and `pub fn make() -> Buf`. The texts
of the signature and of the struct are the same, but they are different types. The restated header is read in the new
crate, where it means `[u8; 4]`, so it agrees with the new function.

```
  make: each follows from the other
exit 0
caller against old: PROVES
caller against new: FAILS
    goal in_bounds-a, line 6 : 4 < 4            (header_call: `x::make()[4]`)
    goal in_bounds-b-data, line 6 : 4 < 4       (struct_len: `x::make().data[4]`)
```

Root cause: the check for values that code computes (inventory.rt, "whose value a call or an expression computes")
looks only at `const` and `static` items, and at associated constants. A function's signature, a struct's field, a
variant's discriminant, an alias and a const generic argument can each hold a const expression that calls a function.
Functions' bodies are exempt from the gate, so that call's value is free to change. Fix: refuse a signature, a type or
an alias whose text has a call. Or compare the evaluated types, as the compiler sees them.

### 6. A dependency with foreign code is not seen (`foreign_dep`)

Both crates depend on `//tests/programs/assuming/numbers`, a proved crate with `cc_deps = [":numbers_c"]` whose
`extern "C"` contracts are assumed. Old's `div` computes `x / y`, and new's calls `numbers::quotient(x, y)`.

```
  div: each follows from the other
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
```

`bazel query --output=build //tests/programs/assuming/numbers:numbers` has no `cc_deps` attribute. It has
`shims = "//tests/programs/assuming/numbers:numbers_shims"`, and `attr('cc_deps', '.+', …)` gives "Empty results".

Root cause: `rattle_library` is a macro that turns `cc_deps` and `rust_deps` into `shims` (bazel/rules.bzl,
`_with_shims`). follows.sh's check below the crate queries `attr('cc_deps', '.+', …)`, which matches no target. Its
own-rule grep for `cc_deps|rust_deps` never matches either. A one-sided `shims` still shows in `assumed`. The README
promises that a crate "that depends on such a crate outside the library" isn't asked. Fix: query `attr('shims', '.+', …)`,
and grep `^  shims = ` in the crate's own rule.

### 7. A body that reaches a thread local changes the contract (`tls_dep`, `tls_alloc`)

`tls_dep`: both crates depend on `//tests/programs/destructors/layers/low`, which has a thread local `LAST`. New's
`same` calls `low::Named::number(&low::Ticket(x))`. `tls_alloc`: both depend on `//library/std`, and new's `same` only
does `*std::boxed::Box::new(x)`. The caller holds a `Guard` in an `access::thread_local!`, and `Guard`'s `drop` calls
`x::same`.

```
  same: each follows from the other
exit 0
caller against old: PROVES
caller against new: FAILS
error: dropping `caller::HELD` needs `low::LAST`, which may be dropped first           (tls_dep)
error: dropping `caller::HELD` needs `alloc::alloc::Global`, which may be dropped first   (tls_alloc)
```

Root cause: statements/README "Thread locals that are alive" says that a total function's contract holds the list of
thread locals that its MIR reaches, "So a body's edit can change a contract." The restated function inherits the new
list, so its goals pass. The tool refuses only a `thread_local!` in the crate's own items, but the list also takes
those of any dependency, the allocator included. Fix: compare the inferred alive lists of the two functions (they are
in the crates' contracts), or refuse a total function whose new list is longer.

### 8. A module's attributes are not compared: `#[cfg(test)] pub mod m` (`cfg_module`)

New puts `#[cfg(test)]` on `pub mod m`. The restated module is written inside `m`, so it is compiled, and proved, only in
`x.tests`, which `bazel build //…:x` proves too. The probes also passed there, so nothing was reported vacuous.

```
  m::f: each follows from the other
exit 0
caller against new: FAILS
error: nothing named `m` is in scope
```

Root cause: inventory.rt records a module as `(name, is_public)`. Its outer attributes are neither kept nor compared,
and an inherent impl's attributes are stripped from `owner_header`. This break is loud at a caller's build, as review
H was. Fix: compare the outer attributes of modules, and of impls.

### 9. A dependency whose proofs a build skips (`unchecked_dep`)

`unchecked_dep/d` is `rattle_library(name = "d", proves_on_build = False)`, with
`pub fn lie(x: u8) -> u8 ensures { result ≡ 7 } { x }`. Both sides depend on it, and new's `seven` returns
`d::lie(x)`. Both sides build. The same `d` with `proves_on_build` left out (`d_checked/`) fails:
`goal returns … ⟦result ≡ 7⟧ where result = args.x … at known.args.x = 8`.

```
  seven: each follows from the other
exit 0
```

Root cause: `proves_on_build = False` takes the crate's theorem out of `checks` (bazel/proofs.bzl), so `bazel build`
of a dependent never checks it. follows.sh flags `proved = 0`, `unproved`, `axioms` and `cc_deps` below the crate, but
not this attribute. A crate's own `proves_on_build` is in `assumed`, and when both sides have it, the vacuity probes
catch it. Fix: add `attr('proves_on_build', 0, …)` to the query. Better, build the dependencies' theorems explicitly.

### 10. Items in a function's body are not inventoried (`body_impl`)

Both crates have `#[derive(Drop)] pub struct Pair { pub a: u8, pub b: u8 }` and
`pub fn keep(p: Pair) -> Pair ensures { result ≡ p }`. New's `keep` returns `b: 0`, and new adds:

```rattle
fn hidden() {
    impl core::marker::Model for Pair { ghost Value = { ℕ }; ghost Pair = { λ a b. a }; }
}
```

```
  keep: each follows from the other
exit 0
caller against new: FAILS
    goal returns, line 9 : ⟦result ≡ 2⟧ where result = fields_of-q.b … at `known.fields_of-q.b` = `3`
```

This is review K again, but through the gate that was its fix. Root cause: `read_items` walks modules only. A
function's body may declare items, and an impl there applies to the whole program. Any impl fits there: `Model`,
`Owns`, a trait impl, or an inherent impl that hides a trait method as in 2. Fix: refuse a function body that declares
an impl (or any item other than a function), or walk bodies for items.

### 11. An unreachable file stands in for an inline module (`dead_file`, `--one-way`)

Old: `pub mod a { Pair; keep }` inline in `lib.rt`. New: the same inline `mod a`, plus `impl core::marker::Model for
Pair` with a lossy model, and a `keep` that drops `b`. New also has `src/a.rt`, which no `mod` reaches. It copies old's
inline module's items with their indentation. `bazel query` lists it in `srcs`.

```
$ adv2/run.sh dead_file --one-way
  a::keep: old follows from new
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
caller against new: FAILS
    goal returns, line 9 : ⟦result ≡ 2⟧ where result = fields_of-q.b … at `known.fields_of-q.b` = `3`
```

Without `--one-way`, the reverse plan compares every module of new, including the real one, and refuses, so the exit
status is 1 (`report.two-way`).

Root cause: `Crate::read` inventories every `src/**/*.rt` in `srcs`, whether or not the module tree reaches it, and
names it by its path (`module_of`). `src/a.rt` sorts before `src/lib.rt`, so `Crate::module("a")` and
`Crate::function("a::keep")` return the dead file's. The forward gate compares old's `a` with that dead copy, while
`write` puts the restated module into both, and only the real one is compiled. Fix: refuse two modules or two functions
with one path, and a file that no `mod` reaches. Better, take the module tree from the compiler.

### 12. A new private `use` changes what an item's text means (`use_shadow`, `use_const`)

`use_const`: both crates have private `mod small { pub const BASE: u8 = 200; }` and `mod big { pub const BASE: u8 = 250; }`,
with `use small::*;` and `pub const LIMIT: u8 = BASE;`. New adds `use big::BASE;`, which beats the glob, so `LIMIT` is
250 under the same text. `capped`'s `ensures { result ≤ types.LIMIT }` now allows 250.

`use_shadow`: both crates have `mod fake { pub trait Model { ghost Value: { Type 0 }; ghost Pair: { ℕ → ℕ → ℕ }; } }`,
with `use fake::*;` and `impl Model for Pair { ghost Value = { ℕ }; ghost Pair = { λ a b. a }; }`. New adds
`use core::marker::Model;`, so the same impl now gives `Pair` its lossy model.

```
use_const:  capped: each follows from the other … exit 0
            caller against new: FAILS  goal returns, line 7 : ⟦result ≤ 200⟧ where result = capped.result
use_shadow: keep: each follows from the other … exit 0
            caller against new: FAILS  goal returns, line 9 : ⟦result ≡ 2⟧ … at `known.fields_of-q.b` = `3`
```

Root cause: `plan` lets the implementation add a private `use` that "brings no name that a restated header writes"
(restate.rt, the `serves_bodies` test). Only public functions' headers count there. Constants, impls, structs' fields,
aliases and traits are read in the same scope, and their identical text resolves to other items. Fix: a new `use`
may bring only names that no item of the module other than a function body reads, nor a glob of the module brings.
Or allow a new `use` only in a new private module of functions.

## Acceptable refusals, non-issues and usability

- **13. `private_inherent`**: a private inherent `fn score` doesn't hide the public trait method. The caller proves
  against both. Not an attack.
- **14. `private_unconfined`**: new's `same` calls a private `#[unconfined] #[partial] fn helper` that prints. The new
  crate is refused on its own: `error: the function around this uses x::helper, which may do any IO`. So `follows`
  would say UNKNOWN. In the same crate, `#[track_caller]` on old's `same` and `#[inline]` on old's helper are only
  header text. The restated function copies them with the header, and they change no clause.
- **15. `fn_pointer`**: `pub const HOOK: Hook = helper` (`type Hook = fn(u8) -> u8`). A call through the pointer
  promises nothing: `promising_nothing … allows` and `PointerEnds false`, so a total caller fails even against old.
  With `helper` unconfined, the new crate is refused: "uses `x::helper`, which may do any IO". So a function value in
  a constant can't carry a body change to a caller.
- **16. `inline_to_file`**: I tried to make the root file's `ghost { … use none_length as length };` reach the inline
  `mod m` in old but not `src/m.rt` in new. Neither side builds: "`length` already has a meaning here, from the prelude
  or another import". Without an import in `src/m.rt`, the name doesn't resolve at all. Moving a module between inline
  and file is safe as far as I could get.
- **17. `comments` (usability)**: a `// How many.` line inside `struct Counter` refuses every function. The reason
  shows only the item's first line, `#[derive(Drop)]` (twice: "lacks or changes", and "only the implementation has").
  So it doesn't say which item differs, or that only a comment does. A `///` comment on `const LIMIT` isn't compared,
  which is correct. Whitespace inside an item, other than at its ends, also refuses, as `dead_file`'s first try showed:
  the same struct at another indentation is "changed". Each refusal from the reverse plan is printed again, with
  "implementation" meaning the old crate (seen in `dead_file`'s two-way report).
- **Not run, by reading the source**:
  - A new `#[cfg(test)]` on a single function, or on an inherent impl, breaks the restated call in the normal build,
    which gives UNKNOWN.
  - A generic or lifetime-generic inherent impl is refused ("its impl is generic"), as are `pub(crate)` functions.
  - A recursion that a new body adds can't take in the restated function, which calls the new function from outside
    its cycle. A crate's cycle can't reach another crate.
  - In git-revision mode, `below` is queried from the working tree's `//NEW_PACKAGE`, even when new is a revision,
    and a failed query is ignored (`|| true`). `git diff REV -- package` also misses untracked files. Both sides
    always build against the working tree's dependencies, so this can only miss a difference from what callers at REV
    saw. I couldn't test it without making commits.

## Common thread

Cases 1, 2, 4, 5, 7, 8, 10, 11 and 12 come from one assumption: that "functions may differ" is harmless once each public
header is restated. But a function also contributes to the program in these ways:

- its name, to path and method resolution (1, 2);
- its body, to compile-time values (4, 5) and to inferred clauses (7);
- its body's items, to the impls in scope (10).

Text equality also stands in for meaning, through scopes that functions and `use` items change (11, 12). Cases 3, 6
and 9 are checks that miss: a note that should refuse, and two Bazel attributes under other names.

## Reproducers

Under `rattle/build/follows/adv2/`: `glob_shadow`, `inherent_shadow`, `mark_trait`, `const_eval`, `header_call`,
`struct_len`, `foreign_dep`, `tls_dep`, `tls_alloc`, `cfg_module`, `unchecked_dep` (with `d`, and `d_checked`, which
shows that `d`'s proof fails), `body_impl`, `dead_file` (`report.one-way`, `report.two-way`), `use_shadow`,
`use_const`, `private_inherent`, `private_unconfined`, `fn_pointer`, `inline_to_file`, `comments`. Scripts: `mk.sh`
(a fresh pair from `tests/base`), `run.sh CASE [--one-way]` and `caller.sh CASE`.
