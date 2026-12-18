# Adversarial review of `follows`: does the restated header still mean the same in the new crate?

Scope: ways that the old header's meaning could change silently inside the new crate. That covers name resolution, ghost imports, modules, models and impls, constants, specs outside `specs/`, attributes and re-exports.

All cases are under `rattle/build/follows/adv/AdversaryMeaning/caseX/{old,new}` (crate `x`). Each side builds and proves on its own. Run with `run.sh caseX`; the report is in `caseX/report`. To check each critical verdict, I wrote a **caller crate** that is proved against OLD and built the same source against NEW. These are under `callers/X/{old,new}` (crate `caller`). In every critical case below, the caller **proves against old and fails against new**, even though `follows.sh` certified the change (exit 0).

## Summary

| # | Attack | Tool says | Exit | Caller old → new | Verdict |
|---|---|---|---|---|---|
| A | file-level `ghost` import serves an inline module; new crate rebinds it | each follows from the other | 0 | proves → goal fails | **CRITICAL** |
| K | new crate adds `impl Model` for a type in the header (old had none) | old follows from new | 0 | proves → goal fails | **CRITICAL** |
| B | `impl Model for crate::Counter` changed (path-qualified owner) | each follows (all 7 fns) | 0 | proves → goal fails | **CRITICAL** |
| C | `const LIMIT = h()` where `use self::helper as h`; `helper`'s body changed | each follows from the other | 0 | proves → goal fails | **CRITICAL** |
| J | inherent associated const `impl Window { const ALL = helper(); }`, body changed | each follows from the other | 0 | proves → goal fails | **CRITICAL** |
| E | `lemmas/` file behind a `specs.` name changed; `specs/` identical | each follows from the other | 0 | proves → goal fails | **CRITICAL** |
| D | identical `lemmas/` file reads `Rattle.x.types.LIMIT`; `LIMIT` changed | each follows (the note even lists `const LIMIT differs`) | 0 | proves → goal fails | **CRITICAL** |
| F | `impl Score for Card { ghost value = .. }` changed; trait method contract changes at `Card` | each follows; note only | 0 | proves → goal fails | **CRITICAL** |
| R | `pub use a::f;` → `pub use b::f;` (public path `x::f` now has a weaker contract) | each follows (a::f, b::f) | 0 | proves → goal fails | **CRITICAL** |
| G | `#![dialect(Rust)]` added inside `pub mod m`: `<T>` now means `T: Drop` | each follows from the other | 0 | proves → "`L` doesn't implement `Drop`" | **CRITICAL** (precondition strengthened at the type level) |
| S | new crate defines `struct bool` (shadows the primitive) with a lossy model | old follows from new | 0 | proves → "expected `bool`, found `bool`" | **CRITICAL** (loud at callers, but certified) |
| H | `pub mod m` → `mod m` | each follows from the other | 0 | proves → "nothing named `m` is in scope" | critical by the letter (API reachability, not a contract) |
| I | new root item `Pair` shadows `pub use a::*`'s `Pair` | UNKNOWN (`Pair` could mean more than one thing) | 1 | n/a | acceptable refusal |
| Q | `pub const fn` → `pub fn` | UNKNOWN (only a `const fn` can be called here) | 1 | n/a | acceptable refusal |

## Critical failures, ranked

### A. A file-level ghost import reaches an inline module, and isn't compared (most silent)

`caseA`. Both crates have `specs` with `small = 10` and `big = 200`, byte-identical.
- old `src/lib.rt`: `ghost { from Rattle.x.specs use small as bound };` then `pub mod m { pub fn f(x: u8) -> u8 ensures { result ≤ bound } .. }`.
- new: the same, but `use big as bound`, and `f` returns up to 200.

Output: `m::f: each follows from the other`, exit 0. The caller `x::m::f(250)` with `ensures { result ≤ 10 }` proves against old and fails against new.

Root cause:
- A `ghost { .. }` import "serves all of the file, module, trait or impl that it is in", so the root's import also scopes the inline `m`.
- `restate::write` (restate.rt:388) copies only the authority module's **own** `ghost_uses`, here those of `m`, which are empty. The restated module, nested in the new `m`, therefore inherits the **new** file's import.
- `Module.ghost_uses` is never compared between the crates, for any module.
- Fix: compare every enclosing module's ghost imports in the same file, or copy all of them and refuse when the new crate has a differing one in scope.

### K. A trait impl that only the new crate has (Model, and also Owns or any impl that gives meaning to a type)

