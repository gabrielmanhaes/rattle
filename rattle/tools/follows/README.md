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
one name. Run it from this folder, with the compiler built.

## How it works

For each public function of the old crate, it writes a copy of the new crate with one more module, `restated`. There
the function's old header stands word for word, over a body that calls the new function. Bazel then builds that copy
like any crate. The goals of that call are the question: the old `requires` has to give the new one, and the new
`ensures` the old one, and the new function has to end, and panic, only where the old one could. A function follows if
the build passes with it in. The tool asks the other way too, and says which way each function follows.

This is how zlib's variants state their contracts over their implementations, by hand. The tool proves nothing
itself: the compiler and AnTT check what it writes, as they check any crate.

For each function it says one of these.

| Word | Means |
|---|---|
| *each follows from the other* | Both directions were shown. The two may still return different results, where the contracts allow it. |
| *new is at least as strong*, *new is stronger* | The old contract follows from the new one. The other way was not shown, or AnTT refuted it with values. |
| *DOES NOT FOLLOW* | A goal failed, and AnTT printed values at which the new contract holds and the old one doesn't. They are values of the clauses, and no run is shown to reach them. |
| *NOT SHOWN* | A goal failed, and the tactic found no such values. It may still follow, with a lemma. |
| *VACUOUS* | It was shown only because no caller can meet the old `requires`, or the new function can't return under it. |
| *REFUSED*, *UNKNOWN* | The tool can't ask: see the reason. |

It also says when the new contract fixes a function's result, or leaves it open: two calls with the same arguments may
return different results. Exit status 0 means that every old contract follows, and nothing was refused, vacuous or
unknown.

## What it refuses

The old header is read in the new crate, so whatever it reads there has to mean what it meant in the old crate.

- The two crates' `specs/` have to have the same bytes.
- A type, model, trait, impl of a trait, constant, static, alias or macro of the old crate that differs, or that the
  new crate lacks, refuses each function whose header names it, or names an item that names it, and so on. A constant
  that calls a function of the crate refuses those that name it, since a body may change its value.
- Each restated function states the old crate's mark, such as `#![total]`, as its own.
- The BUILD files have to allow the same assumptions: `axioms`, `logic`, `proved`, `unproved` and foreign code. A crate
  that skips proofs isn't asked. For a git revision, the crates below, the logic and the compiler have to be the same.
- This version refuses `specs/Allows.antt`, thread locals, a returned `impl Trait`, `async`, `unsafe` and `asm`
  functions, starred and IO clauses, ghost parameters, `spec` clauses, generic impls, and parameters that are patterns.
  It doesn't compare the methods of traits, whose clauses are the trait's.

## Known limits

- A weak contract follows from much. Every contract allows running out of stack, and of heap unless a limit bans it.
- It covers direct calls. A function passed by name as a closure, or called through a pointer or a `dyn`, reads its
  clauses as bare predicates, which the restated function's goals may not match.
- Values that refute a goal ignore type invariants that the clauses don't state.
- It reads the compiler's errors, so a change to their wording can make it report *UNKNOWN*.

## Tests

`tests/cases.sh` edits a copy of `tests/base` one way at a time, and checks what the tool says of each function. Each
expectation was written before its first run.
