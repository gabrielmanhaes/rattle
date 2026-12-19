# Design decisions

Inputs: research/notes/src-*.md (source investigation), research/notes/prior-art-*.md, and five adversarial
reviews (research/notes/review-*.md). This file records what we chose and why. It supersedes DESIGN_DRAFT.md.

## The question each check answers

"Does contract A follow from implementation I's contract, for every caller that calls `f` directly?"
Rattle's own word for this is *follows* (`rattle/logic/statements/src/Proofs/Refinement.antt:73-78`,
record `Follows`; rule `Restating` in `rattle/logic/descriptions/src/Linking/Refinement.antt:43-62`).
We do not use "refinement" (the backend's theorem), "verdict" or "claim" (taken), "equivalent" or "safe".

## D1. Mechanism: restate A's headers over I's code, and let the compiler prove it
For each function `f` of A, the harness has a function with A's header, verbatim, and a body that calls I's `f`.
The compiler's own call rule then produces the goals (`-requires` of the call, `returns`, `-ends`, `-allowed`...),
the crate's tactic answers them, and AnTT checks the answers. This is the idiom that zlib's variants already
write by hand (`examples/zlib/variants/*/src/lib.rt`). No new rule, no new trusted code in the logic or compiler.
Rejected: stating `Follows` directly over two crates' `f-contract` terms — the two crates' types, `f-Generics`
records and traits are distinct nominal types (src-frontend-cli §6.1, review-AlternativesReview §2), so it fails
on generic functions and crate-local types and depends on provisional generated forms.

## D2. Where the restatement lives: a copy of I's crate, plus one module
The harness is a verbatim copy of I's package (src/, specs/, proofs/, lemmas/, BUILD.bazel with labels made
absolute) with one added module `restated` at the crate root. So crate-local types, models and traits are I's
(shared, not duplicated), private functions and inherent methods can be restated, and I's own lemmas and
default tactic are available to the restated goals.
Rejected: a separate wrapper crate above I (review-SoundnessAdversary's preferred form). It takes A's environment
for free, but (a) every spec helper becomes a second, distinct constant, so an unchanged recursive helper such as
`below` makes the goal need induction and the check reports "not shown" for unchanged contracts; (b) it cannot
restate methods or private functions; (c) it needs AnTT text rewriting of A's spec imports.

## D3. A's environment is carried explicitly, or the function is refused
The cost of D2 is that the restated module sits in I's crate. Everything I's crate supplies that A's contract
depends on is compared, and any difference refuses the affected functions (reported, never "follows"):
- Effective marks: A's own mark, or else A's crate default (`#![total]`, `#![never_panics]`), is written on each
  restated function; `#[partial]` is written where A has none and I's crate has a default.
- `specs/`: A's and I's spec trees must have the same bytes (after a crate-name rename when the two crates are
  named differently). Otherwise every function is refused: "specs differ: FILE…". (A changed helper with an
  unchanged clause text is exactly this case; the result is an explicit refusal, not "follows".)
- Constants, statics, types, models, traits, impls of `Owns`/`Model`, ghost fields: compared by text; any
  difference refuses each function whose header names one of them, and all functions if A's specs import the
  crate's `types`.
- `specs/Allows.antt` on either side, `thread_local!`, a returned `impl Trait`, `async`, `spec` clauses, IO or
  starred clauses, `extern` blocks, `.rs` (dialect) files, macros that write functions, trait impls' methods:
  refused in this version.
- BUILD attributes (`axioms`, `logic`, `unproved`, `proved`, `processor`, `const_eval`, deps): differences are
  printed as changed assumptions; `axioms` on I is printed on every result because restated goals may use them.

## D4. What "shown" means, and where it comes from
Only a full Bazel build of the harness counts (`bazel build //…:crate` runs the contracts and theorem steps with a
fresh per-action AnTT cache). No `--trial`, `--only` or `.dev` result is ever reported as shown
(review-SoundnessAdversary §6; review-MaintainerReview O2). Per goal, the report repeats the compiler's own goal
names. A tactic that gives up is "not shown", never "does not follow". "Does not follow" is printed only with the
values that AnTT's `grind` reports as satisfying the hypotheses and breaking the goal, and is labeled a witness over
the clauses' values, not an execution.

## D5. Directions and the classification
Forward (I = new, A = old): "old contract follows from new" = existing callers keep what they rely on.
Reverse (I = old, A = new). Per function the report prints both directions and, for each, which goal kinds were
shown: the call's `requires` (precondition), `returns` (postcondition), `-ends` (termination), `-allowed`/
`-effects` (panics and effects). Summary words are derived mechanically and say no more than the goals:
- *each follows from the other* (both shown) — not "equivalent": the implementations may still differ where the
  contract is silent;
- *new is at least as strong* (forward shown, reverse not shown);
- *new is stronger* (forward shown, reverse refuted with a witness);
- *old does not follow* (forward refuted with a witness) / *not shown* (forward not shown, no witness);
- *refused: REASON*.

## D6. Vacuity
A restated goal can be shown because A's `requires` is unsatisfiable, or because I's `ensures` (under A's requires)
is: then the wrapper never returns. Each restated function gets two canaries in a separate crate build: one that
asks to show `⊥` from A's requires, one from A's requires and I's ensures. If a canary is shown, the function is
reported as *vacuous* and never as *follows*. A canary that is not shown proves nothing and is not reported.

## D7. Authority for replacements (capability B)
No lock file (review-MaintainerReview O6). The authority is either a git revision (a tag such as `spec/v1`, or the
merge base in CI) or another crate in the tree (zlib's `variants/faster`). A replacement is accepted only if the
forward check shows every goal of every public function, no function is refused or vacuous, and the candidate adds no
axiom, `unproved` module, `proved = False`, `extern` block or `logic` relative to the authority, and the crate's
dependencies are the same. The tool never edits the working tree; adopting a replacement is a git merge.
Changing the authority is a reviewed change of the tag or of the authority crate, and the same report explains it.

## D8. Packaging
- `rattle/tools/follows/`: a Rattle crate over `//compiler/syntax` (as `tools/format`), built `proved = False`
  (as `tools/frames/cli`), that writes the restated module and prints refusals. Pure: reads files, writes files.
- `rattle/tools/follows/follows.sh`: lays out the two sides as packages under `build/follows/` (gitignored), runs
  the generator, `bazel build` per direction, and prints the report (`--json` for CI and agents). Exit 0: every
  function of the authority follows; 1: something does not follow, is not shown, vacuous or refused; 2: usage or
  setup error.
- No change to `compiler/`, `logic/` or `bazel/`; no new trusted code. A bug in the generator can ask the wrong
  question (mitigated by verbatim headers and the compile-error-means-refusal rule), but cannot forge a proof.

## D9. Revision 3: compare what dependents read, not source text (after three adversarial rounds)
Problem: A's header is read inside I's crate, so the tool must know that it means the same there. Revisions 1–2
decided that from source text (name taint; then default deny over items). 33 false certifications in three rounds
showed the cause is structural: meaning depends on name resolution, constant evaluation and inference from bodies,
which only the compiler does.

Decision: let the compiler decide. Build H′ = I with A's headers swapped in, and require that the five files that
dependents' compile and proof steps read (`.rti .rtc .contracts .contracts.below .contracts.layouts`, found with
`bazel aquery` on a caller) are byte-identical to A's. Restated functions move beside their originals (same scope as
H′), and a passing build counts only if each restated function's name is in the proved theorem.

Alternatives considered: (a) keep patching the text gate — rejected, it failed every round; (b) decode the files and
compare them modulo the restated contracts — more permissive (would accept renamed parameters, different crates
below), but needs a decoder for an undocumented format; future work, best done in the compiler; (c) a compiler flag
that prints a crate's resolved interface as text — the right long-term home, outside this tool's scope.

Cost: stricter in places (a renamed parameter, a `pub fn` in a private module, different crates below make every
result UNKNOWN), looser in others (comments, private helpers, moved code, private imports are now fine), and the
generator shrank from ~1,000 to ~600 lines of Rattle, most of it header slicing.
