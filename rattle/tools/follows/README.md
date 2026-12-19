# Follows

This checks that one crate's contracts follow from another's: that every caller proved against the old contracts could
call the new functions instead, and stay provable. It is for accepting a new implementation, perhaps an agent's, under
contracts that it may not weaken, and for seeing what a change does to them.

```sh
tools/follows/follows.sh //tools/follows/demo/linear:search //tools/follows/demo/binary:search
tools/follows/follows.sh HEAD~1://tools/follows/demo/linear:search //tools/follows/demo/linear:search   # a commit against the working tree
tools/follows/follows.sh //examples/zlib/variants/faster:codec //examples/zlib/variants/lean_zip:codec
```

Each side is `//PACKAGE[:NAME]` in the working tree, or `REV://PACKAGE[:NAME]` at a git revision. The two crates need
one name. Run it from Rattle's folder, the one with `MODULE.bazel`, with the compiler built. `--one-way` asks only
whether the old contracts follow from the new; `--json` prints the report as JSON; `--keep` leaves the generated crates
in `build/follows/work`. One run at a time builds there; a second waits, unless `FOLLOWS_RUN=NAME` gives it its own
folder, `build/follows/NAME`. A run that keeps every contract exits 0 even where the new code behaves differently
within the contract's freedom; to gate an agent's rewrite on that too, use `--behavior` (below).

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

## What a contract leaves open: `adequacy.sh`

`follows.sh` says whether a new implementation keeps the old contracts. A contract can be kept by implementations that
behave very differently, wherever it leaves the behavior open. `adequacy.sh` shows where, with implementations.

```sh
tools/follows/adequacy.sh //tools/follows/demo/linear:search
tools/follows/adequacy.sh --requirements //PACKAGE:reqs //tools/follows/demo/linear:search
```

For each public function, from builds that the compiler proves:

- whether any input meets the `requires`, and whether an implementation can return under the contract (as above);
- whether the contract fixes the result: two calls with the same arguments return results that contracts can't tell
  apart;
- the inputs that the `requires` is proved to admit, among the simplest few (integers 0 to 3 and the largest, lists of
  up to three items, `--inputs FILE` adds more), and what the function returns there, as it runs;
- other verified implementations: at each such input, functions with the same header that return something else there,
  and do what the function does everywhere else. Each that proves is a complete implementation of the contract that
  differs from this one at that input. Where the mark allows it, ones that panic or never return there too.

It exits 0 when it could ask, whatever it found: an open result is information, not a failure. It exits 1 when
something kept it from asking, and 2 when it failed. `--json` gives the same report as JSON.

A **requirements crate** says what the developer needs that a contract may not: an ordinary crate whose public
functions call the API, each stating a required property in its own `ensures`. When a requirement's body is just the
call, with its own arguments, its build proves it exactly when the contract implies it. For one that isn't shown, the
tool asks of each other implementation whether it breaks it there. A function in its module `accepted`, named like an
API function, records that any result the contract allows is fine for that function.

| Word | Means |
|---|---|
| *REQUIRED* | The contracts imply it: its body is the call, its build proves, and some input may meet its `requires`. |
| *HOLDS of its own body* | Its build proves, but its body does more than the call, so the proof may not rest on the contract. |
| *VACUOUS* | No input meets its own `requires` (proved): it says nothing. |
| *REQUIRED OR VACUOUS* | As *REQUIRED*, but whether any input meets its `requires` couldn't be asked. |
| *PROHIBITED* | The contracts imply that it never holds. |
| *NOT REQUIRED* | A verified implementation breaks it, at an input it shows (proved). |
| *NOT SHOWN: it tells apart two verified implementations* | It is proved of this implementation's result at an input where another verified implementation returns something else, and wasn't shown of that. |
| *NOT SHOWN* | None of the above. |

`follows.sh --behavior [--requirements REQS] OLD NEW` adds a third question to the first two: which behaviors changed
within the freedom that the old contract left. It runs both crates on the inputs that the old `requires` is proved to
admit, lists where their results differ, marks a difference *accepted* when REQS's module `accepted` names the
function and the new function was shown to keep the old contract, and asks REQS's requirements of both crates'
contracts. A difference not accepted, or a requirement that the old contracts implied and the new ones don't, makes it
exit 1. It runs when the crates differ besides the functions too, as after a deliberate spec change, though then no
difference is accepted. An old implementation's behavior is evidence of what it did, not of what was intended: the
tool asks, and the developer decides.

These only try free functions over integers, `bool`, slices of integers, `&mut` slices of integers and `Option` of an
integer. Finding nothing open among few inputs doesn't make a contract complete.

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
- It reads the compiler's error text, private fields of its build outputs (`interface.bzl`) and the names in the
  theorem file, so a change to any of them can make it report *UNKNOWN*. A structured report of the goals each build
  discharged, from the compiler, would remove that coupling.
- What dependents read includes more than headers. A body that uses `Vec` (whose allocator types the contracts then
  import), a private `const`, or a crate-level `ghost` import makes that differ, so a new implementation that uses one
  where the old didn't gets *UNKNOWN*, though its headers are the old ones word for word. Implementations written to
  pass therefore inline constants and avoid `Vec`.

## Tests

`tests/cases.sh` edits a copy of `tests/base` one way at a time, and checks what the tool says of each function. Its
comments say which expectations changed after a run, and why.

`tests/attacks.sh` runs the cases in `tests/attacks`, which adversarial reviews wrote to get a change that breaks a
caller past the tool. Each `.case` file holds an old and a new crate (a line `=== PATH` starts a file; `=== DIR <- base`
copies `tests/base` and `=== PATH patch` edits a copied file with a unified diff), says why it mattered, and has the
report it gives now, as reviewed. Each has to exit 1 or 2, except the few the script lists as no attack after all,
which have to keep answering and exit 0. `--write-only` writes the crates to `build/follows/attacks` and runs nothing.

`tests/adequacy.sh` runs the cases in `tests/adequacy` through `adequacy.sh`. Each lists lines its report has to
contain, and lines it must not, such as a requirement reported REQUIRED that a verified implementation breaks.
