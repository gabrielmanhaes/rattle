# Follows

This checks that one crate's contracts follow from another's: that every caller proved against the old contracts could
call the new functions instead, and stay proved. It is for reviewing a change to a crate by what its contracts
promise, rather than line by line, and for accepting a new implementation, perhaps an agent's, under contracts that it
may not weaken.

```sh
tools/follows/follows.sh //tools/follows/demo/linear:search //tools/follows/demo/binary:search
tools/follows/follows.sh HEAD~1://tools/follows/demo/linear:search //tools/follows/demo/linear:search   # a commit against the working tree
tools/follows/follows.sh //examples/zlib/variants/faster:codec //examples/zlib/variants/lean_zip:codec
```

Each side is `//PACKAGE[:NAME]` in the working tree, or `REV://PACKAGE[:NAME]` at a git revision. The two crates need
one name. Run it from Rattle's folder, the one with `MODULE.bazel`, with the compiler built. `--one-way` asks only
whether the old contracts follow from the new; `--json` prints the report as JSON; `--keep` leaves the generated crates
in `build/follows/work`. One run at a time builds there; a second waits.

## How it works

It asks two questions, and Bazel's builds answer both. The tool proves nothing itself.

**Do the old headers mean the same in the new crate?** A header is read where it stands, so `LIMIT` or `Pair` in it
means whatever the new crate's `LIMIT` or `Pair` is. The tool writes the new crate with each old header in place of
the new one, and has Bazel build what dependents read of it: its interface, layouts and contracts, where the compiler
has resolved every name and computed every value. Those have to be byte for byte what dependents read of the old crate
(`interface.bzl`). Anything else that differs, from a constant to a type's model, an import or a thread local that a
total function needs alive, makes them differ, and then no result counts.

**Does the new code keep the old contracts?** For each public function of the old crate, it writes the old header
again, word for word, beside the new function in its module, over a body that calls it. Bazel then builds that copy
like any crate. The goals of that call are the question: the old `requires` has to give the new one, and the new
`ensures` the old one, and the new function has to end wherever the old one had to, and panic only where it could. A
function follows if the build passes with it in, and its restated function is in the theorem that the build proved.
The tool asks the other way too, and says which way each function follows.

Together: a crate whose public functions have the old headers over the new code, which proves, and which its
dependents can't tell from the old crate but by its bodies. This is how zlib's variants state their contracts over
their implementations, by hand.

For each function it says one of these.

| Word | Means |
|---|---|
| *each follows from the other* | Both directions were shown. The two may still return different results, where the contracts allow it. |
| *new is at least as strong*, *new is stronger* | The old contract follows from the new one. The other way was not shown, or AnTT refuted it with values. |
| *DOES NOT FOLLOW* | A goal failed, and AnTT printed values at which the new contract holds and the old one doesn't. They are values of the clauses, and no run is shown to reach them. |
| *NOT SHOWN* | A goal failed, and the tactic found no such values. It may still follow, with a lemma. |
| *VACUOUS* | It was shown only because no caller can meet the old `requires`, or the new function can't return under it. |
| *REFUSED*, *UNKNOWN* | The tool can't ask, or can't trust the answer: see the reason. |
| *REMOVED in new* | The new crate has no such public function. |

It also says when the new contract fixes a function's result, or leaves it open: two calls with the same arguments may
return different results.

Exit status 0 means that every old contract follows, and nothing was refused, vacuous or unknown, and the new crate
has no new public function (which might hide an old one that a `use` brought). 1 means that some didn't, and 2 that
the tool couldn't ask, or failed.

## What it refuses

- Two crates whose dependents read different things, besides the old functions' contracts: any change outside
  function bodies, private functions and proofs that the compiler's output shows, such as a changed constant, type,
  spec or dependency, or a new public function. Comments, blank lines and moved code don't count.
- Crates whose rules, as Bazel reads them, allow different assumptions, whose root isn't `src/lib.rt`, or whose
  package has rules other than those that `rattle_library` writes. A crate that skips proofs, assumes foreign code or
  lists axioms isn't asked, nor is one that depends on such a crate outside the library. Two dependencies with one
  crate name have to be one crate. For a git revision, the crates below, the logic and the compiler have to be the
  same.
- New proofs that name the functions that the tool writes.
- This version refuses `specs/Allows.antt`, extern blocks, the Rust dialect, a returned `impl Trait`, `async`, `unsafe`
  and `asm` functions, starred and IO clauses, ghost parameters, `spec` clauses, generic impls, and parameters that
  are patterns. It doesn't restate the methods of traits, whose clauses are the trait's, which the comparison covers.

## Known limits

- A weak contract follows from much. Every contract allows running out of stack, and of heap unless a limit bans it.
- A caller can be proved against the new contract, but its proof as written may not check: a proof by hand can depend
  on how a clause is written, as zlib's `zip` does on `Inflates`. The restated function itself is such a proof.
- It covers direct calls. A function passed by name as a closure, or called through a pointer or a `dyn`, reads its
  clauses as bare predicates, which the restated function's goals may not match.
- Values that refute a goal ignore type invariants that the clauses don't state.
- It reads the compiler's errors, so a change to their wording can make it report *UNKNOWN*.

## Tests

`tests/cases.sh` edits a copy of `tests/base` one way at a time, and checks what the tool says of each function. Its
comments say which expectations changed after a run, and why.

`tests/attacks.sh` runs the pairs of crates in `tests/attacks`, which adversarial reviews wrote to get a change that
breaks a caller past the tool. Each has the report it gives now, as reviewed, and has to exit 1 or 2.
