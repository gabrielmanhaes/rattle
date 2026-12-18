# Maintainer review of `research/DESIGN_DRAFT.md`

Reviewer's stance: a Rattle compiler maintainer who has to keep this working. Paths are relative to
`/home/gabriel/rattle` at `3237c1496`. I built and ran nothing. `[INFERENCE]` marks what I did not read in source.

Note first that the top `README.md:3` says "Not maintained and not accepting contributions". So this lives on a
fork. That raises the price of every edit to `rattle/compiler`, `rattle/logic` and `rattle/bazel`: each one is a
rebase conflict forever, and a compiler edit also costs a bootstrap.

## 0. Summary

- **The core idea is right.** A delegating wrapper makes the unchanged compiler state the obligations. It adds
  no rule to the logic and no step to the compiler. The repo already writes this by hand
  (`rattle/examples/zlib/variants/faster/src/lib.rt:13-25`).
- **The draft is a logic design with no build design.** It never says where the scratch crate goes, what builds
  it, or what kind of result a pass is. In Rattle those are part of the trusted base (`rattle/docs/THREAT_MODEL.md:27`).
- **As written it gives wrong answers** for three kinds of edit outside a header: a crate's mark, a module's
  limit, and a constant (§3, O4). Those are not corner cases. zlib's variants rely on `#![total]`.
- **It brings four second conventions:** a lock file, a JSON report, a second reader of contracts, and a word,
  "verdict-grade", for something that is not a verdict.
- **I would accept a much smaller first PR:** one Rattle crate that writes the wrappers, one Starlark test rule,
  one use in zlib. No git, no lock file, no report format, no capability B (§6).

## 1. Does it fit the architecture and conventions?

| Convention | Evidence | The draft |
|---|---|---|
| A tool is a Rattle crate under `rattle/tools/NAME`, built by Bazel, with a README | `rattle/tools/format/BUILD.bazel:7-19`, `tools/stack-depth/BUILD.bazel:7-26`, `tools/tracer/BUILD.bazel:7-10` | Names no language and no folder. `semantic-diff BASE HEAD --json` reads like a script. |
| A tool that reads source uses the compiler's parser | `tools/format/README.md:11` | "copy A's headers verbatim … only `specs.` → `specs.<relocated>.` … rewritten". That is text surgery on Rattle and on AnTT. |
| A tool's check that needs a build is a Starlark test rule over crate targets | `tools/stack-depth/defs.bzl:17-48`, used at `tools/stack-depth/tests/shapes/BUILD.bazel:14-20` | Takes git revisions. No Bazel action can see git. |
| A tool says what is proved, what is tested and what it trusts | `tools/format/README.md:12-17`, `tools/stack-depth/README.md:18`, `tools/float-constants/README.md:11`, `tools/tracer/README.md:3` | Has a soundness sketch "to be stated in ASSURANCE_MODEL.md". No such file kind exists in the tree. |
| A tool's usable binary may be `proved = False`, with a `.proved` twin and a `verdict_test` | `tools/format/cli/BUILD.bazel:7-36`, `tools/stack-depth/BUILD.bazel:28-52`, listed in `rattle/compiler/BUILD.bazel:866-867` | Silent. |
| Bash glues, and tests. It reads no source | `tests/programs/variants.sh:5-7`, `tests/programs/separate/study.sh:5-7`, `tools/frames/report.sh`, `tools/float-constants/tests/listed_test.sh` | Silent on the split. |
| The only checked-in state about proofs is source: `src/`, `specs/`, `proofs/`, `BUILD.bazel` | `rattle/docs/GUIDE.md:9-17`, `rattle/README.md:90` | Adds `CONTRACTS.lock` per crate. |
| Errors are text on stderr, `error: …`, status 1. Nothing prints JSON but the tracer's trace export | `rattle/tests/defs.bzl:195-200`, `tools/stack-depth/defs.bzl:27-28`, `tools/tracer/README.md:13` | Three exit codes and a JSON schema. |
| READMEs: short sentences, plain words, a "Known limits" list, no claims beyond the proof | `tools/format/README.md:19-30` | "semantic diff", "disposable implementations", "classification lattice", "verdict-grade". |

So: the mechanism fits, and the packaging does not yet.

## 2. Is it invasive?

In the proved core, no, and that is its best property. It changes nothing in `rattle/compiler`, `rattle/logic`
or `rattle/bazel`, so it needs no bootstrap and re-proves no compiler crate.

