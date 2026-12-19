# Limitations

What `follows` and this study do not establish, and where they could mislead. Ordered by how much they matter.

## What a "follows" result does not mean
- **Not behavioural equivalence.** Two implementations that each satisfy a contract may return different results
  where it is silent (`find`'s index; `clamp` above `high`; case `underspecified`). The pins probe says when a contract
  fixes a result; when it doesn't, behaviour may differ.
- **A partial function may never return.** For a `#[partial]` function, a new body of `loop {}` meets any contract,
  so it *follows* (and *fixes the result*); the vacuity probes catch contradictory contracts, not bodies that never
  return.
- **Only as strong as the old contract.** Every Rattle contract allows running out of stack, and of heap unless a
  limit bans it; an implementation that always aborts meets any such contract. Performance, memory, timing and side
  channels are outside contracts.
- **Direct calls only.** A function passed by name as a closure, or called through a pointer or `dyn`, reads its
  clauses as bare predicates; the restated function's goals may use the arguments' type facts, which those callers
  don't have.
- **A caller's proof text may still need editing.** Rattle links calls to the callee's exact contract (`refl`), so a
  hand-written caller proof can depend on a clause's form (E2 Z5: an equivalent respelling broke zlib's `zip` proofs).
- **"DOES NOT FOLLOW" values are logical witnesses** over the clauses' values (they ignore type invariants that the
  clauses don't state); no execution is shown to reach them. In our corpus most refutations of quantified clauses came
  out as NOT SHOWN instead, because `grind` rarely finds values for them.

## Coverage of the tool
- **The comparison is byte-exact.** Anything dependents read that differs besides the restated headers leaves every
  result UNKNOWN: a changed constant, type, spec or model; a renamed parameter; a `pub fn` in a private module;
  a crate below that differs (zlib's lean-zip codec against the faster one, whose crates below differ). Comments,
  moved code, private helpers and private imports don't count. Telling which item differs needs a decoder for the
  compiler's files, which this version doesn't have; it names only the file.
- **Refused constructs**: trait methods aren't restated (the comparison covers them), generic impls, `async`,
  `unsafe`, `asm`, IO and starred clauses, ghost parameters, `spec` clauses, `specs/Allows.antt`, the Rust dialect,
  extern blocks, crates whose root isn't `src/lib.rt`, BUILD packages with other rules, crate pairs with different
  names.
- **Two informal steps remain** in the argument that callers stay proved: that renaming a function preserves
  provability, and that the five files `interface.bzl` exposes are all that a dependent's compile and proof steps
  read (checked with `bazel aquery` for one caller; true of Rattle's rules today, not guaranteed for future ones).
- **The generator is unproved code**, trusted now only to put the old header at the right place; a wrong place gives
  UNKNOWN. Revisions 1–2, which also trusted it to judge meaning from text, failed 33 times in review rounds 0–2; revision 3 failed 6 times in round 3, in how it copied and placed things, not in judging meaning. All 39 are fixed; all but one are regression cases (the `export-subst` attack needs a commit, and was rerun by hand).
- **It reads compiler error text.** A change in the compiler's wording makes results UNKNOWN (safe), not wrong.
- **One crate at a time.** Changes that span crates are compared crate by crate, and a dependency that differs makes
  the result UNKNOWN in git mode.
- **Cost.** 4–6 Bazel builds per pair (10–20 s for small crates); the generated crate re-proves the implementation.

## Of the study
- **No human subjects.** Review experiments (E4a/b/c) used LLM agents as reviewers; they say nothing direct about
  human reviewers. With frontier and small models alike, reviewers detected every breaking change from the source diff
  alone, so we found no review-accuracy benefit (falsifier F5 triggered).
- **Small corpus.** 25 labelled cases on a 72-line crate, 11 mutants, 3 demo crates, zlib's codec headers. The search
  crate's proofs were easy; we did not measure an agent replacing a zlib-sized implementation.
- **One repository commit.** Rattle's upstream has one commit, so we could not mine how often contracts change
  together with bodies in practice.
- **Labels changed after runs:** two expectations in `cases.sh` were raised after the first run (the tool refuted
  lost `#[total]` marks with values where we had expected NOT SHOWN), and three were changed when the gate became
  default deny; all are commented in the script.
- **Upstream regression suites were not run** (they need ~100 GB of disk; 7–17 GB were free). We built and proved the
  standard library, zlib's programs, `tests/programs/separate/*` and every crate used here.
- **Model reviewing**: the "Astra 6.3" direction review requested by the user ran on a fallback model
  (claude-fable-5-2).
