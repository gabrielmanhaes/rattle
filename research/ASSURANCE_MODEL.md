# Assurance model of `follows`

What each word in a `follows` report establishes, what it rests on, and what it never says.

## The question
For a public function `f` of an old crate A and its namesake in a new crate I:

> *Does A's contract for `f` follow from I's?* That is: could every caller that was proved against A's contract call
> I's `f` instead, and stay proved?

## The mechanism, and why a "shown" answer means what it says
Two builds answer two questions.

**1. Do A's headers mean in I's crate what they meant in A's?** The tool writes H′: a copy of I with A's header, word
for word, in place of each restated function's own (bodies unchanged). Bazel builds what dependents read of H′ and of
A (`tools/follows/interface.bzl`): the interface (`.rti`), the layouts and inline bodies (`.rtc`), the contracts
(`.contracts`), what those pass on of the crates below (`.contracts.below`) and the layouts for type checks
(`.contracts.layouts`). These must be byte-identical. `bazel aquery` on a caller crate shows that its compile and
proof steps read exactly these files of a dependency (its object steps also read `.rtb`/`.rtg`, i.e. code, which the
dependency's own theorem covers). The compiler has resolved every name and computed every value in them, including
each total function's list of thread locals to keep alive, which it infers from bodies. Bodies, private functions,
comments, proofs and moved lines leave them unchanged (measured: `research/notes/artifact-spike.md`).

**2. Does I's code keep A's contracts?** The tool writes H: a verbatim copy of I plus, in each module, one function
`w` per restated `f`, beside it (so in exactly H′'s scope): A's header word for word with the name changed to
`f__restated` (or `restated_f` in a new impl block for a method), A's effective mark, and the body `f(args)`.
If H builds, the compiler has proved `w` against A's contract, using only I's declared contract for `f` (in Rattle a
proof never sees a callee's body: `rattle/logic/README.md`, "A proof sees its callees' contracts and never their
bodies"). The goals it had to show are the classic ones, in Rattle's general form:
- the call's `-requires`: A's `requires`, with the arguments' type facts, give I's `requires`
  (and, for a total `w`, I's `total_if`; for a `w` that may not panic, I's panic condition);
- `returns`: A's `requires` and I's `ensures` give A's `ensures`, including the last values of `&mut` arguments;
- `-ends`, `-allowed`/`-effects`: I's `f` ends and does no more than A allows.

Together: let W be I with `f` renamed to a private `f_new` and a public `f` with A's header calling it. W proves,
because H does (H is W up to names). W's dependents read H′'s files, since private functions don't appear in them and
`f`'s body reaches what `f_new`'s does; and H′'s files are A's. So every dependent proved against A reads
byte-identical files from W, and stays proved. The steps not checked by a machine: that renaming preserves provability;
that W's dependents read H′'s files (W is never built: argued from private functions not appearing in those files,
measured in notes/artifact-spike.md, and from `f`'s inferred thread-local list being `f_new`'s); and that the five
files are all that dependents' compile and proof steps read (checked with `aquery` for several callers in round 3,
not proved; `.rtb`/`.rtg` code and a program's `.typing` are read too, and are covered by the crate's own theorem).

So any caller proved against A's contract stays proved when it calls `w` — which runs I's `f` with one more stack
frame (and every Rattle contract already allows a stack overflow). It does **not** say that a caller's existing proof
text still checks when it calls I's `f` directly: Rattle links a call to its callee's exact contract (`refl`,
`logic/statements/src/Linking/Crates.antt`), and a hand-written caller proof may depend on the clause's form. E2's
mutant Z5 shows this: `Inflates … × ⊤` follows both ways from `Inflates …`, yet zlib's `zip` proofs stop checking.
Such a caller can always be re-proved (at worst by calling `w`), but may need editing. That is the claim, and the evidence is a library
theorem checked by the same compiler and AnTT that check ordinary Rattle code; the generated crate is an ordinary crate
that anyone can rebuild (`follows.sh --keep`).

Relation to the logic's own rule: `w`'s proof is at least as permissive as `Follows`/`Restating`
(`logic/statements/src/Proofs/Refinement.antt`, `logic/descriptions/src/Linking/Refinement.antt`): its goals may use
the arguments' type facts (a `u8` is below 256), which `Follows` over raw models may not. That is sound for direct
calls. It is **not** a claim about `f` used as a value (passed by name as a closure, behind a function pointer or a
`dyn`), where the contract's clauses act as bare predicates.

## Words in the report, from strongest to weakest evidence

| Report says | Evidence | Rests on |
|---|---|---|
| *each follows from the other* | H built with `w` in both directions (old over new, new over old) | compiler + AnTT + Bazel, as for any crate; the generator asked the right question (below) |
| *new is at least as strong* | old-over-new built; new-over-old not shown | same; the reverse is undecided, not false |
| *new is stronger* | old-over-new built; new-over-old refuted with values | same, plus the values below |
| *DOES NOT FOLLOW* | a goal of old-over-new failed **and** AnTT printed values at which "the hypotheses hold, and the goal fails" | AnTT's tactic checks those values against the goal; they are values of the clauses (model values), not a run of the program — whether any execution reaches them is not checked |
| *NOT SHOWN* | a goal failed with no such values (the tactic gave up), or met a step limit | nothing: it may follow, with a lemma; a timeout or a give-up is never reported as a refutation |
| *UNKNOWN* | what dependents read differs besides the contracts (H′ ≠ A); the implementation doesn't prove on its own; the generated crate doesn't build; a vacuity probe couldn't run; the rules allow different assumptions | nothing |
| *REFUSED* | the function uses a form this version doesn't handle (async, generic impl, IO clause, …), or its signature differs | nothing; never "follows" |
| *VACUOUS* | a probe showed `⊥` from A's `requires` (no caller can call it) or from A's `requires` plus I's `ensures` (I's `f` can't return there) | the same as *shown*; reported instead of *follows*, never with it |
| *the new contract fixes the result* | a probe that calls I's `f` twice with the same arguments proved the results equal | same as *shown* |
| *leaves the result open* | that probe failed with AnTT's values | as *DOES NOT FOLLOW* |

Exit status 0 means: every public function of the old crate is *follows* or stronger, none is refused, vacuous or
unknown, the BUILD files allow the same assumptions, and (for git revisions) nothing below the crate differs.

## What the generator is trusted for
The generator (`tools/follows/src`) is unproved code, but it can't forge a proof, and since revision 3 it no longer
decides what "the same meaning" is. It is trusted for:
1. **Copying A's header at the right place.** A header copied wrongly, or swapped onto the wrong function, makes H′'s
   files differ from A's, or H fail to build: UNKNOWN, never *follows*. `w` is written right after `f` (in `f`'s own
   impl block for a method), so it reads its header where H′ reads it: same scope, same macros (round 3's
   `macro_slice` put a `macro_rules!` between `f` and the module's end). `cfg` attributes are refused, and other
   attributes must be equal on both sides, since H′ takes A's attributes with its header (round 3's `cfg_fn`).
2. **Writing each `w` where the compiler reads it.** After a passing build, the driver checks that each `w`'s AnTT
   name is in the theorem that the build proved (round 2's `dead_file` placed functions in a file that no module
   declares).
3. **Nothing else about meaning.** Revisions 1 and 2 compared source text (name taint, then a default-deny item
   comparison). Both were broken by adversarial review: 2 + 19 + 12 false certifications
   (notes/review-Astra-progress.md, adversarial-Adversary*.md, adversarial-round2.md). Every one is a regression case
   in `tools/follows/tests/attacks/`, and against revision 3 every one exits non-zero (three that weren't attacks
   — a private inherent method, a comment in a struct, pins — may pass). Round 3 attacked revision 3 and found six
   ways to compare the wrong thing or miss an assumption (symlinks, `export-subst`, placement, `cfg`, a `*.tests`
   dependency, extern blocks below); all fixed and now regression cases.
The driver also copies the crates faithfully (no symlinks; revisions blob by blob, not through `git archive`), and
checks what no file shows: the crates' rules as Bazel reads them (same assumptions; no axioms,
foreign code, extern blocks, skipped proofs, `proves_on_build = False` below the crate outside the library; one crate per dependency
name; only `rattle_library`'s rules in the package), and the new proofs may not name the written functions.

## Distinctions kept apart

| Notion | Does `follows` establish it? |
|---|---|
| Equal specification text | No: respelled clauses follow both ways. But dependents' files must be identical besides the restated contracts, so a renamed parameter gives UNKNOWN. |
| Equal proof obligations | No; the obligations of the two bodies differ freely. |
| Preserved guarantees (for direct callers) | Yes: this is *old follows from new*. |
| Behavioural refinement | Only as far as the contract speaks: every behaviour of the new `f` meets the old contract. |
| Observational equivalence | No. Two implementations of one contract may return different results where the contract leaves them open (case `underspecified`; probe *leaves the result open*). Where the probe shows *fixes the result*, both return equal results on every call that returns. |
| Identical executable behaviour | No, never: time, memory, stack depth, running out of heap, and results the contract leaves open all may differ. |

## Known holes and limits (also in LIMITATIONS.md)
- A contract that says little is met by much: *follows* is only as strong as the old contract. Every Rattle
  contract allows running out of stack, and of heap unless a limit bans it, so an implementation that always aborts
  meets any contract that has no such limit.
- Calls through function pointers, closures by name, or `dyn` are not covered (see above).
- Trait methods are not restated; their clauses are the trait's, which the comparison of dependents' files covers.
- *DOES NOT FOLLOW* values are over the clauses' values: they ignore type invariants that the clauses don't state.