In conventions, yes: a new file kind at each crate's root, a new output format, a build path beside Bazel's, a
dependence on git history, and a reader of contracts that is not the compiler's. With the changes in §9, the
whole footprint is `rattle/tools/follows/**`, one package under `rattle/examples/zlib`, two lines in the lists
of `rattle/compiler/BUILD.bazel`, and one clause in the layout table of `rattle/README.md:86`.

## 3. Objections

### O1. Nothing says what builds the harness, and a build by hand is the known weak path
The draft says "generate a scratch Rattle crate" and "a *full* verified build", and stops.

- The threat model trusts "Bazel, our build rules, their caches" (`rattle/docs/THREAT_MODEL.md:27`). Of stale
  caches it says a false contract was verified "by running the prover's steps by hand", and "we know of none
  under Bazel" (`THREAT_MODEL.md:53`).
- By hand, "a copied tree can have stale proofs", and "nothing makes you run a library's `typing` step"
  (`rattle/docs/THREAT_MODEL_DETAILS.md:279-280`).
- `tests/programs/variants.sh:6` runs the steps by hand only because "Bazel can't run inside a test". That is a
  test's excuse. It is not a model for a tool whose output people will act on.

Required: a result that the tool calls proved comes from Bazel actions made by `rattle_library`, with nothing
else in between. The rule already exposes what is needed. `NAME_files` is "the crate's own files, for a test
that builds an edited copy" (`rattle/bazel/rules.bzl:401-407`). `root`, `srcs`, `specs` and `proofs` can be given
in place of the globs (`rules.bzl:459`), as `_harness` does (`rules.bzl:519-521`). A helper target `NAME.suffix`
keeps the crate's name (`rattle/bazel/proofs.bzl:66-68`), which the copied proofs need, since they import
`Rattle.NAME.crate.needs`. [INFERENCE] `antt_name` takes a file's path from its package
(`proofs.bzl:171-191`), so the generated files have to sit at `specs/` and `proofs/` of a package of their own.

### O2. A harness's theorem is a library's theorem. Do not call it a verdict
The draft says "verdict-grade check". In Rattle a verdict is what the `verdict` step gives a whole program.
A harness is a library.

- "A library that builds may still have a false contract" (`THREAT_MODEL_DETAILS.md:266`). Its proofs assume
  foreign contracts, `extern "Rattle"` functions with no proved body, and `unproved` modules.
- "A library's theorem is empty under any bound that source meets and the logic doesn't, and only a program's
  verdict rules that out" (`THREAT_MODEL_DETAILS.md:271`).
- `.dev` and `--only` are trials: "it doesn't link the proofs, check the starts of statics or assemble machine
  code" and it keeps AnTT's cache between runs (`rattle/bazel/dev.bzl:6-9`, `:29`). This answers the draft's
  question 4: a trial is never "proved".

Required: one sentence in the README, in the repo's words. "It proves a library, the harness, with its
`contracts`, `theorem` and `typing` steps. It gives no verdict." Drop `--only` from anything but a hint.

### O3. The generator is a second reader of contracts, and it rewrites AnTT as text
"How the compiler reads a contract" is trusted (`THREAT_MODEL.md:22`). If the wrapper's header is not A's
header, the proof is about another statement, and nothing notices.

- Rattle text: use `//compiler/syntax`, as the formatter does. It has `is_same_program`
  (`rattle/compiler/syntax/src/view/compare.rt:29`), which the formatter's proved check rests on
  (`tools/format/README.md:12`).
- AnTT text: the draft rewrites `specs.` inside clauses and the imports of A's spec files. The formatter's own
  README says "Only the parser knows where AnTT text is" (`tools/format/README.md:21`). Clause text
  already misleads by its names: "a `λ`, a `let` or a quantifier may bind a parameter's name again"
  (`THREAT_MODEL_DETAILS.md`, "Contracts that mislead"). [INFERENCE] A rewrite by pattern cannot tell the
  crate's `specs.` from the same letters in a comment, in a string or under a binder.
- Relocating A's `specs/` breaks named files. "No other file or folder of `specs/` or `proofs/` may be named
  `Allows`" (`rattle/compiler/proving/statements/README.md:76`). And
  "`specs/Lib.antt` needs `pub mod Allows`" (same place), so a relocated tree either drops A's limits or is refused.

Required for the first PR: no rewriting at all. Refuse unless both crates' `specs/` and `lemmas/` are the same
bytes, or the headers cite only crates below both. zlib is the second case
(`examples/zlib/variants/faster/src/lib.rt:11`). Then a wrapper's header is A's tokens, unchanged, and that can
be checked by the compiler's own comparison. Relocation is a later PR with its own review.

