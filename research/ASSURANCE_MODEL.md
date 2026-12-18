# Assurance model of `follows`

What each word in a `follows` report establishes, what it rests on, and what it never says.

## The question
For a public function `f` of an old crate A and its namesake in a new crate I:

> *Does A's contract for `f` follow from I's?* That is: could every caller that was proved against A's contract call
> I's `f` instead, and stay proved?

## The mechanism, and why a "shown" answer means what it says
The tool writes a crate H: a verbatim copy of I, plus a module `restated` with one function `w` per `f`. `w` has A's
header word for word (attributes, generics, parameters, result, every clause), carries A's effective mark explicitly
(`#[total]`, `#[never_panics]`, or `#[partial]` where I's crate default would otherwise strengthen it), and its body is
the call `super::f(args)` (or `Self::f(self, args)` for a method). Bazel then builds H exactly as it builds any crate.

If H builds, the compiler has proved `w` against A's contract, using only I's declared contract for `f` (in Rattle a
proof never sees a callee's body: `rattle/logic/README.md`, "A proof sees its callees' contracts and never their
bodies"). The goals it had to show are the classic ones, in Rattle's general form:
- the call's `-requires`: A's `requires`, with the arguments' type facts, give I's `requires`
  (and, for a total `w`, I's `total_if`; for a `w` that may not panic, I's panic condition);
- `returns`: A's `requires` and I's `ensures` give A's `ensures`, including the last values of `&mut` arguments;
- `-ends`, `-allowed`/`-effects`: I's `f` ends and does no more than A allows.

So any caller proved against A's contract stays proved when it calls `w` — which runs I's `f` with one more stack
frame (and every Rattle contract already allows a stack overflow). That is the claim, and the evidence is a library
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
| *UNKNOWN* | the implementation doesn't prove on its own; the generated crate doesn't build; a vacuity probe couldn't run; something outside the crate differs | nothing |
| *REFUSED* | the function reads something that the restatement would take from the new crate and that differs (specs, constants, types, models, traits, imports, macros), or uses a form this version doesn't handle | nothing; never "follows" |
| *VACUOUS* | a probe showed `⊥` from A's `requires` (no caller can call it) or from A's `requires` plus I's `ensures` (I's `f` can't return there) | the same as *shown*; reported instead of *follows*, never with it |
| *the new contract fixes the result* | a probe that calls I's `f` twice with the same arguments proved the results equal | same as *shown* |
| *leaves the result open* | that probe failed with AnTT's values | as *DOES NOT FOLLOW* |

Exit status 0 means: every public function of the old crate is *follows* or stronger, none is refused, vacuous or
unknown, the BUILD files allow the same assumptions, and (for git revisions) nothing below the crate differs.

## What the generator is trusted for
The generator (`tools/follows/src`) is unproved code, but it can't forge a proof: everything it writes is compiled
and proved. It is trusted to ask the right question, which it can get wrong in exactly two ways, each guarded:
1. **Copying A's header wrongly.** It copies the parser's span of the header verbatim (no reconstruction) and changes
   only a method's name. A wrong span almost always fails to parse or type check, which gives *UNKNOWN*.
2. **Letting the new crate change what A's text means.** A's clauses are read inside I's crate, so `specs.x`,
   `types.LIMIT`, a type's model, a trait's ghost members, a `use`, a crate's mark or `specs/Allows.antt` would mean
   I's version. Hence:
   - A's and I's `specs/` must have the same bytes; else every function is refused.
   - Every non-function item of A (types, models, traits, impls of traits, constants, statics, aliases, macros) is
     compared by text with I's; any that differs or is missing taints its names, and taint spreads through every
     item and `use` whose text names a tainted one, to a fixed point. A constant that calls the crate's functions
     is tainted from the start (a body may change its value). A function whose header (or impl header) names a
     tainted word is refused. If anything differs and A's specs read the crate's `types`, every function is refused.
   - A's effective mark is written on each restated function; crate attributes other than marks must match.
   - `specs/Allows.antt`, thread locals (whose use a total contract reads from bodies), a returned `impl Trait`,
     `async`, `unsafe`, `asm`, `extern`, starred and IO clauses, ghost parameters and `spec` clauses are refused.
   - The BUILD files must allow the same assumptions (`axioms`, `proved`, `unproved`, `logic`, foreign code ...);
     a crate that skips proofs isn't asked at all.
   - For git revisions, the crates below, the logic and the compiler must be the same in both revisions.
   Two review passes found two holes in an earlier, non-transitive version of this gate (research/notes/
   review-Astra-progress.md, P1 and P2); both are regression cases in `tests/cases.sh`.

## Distinctions kept apart

| Notion | Does `follows` establish it? |
|---|---|
| Equal specification text | No; it doesn't look at text equality at all (renamed parameters and respelled clauses follow both ways). |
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
- Trait methods are not compared; their clauses are the trait's, which the item comparison covers.
- *DOES NOT FOLLOW* values are over the clauses' values: they ignore type invariants that the clauses don't state.