`caseK`. Both crates have `#[derive(Drop)] pub struct Pair { pub a: u8, pub b: u8 }` and `pub fn keep(p: Pair) -> Pair ensures { result ≡ p }`. The new crate adds `impl core::marker::Model for Pair { ghost Value = { ℕ }; ghost Pair = { λ a b. a }; }` and returns `b: 0`.

Output: `keep: old follows from new; the other way: refused`, exit 0. The caller reads `keep(Pair{a:1,b:2})` and gets `b ≡ 2`; that proves against old and fails against new.

Root cause: restate.rt:110-114. The comment says "Items that only the implementation has can't change what the authority's text says", and the taint loop iterates only `authority.declared`. That assumption is false for impls: an impl attaches to a type that the authority already names, and changes what `≡` means on it. The reverse direction refuses, but nothing makes the forward direction refuse, so the exit status is 0.

### B. The taint of an impl is the first word of its self type

`caseB` is `tests/base` with `pub count`. The impl is written `impl core::marker::Model for crate::Counter`. The new crate's model is `λ count. 255 - count`, and the bodies are adjusted so that the new crate proves: `new` sets 255, `bump` decrements, `get` returns `255 - count`.

Output: every function, including `Counter::new/bump/get`, says "each follows", exit 0. The note does say `impl core::marker::Model for crate::Counter differs`. A caller that destructures `x::Counter::new()` gets `count ≡ 0`, which proves against old and fails against new.

Root cause: inventory.rt:205/215 sets `names: vec![first_word(&owner)]`, so `crate::Counter` taints `crate`, `self::X` taints `self`, and `m::X` taints `m`. A blanket `impl<T: ..> Tr for T` taints only `T`, so it misses every header that names a concrete type it covers. Fix: use the last path segment, or better, resolve the type; and treat a blanket impl as tainting every type.

### C / J. Computed constants that the `computed` check misses

- `caseC`: `use self::helper as h; const fn helper() -> u8 { 200 } pub const LIMIT: u8 = h();` with `capped` `ensures { result ≤ types.LIMIT }`. The new crate's `helper` returns 250.
- `caseJ`: `impl Window { pub const ALL: u8 = helper(); }` with `ensures { result ≤ types.impl-Window-ALL }`. The new crate's `helper` returns 250.

Both report "each follows from the other", exit 0. A caller of `capped(250)` that needs `≤ 200` proves against old and fails against new.