### O4. A wrapper inside I's crate takes I's crate-wide context, so three edits pass that must not
The wrapper copies A's header, but lives in I's crate. A header is not the whole contract.

1. **The crate's mark.** "A crate's `#![total]` or `#![never_panics]` is only a default"
   (`statements/README.md:141`). zlib's variants have no mark on `deflate`, only `#![total]` on the crate
   (`variants/faster/src/lib.rt:6`). If head drops `#![total]`, the wrapper is partial too, it calls a partial
   function, and it proves. The tool then says head can replace base. Base's total callers cannot build
   (compare `tests/programs/variants.sh:241`).
2. **The module's limit.** `specs/Allows.antt` limits functions by path (`statements/README.md:74-113`). A
   wrapper in a new module has a new path, so A's allowance does not bind it. "`unrestricted`, or no entry:
   Anything" (`statements/README.md:99`).
3. **Constants.** "`types.LIMIT` is whatever the code defines, so editing that constant changes each claim that
   cites it, with no edit to a contract" (`THREAT_MODEL_DETAILS.md`, "Contracts that mislead"). In the harness,
   A's `types.LIMIT` is I's constant. Both sides then say the same thing, and the check passes both ways. The
   draft lists changed types and models as unsupported, but not constants.

The same holds for `#![targets(..)]`, the file's dialect, and a `ghost` import of an enclosing module or impl.
The draft reports some of these "verbatim" in another section. That is not enough when the per-function line
beside it says "equivalent".

Required: write each wrapper's effective marks on the wrapper (`#[total]`, `#[never_panics]`, `#[partial]`).
Refuse if either side has `specs/Allows.antt`, or if a constant, a type or an `impl Model` that a header can
cite differs in tokens. Each refusal names the file.

### O5. No tactic runs unless `proofs/` asks, and zlib's own wrappers needed answers by hand
"No tactic runs unless `proofs/` asks for one" (`rattle/compiler/proving/derivation/README.md:61`). The codec
crates set no default tactic. Their three goals are answered by hand, and two need a rewrite through
`known.end-out` (`examples/zlib/variants/faster/proofs/Lib.antt:8-15`).

So for the draft's own motivating case, a harness with no added proofs fails with "has goals that `proofs/`
doesn't answer". The draft would file that under "possibly-breaking" for a contract that did not change.

Required: the generator adds the default tactic for the wrapper module only, as `m-default_tactic`
(`derivation/README.md:76`), and takes answers from a folder that the user gives. The first experiment after
the bootstrap is the reflexive one: each test crate against itself. If `auto` cannot prove a `&mut` wrapper of
an unchanged contract, the design changes before anything else is written.

### O6. `CONTRACTS.lock`
- A git revision is not a build input. A check that reads it cannot be a Bazel action.
- A SHA-256 of header text is a third notion of "same contract". The compiler has one: fingerprints, "the
  SHA-256 of all but its locations" (`rattle/compiler/antt/src/module.rt:245`), and `StaleContracts`. The
  formatter may change a header's text and not its tokens.
- The repo pins claims in source. `proofs/Guarantee.antt` pins `main`'s by `refl`
  (`tests/programs/variants.sh:25-29` removes them for exactly that reason). A trait pins its impls' clauses:
  "A method's clauses are its trait's" (`statements/README.md:195`).
- For a library, the authority that fits is a crate: zlib's `variants/X` states the contract and delegates.
  Consumers depend on it. An implementation is swapped beneath it by `select`
  (`examples/zlib/BUILD.bazel:27-36`). To change the spec is to edit that crate's `src/` and `specs/`, which is
  what a reviewer has to read anyway (`THREAT_MODEL.md:5`).

Required: no lock file. Capability B is then a paragraph of documentation and the test in §6, not a tool.

### O7. Generated code
"The harness source is saved so anyone can rebuild it." Saved where? Not in the tree. Under the rule of O1 it
is a build output in `bazel-bin`, and anyone rebuilds it by running the test again.

### O8. The report scrapes diagnostics and promises counterexamples
- Per-goal results come only from the compiler's stderr. Its limit case is itself a string match on AnTT's
  reason [INFERENCE: `generated.rt:709-723`, from the notes]. A tool on top would match strings of strings.
- "counterexample (only from kernel-checked `grind` values)" depends on which tactic spoke and on wording that
  the compiler passes through. Two of the lattice's classes, "stronger guarantee" and "weaker/breaking", exist
  only if that works.
- The goals already have names that say which part failed: `deflate-deflate-requires`, `deflate-returns`,
  `root-ends` (`variants.sh:241`), `abort-allowed` (`variants.sh:476`). A second vocabulary beside them is a
  second convention.

Required for the first PR: no report. The test passes, or it fails with the compiler's own errors. No JSON, no
lattice, no counterexample. `variants.sh` already shows how a test reads a first error (`variants.sh:147-159`).

### O9. The "syntactic fast path" claims more than text can show
It says identical text gives `unchanged`, then adds that body-inferred parts are "checked separately". Nothing
outside the compiler can check them. The build rules say which bodies change a contract: a public constant's
value, and "which thread locals a function needs" (`rattle/bazel/proofs.bzl:6-9`).

[INFERENCE] Bazel reruns dependents only when `NAME.contracts` changes, so that file may already be the
compiler's own answer to "same contracts?". Whether a comment or a body edit changes its bytes is what
`tests/programs/separate/study.sh` prints under "changed:". Run it before designing a fast path. If the bytes
are stable, the fast path is `cmp` on two build outputs, and it covers the inferred parts.

### O10. Names
- "Semantic diff": it prints no difference. It asks two questions of one prover and reports what was shown.
- "Refinement": taken. It is the backend's theorem (`rattle/compiler/backend/refinement`, `rattle/README.md:10`).
- "Verdict", "claim": taken (O2; a claim is `main`'s contract, `tests/programs/README.md:5`).
- "Equivalent", "safe", "breaking": each says more than a library's theorem over the supported clauses.
- The logic's own words: a caller derives a row "by a proved weakening" (`rattle/logic/README.md:177`). The
  record is `Follows`, "the code's clauses give the type's"
  (`rattle/logic/statements/src/Proofs/Refinement.antt:73-78`). The rule is `Restating`, with a "stronger" and a
  "weaker" contract (`rattle/logic/descriptions/src/Linking/Refinement.antt:43-62`).

See §4.

### O11. Bash against Rattle
Anything that reads `.rt` or `.antt` is Rattle over the compiler's parser. Anything that reads a rule's
attributes is Starlark: `tools/stack-depth/defs.bzl:10-15` reads `baseline` and `proved` through an aspect, and
`axioms`, `unproved`, `logic` and `processor` can be read the same way. `variants.sh:51-55` does read a BUILD
file with `sed`, in a test. Bash is for tests, and later for a driver that lays out two revisions and calls
Bazel, as `study.sh` does. There is no Python in `rattle/`, and this should not add any.

### O12. Scope
Free functions with plain clauses are the supported case. Inherent methods are most of any real API, and the
draft is silent on them: a wrapper needs another name, a second `impl` block, and sight of private items. The
"unsupported" list is honest. It should be the README's "Known limits", and each entry should be a refusal
with a test.

## 4. Where it lives, and what it is called

`rattle/tools/follows/`, laid out as the formatter is.

| Path | What it has |
|---|---|
| `README.md` | Title "Follows". First line: "This checks that one crate's contracts follow from another's." |
| `src/`, `BUILD.bazel` | A `rattle_library` over `//compiler/syntax` that writes the harness's module. `logic = "//compiler:front_logic"`, as `tools/format/BUILD.bazel:11`. |
| `cli/` | `rattle_binary`, with a `.proved` twin and a `verdict_test`, as `tools/format/cli/BUILD.bazel`. |
| `defs.bzl` | `follows_test(name, old, new)`, as `tools/stack-depth/defs.bzl`. |
| `tests/` | See §7. |

Words for the README and for errors: the old contract *follows from* the new one; the harness *restates* the
old headers over the new code; a goal is *shown* or *not shown*; a crate is *refused*, with the reason. The
direction is always named by its two crates. Never "equivalent": say "each follows from the other, for the
clauses that this compares".

## 5. A native compiler step instead?

Not for the first PR. Perhaps one narrow flag later.

For it:
- Only the compiler knows the effective contract: the crate's mark, a trait's clauses, the module's limit,
  clauses that a macro wrote, and the parts read from bodies.
- The maintainers document the gap: "No command prints what a clause resolves to"
  (`THREAT_MODEL_DETAILS.md:105`).
- `expand` is a 20-line precedent for a step that prints text (`rattle/compiler/cli/rattle/src/expand.rt:11-31`).

Against it:
- `rattle` is `//compiler/cli/rattle:rattle`, a proved program with `proof_megabytes = 21500`
  (`rattle/compiler/cli/rattle/BUILD.bazel:8-19`), and it is in `//compiler:verdicts`
  (`rattle/compiler/BUILD.bazel:851`). A new step needs contracts and proofs in the CLI's crates, then about 45
  minutes to rebuild and 45 more for the compiler's proofs (`rattle/README.md:62`, `:66-71`). A clean bootstrap
  is four to six hours (`rattle/README.md:55`).
- A new compiler has a new source hash, and every proof file on disk is then refused: "was written by another
  version of the compiler; build it again" (`rattle/compiler/cli/src/header.rt:53`). So every user rebuilds
  everything for a printing feature.
- The cheap version prints the author's text back, which an open goal already does. The useful version prints
  elaborated terms, and no printer for those exists on the compiler's side [INFERENCE: from the notes, §6.4].
- People would read its output in place of the source. It then joins the front end's reading of contracts in
  what is trusted (`THREAT_MODEL.md:22`), with no theorem about it.
- On a fork, a compiler edit is paid again at every upstream change.

What I would take later, once the tool shows it is needed: one flag on an existing step that prints what the
compiler already holds per exported item, namely its name, its effective marks and the thread locals it needs.
[INFERENCE] `statements::Summary` has these. That would replace O4's "write the marks out" with the compiler's
own reading. It prints no terms and adds no step.

## 6. The smallest first PR I would accept

1. **`tools/follows`**, a Rattle crate. Given the old crate's root and the new crate's files, it writes the new
   crate's files again with one more module. For each `pub fn` of the old root's modules it writes the old
   header's tokens, with the effective marks written out, and a body that calls the new function.
2. **It refuses**, with `error:` and the item's place, whatever it does not cover: a signature whose tokens
   differ, a method, a trait, generics, `async`, starred or IO clauses, `spec`, `#[unconfined]`, a returned
   `impl Trait`, a function that a macro wrote, `specs/Allows.antt` on either side, and `specs/`, `lemmas/`,
   constants, types or models that differ.
3. **`follows_test(name, old, new)`** in `defs.bzl`. It builds the harness as a `rattle_library` and proves it
   as `theorem_test` does (`rattle/tests/defs.bzl:85-98`). It fails at analysis if the two crates' `axioms`,
   `logic`, `unproved`, `proved` or `processor` differ. One direction a test. Two tests for both.
4. **One use:** zlib's three variants, each against `faster`, both ways. Today "each implementation declares
   these two functions with the same contracts" is a sentence in a README, and only `faster` is built by
   default [INFERENCE: from `research/notes/src-examples.md` §1.1].
5. **A README** of about thirty lines: what it proves, what is only tested, known limits.

Out of the first PR: git revisions, both capabilities' command lines, the lock file, JSON, the lattice,
counterexamples, relocated specs, the fast path, and any line in `compiler/`, `logic/` or `bazel/`.

The second PR is a bash driver that lays out a base revision's crate beside the working tree's in a scratch
module, as `rattle/tests/outside/MODULE.bazel` does with `local_path_override`, and runs the same rule.
[INFERENCE] A second module has its own output base, so it proves the logic and the library again. Measure the
disk before promising it.

## 7. Tests I would require

1. **The generator's cases**, as a test crate with `rattle_test` and a manual `theorem_test`, like
   `tools/format/tests/BUILD.bazel`. Each case is a header and the wrapper that it must give.
2. **Each refusal has a golden file.** One `.rt` and one `.stderr` per reason in §6.2, compared with `diff -u`
   and status 1, in the manner of `errors_test` (`rattle/tests/defs.bzl:195-200`,
   `tests/programs/orders/errors/BUILD.bazel`). Or an `error` attribute on the rule, as
   `tools/stack-depth/defs.bzl:27-28` and `tests/shapes/BUILD.bazel:31-44` do.
3. **`tools/follows/tests/variants.sh`**, run by `logic_test` as `tests/programs/BUILD.bazel:6-9` runs the
   existing one, with the same `edit`, `proves` and `fails` (`variants.sh:131-159`). Each breaking edit sits
   beside a harmless one in the same place, and has to fail for its own reason, by its goal's name. On
   `tests/programs/separate/a`'s `max`:
   - `result ≡ specs.larger x y` turned around: follows, both ways (compare `variants.sh:516-517`).
   - A weaker `ensures`, `x ≤ result`: old from new fails at the wrapper's `returns`. New from old follows.
   - A new `requires { x < 200 }`: old from new fails at the call's `-requires`. New from old follows.
   - `#[total]` to `#[never_panics]`: fails at `-ends` (compare `variants.sh:241`).
   - The mark moved to `#![total]` on the crate, then dropped: fails at `-ends`. This is O4.1.
   - A constant that a clause cites changes its value: refused. This is O4.3.
   - A line of `specs/Allows.antt` changes: refused. This is O4.2.
   - `larger`'s definition changes under an unchanged header: refused, and the error names `specs/Lib.antt`.
   - A parameter renamed in the new crate: follows.
   - A candidate whose `proofs/` already has an answer named as a wrapper's goal: still checked by AnTT.
   - `requires { ⊥ }` on the old side: follows. Marked "A known limit", as `variants.sh:198` marks its own.
4. **Each crate against itself.** Every crate that the tests touch follows from itself, with no proof added by
   hand. This is the test for O5.
5. **zlib**, as in §6.4, tagged as that example's other tests are.
6. **The tool's own proofs**: its `theorem_test` and its `.proved` verdict, tagged `manual`, added to
   `//compiler:proved` and `//compiler:verdicts` beside the formatter's (`rattle/compiler/BUILD.bazel:866-867`).
7. Later, a `stack_test`, since `compiler/cli/tests/recursion` checks the formatter's stack over the same
   parser (`tools/stack-depth/README.md:20`).

## 8. The draft's open questions, where source answers them

1. **Wrapper against `Restating`.** Not the same statement. A wrapper's goals know what its body's steps know.
   `Restating.follows` is over every model. So cite the harness's theorem as the result, and
   `consequence_is_sound` only as related. [INFERENCE] The wrapper is the weaker thing to prove, and is enough
   for callers that pass real values.
2. **Vacuity.** Yes, it can be vacuous. The repo documents this and does not check it: "a `requires` that no
   caller can meet says nothing" (`THREAT_MODEL_DETAILS.md:97`). Put it in "Known limits". No satisfiability
   checker in the first PR.
3. **Parts read from bodies.** Yes, hidden. The wrapper's own needs are read from its body, which is the call,
   so it takes the new function's. See O9.
4. **Trials.** No. See O2.
5. **Copied proofs.** A lemma is checked like any other, and a crate "can't declare its own axioms"
   (`rattle/docs/GUIDE.md:193`). What matters is the rule's `axioms` and `logic`, and `unproved`, whose modules
   the theorem "leaves out, except for what the crate's other modules use" (`rattle/docs/REFERENCE.md:72`).
   Compare those attributes in Starlark (§6.3).

## 9. Required changes, ranked

1. **Carry the crate-wide context, or refuse (O4).** Effective marks on each wrapper. Refuse on
   `specs/Allows.antt`, and on constants, types or models that differ. Without this the tool passes edits that
   break callers.
2. **Prove only through Bazel's rules (O1), and call the result a library's theorem (O2).** No steps by hand
   outside tests. No trials. No "verdict".
3. **No text surgery (O3).** Read Rattle with `//compiler/syntax`. In the first PR, rewrite no AnTT: refuse
   unless the specs are the same bytes or lie in crates below both.
4. **Settle the tactic question by experiment first (O5).** Each crate against itself has to pass before the
   design is fixed. Add the default tactic for the wrapper's module only.
5. **Drop `CONTRACTS.lock` (O6).** The authority is a crate in the tree, as in zlib, or the base revision that
   the user names.
6. **Cut the first PR to §6.** One crate, one rule, one use. Capability B becomes documentation.
7. **No report format yet (O8).** Pass or the compiler's own errors. No JSON, lattice or counterexamples until
   a user needs them, and then use the goals' names.
8. **Rename (O10, §4).** `tools/follows`, `follows_test`, "follows from", "restates", "shown", "refused".
9. **Replace the syntactic fast path (O9)** by a comparison of the compiler's own outputs, if `study.sh` shows
   that they are stable. Otherwise have no fast path.
10. **Keep the split (O11).** Rattle reads source, Starlark reads attributes, bash runs tests and lays out
    revisions.
11. **Tests as in §7,** in the tree's three existing styles: a test crate, golden errors, and `variants.sh`.
12. **A README in the house style,** with what is proved, what is tested, and known limits. Turn the draft's
    "unsupported" list into that last section, one refusal and one test for each entry.
13. **No compiler step now (§5).** Revisit one printing flag when the tool has shown which facts it cannot get
    from outside.