Root cause: restate.rt:115.
- `computed` holds only for keys containing `": const "` / `": static "`, and only if the const's text has one of the authority's function **names** literally.
- An alias (`use .. as h`), a macro, or a trait method (trait impl methods aren't in `functions`) bypasses it.
- Associated consts live in the `(not functions)` declared item of an inherent impl, or in a trait impl's declared item, which is never `computed`.
- Fix: treat any const or static whose initializer calls anything at all as computed. Better, compare the evaluated values.

### E / D. `lemmas/` is part of the crate's specs, but `follows` never reads it

- `caseE`: `specs/Lib.antt` (identical) has `pub mod Lemmas` and `pub from Lemmas.Bound use cap`, and `lemmas/Bound.antt` has `cap = 200` in old and 250 in new. The header says `ensures { result ≤ specs.cap }`.
- `caseD`: `lemmas/Bound.antt` is **identical**, `from Rattle.x.types use LIMIT; cap = LIMIT`, and `const LIMIT` is 200 → 250. The report's note even says `const LIMIT differs`, but nothing is refused, because the check "the specs read the crate's types" (restate.rt, `.contains(".types")`) scans only `specs/`.

Both report "each follows", exit 0, and the caller breaks.

Root cause: `files_of` in follows.sh:87 lists `src specs proofs/Lib.antt` only. The `inventory` treats only the `specs/` prefix as specs. `bazel/rules.bzl:396` puts `lemmas/**/*.antt` into the crate's `specs` too, and the reference says that clauses and specs can import `Rattle.CRATE.specs.Lemmas.*`. Fix: include `lemmas/` in the byte-identity check and in the `.types` scan.

In a first attempt, `from Rattle.x use types as t` inside `specs/` was rejected by AnTT ("not found"). So the `.types` substring check holds for `specs/` itself, as far as I tried.

### F. A trait impl's ghost member changes what a trait method's contract means, and the result is only a note

`caseF`. `pub trait Score { ghost value: { Self → ℕ }; fn score(&self) -> u8 ensures { result ≡ value self.now }; }` and `impl Score for Card { ghost value = { λ it. it.rank }; .. }`. In the new crate the impl's `value` is `λ it. 0` and `score` returns 0.

Output: the only free function `larger` follows, the note says `impl Score for Card differs`, exit 0, and the final line is "Every old contract follows". The caller `Card{rank:5}.score() ≡ 5` proves against old and fails against new.

Root cause:
- The methods of trait impls are not inventoried as functions (inventory.rt, the `Some(_)` branch).
- An impl's difference only taints names, and nothing else counts: `notes` doesn't affect `failing` (follows.sh:367-379).
- The README says that trait methods aren't compared "since their clauses are the trait's". But at a concrete type the clauses read the impl's ghost members. So when any trait impl, model, type or trait differs, or exists only on one side, it should at least make the exit status nonzero, even when no restated header names it.

### R. Re-exports are a public path to a function, and they're never compared

`caseR`. Both crates have `pub mod a { pub fn f(x) ensures { result ≡ x } }` and `pub mod b { pub fn f(x) ensures { result ≤ x } }`. The old root has `pub use a::f;` and the new has `pub use b::f;`.

Output: `a::f` and `b::f` both "each follows", exit 0. The caller `x::f(3) ≡ 3` breaks.

Root cause: functions are keyed by their definition path. `use` items (inventory.rt:249) only feed taint propagation and are never compared. Fix: compute the crate's public paths, re-exports included, and compare by those.

### G. An inner attribute on a non-root module, here `#![dialect(Rust)]`, changes how the header reads

`caseG`. Both crates have `pub mod m { pub fn id<T>(x: T) -> T ensures { result ≡ x } }`, and the new crate adds `#![dialect(Rust)]` inside `m`.

Output: "each follows", exit 0. The caller that passes a linear `L` proves against old and against new fails: "`L` doesn't implement `Drop`". The dialect's `implicit_drop` makes `<T>` mean `T: Drop`, and `implicit_unconditional` makes `F: Fn(..)` mean `+ Unconditional`. Both strengthen what callers must meet. The restated module sits inside `m` and inherits the dialect, so it reads the old header with the new meaning.

Root cause: inventory.rt:256-266 ignores a non-root module's inner attributes unless they are marks. Fix: compare each module's inner attributes, or refuse when they differ.

### S. A new item shadows a primitive or prelude name in the header

`caseS`. The old crate has `pub fn keep(p: bool) -> bool ensures { result ≡ p }`. The new crate defines `pub struct bool { pub a: u8, pub b: u8 }`, with a model `λ a b. a` and the same `keep`.

Output: `keep: old follows from new; the other way: refused`, exit 0. The caller `x::keep(true)` fails against new: "expected `bool`, found `bool`".

Root cause: the signature is compared as text, and the restated module's `use super::*` (restate.rt:377) brings in new-only items. Those shadow the prelude and primitives in the copied header. This break is loud at a caller's compile time, but the certification is still wrong. Fix: refuse when the new module declares a name that the old header reads but the old module didn't declare.

### H. Module visibility isn't compared

`caseH`: `pub mod m` → `mod m`. Output: "each follows", exit 0, and the caller fails with "nothing named `m` is in scope". This is a reachability break rather than a contract break. I list it because exit 0 claims that every old caller is fine. Root cause: `ItemKind::Module` (inventory.rt:238) records only the name.

## Acceptable refusals and non-issues

- **I** (`caseI`): a new root `struct Pair` shadows the `Pair` from `pub use a::*`. The restated module then has two globs, so the result is UNKNOWN: "`Pair` could mean more than one thing". The same mechanism makes most glob or explicit-`use` respellings fail closed. An explicit `use` that the old crate had is copied into `restated` and wins over the glob, so the old item is what gets named.
- **Q** (`caseQ`): `const fn` → `fn` gives UNKNOWN, because the restated `const fn` can't call the new crate's `fn`.
- Moving a method's impl between modules (`impl m::C` at the root ↔ `impl C` inside `m`) keeps the key, but the check "its impl's header differs" refuses it. Moving a function to a new module path makes it REMOVED. Reasoned from `plan`; not run.
- `pub(crate)` is `Visibility::Restricted`, which is not public, so it is refused. Reasoned from the source; not run.
- `#[track_caller]` is copied with the header. It only adds a hidden parameter and changes no clause. Not run.
- Crate-level `#![..]` attributes are compared as exact strings, so equivalent respellings are refused (a usability issue, not a soundness one).
- Usability: a function's `words` include its doc comments (the header starts at the first attribute). So a tainted name that only a doc comment mentions refuses the function anyway.
