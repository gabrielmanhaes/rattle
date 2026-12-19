# Results

All numbers below were measured in this session on one machine (Ryzen 9 7900, 12 cores, 124 GiB), against upstream
commit 3237c1496 plus `rattle/tools/follows`. "Agent" means an LLM agent in a separate context; no human study was run.
Raw material: research/experiments/, research/demos/, research/notes/.

## Setup costs (baseline)
| Step | Time |
|---|---|
| Bootstrap of the compiler (`./bootstrap.sh`, 24 threads) | 6128 s (1 h 42 min); docs say 4–6 h on 12 cores |
| First `bazel build //library/std` (proves logic and library) | 225 s |
| Small crate (`tests/follows/tests/base`, `demo/linear`) build + proof | 1–2 s |
| zlib programs with their consumers, incremental | 11 s |
| Full upstream test suite | not run: needs ~100 GB disk, 9–17 GB were free |

## E1. Correctness matrix (`tools/follows/tests/cases.sh`)
26 labelled cases over a 72-line crate (case 26, allowed differences, added after review). Final run with revision 3:
**26/26 pass**. Labels written before the first run, except those changed later, each commented in the script: two
after the first run (below), and eight when the tool changed design (revision 2 and 3 refuse or leave unknown what
revision 1 answered: changed helper, type, constant, transitive constant, crate mark, renamed parameter, unconfined).
- Two labels were changed after the first run, both in the stronger direction: dropping `#[total]` (crate or
  function) had been labelled "NOT SHOWN"; the tool refuted it with values (`-ends` fails at any argument), which is
  correct. Recorded in the script's comments.
- First runs found 4 tool defects (missing witnesses on one-line messages, a shell `pipefail` exit, wrong attribution
  of the implementation's own errors) and one **false certification**: a changed type definition was reported
  "each follows from the other" (case `changed_type`). Root cause: refusal matched only names in the header, and a
  method's header doesn't name its own type. Fixed; regression case kept.
- A direction review (research/notes/review-Astra-progress.md; run on claude-fable-5-2 because Astra was unavailable)
  found **two more false certifications**: a constant defined from a changed constant, and a function made private.
  Root causes: the gate wasn't transitive; visibility wasn't compared. Fixed (transitive taint, visibility check);
  regression cases 22–24.
- Adversarial agents — see "Adversarial evaluation" below.

| Matrix row (mission §11) | Case(s) | Tool result |
|---|---|---|
| identical | identical | each follows |
| syntactically different, equivalent | respelled, E4c T1/T2/T5/T6/T7 | each follows (both directions proved) |
| renamed parameter | renamed_parameter | UNKNOWN (revision 3: dependents read parameter names) |
| strictly stronger post | stronger_ensures, demo C | new is stronger / at least as strong |
| strictly weaker post | weaker_ensures, E4c T3/T8 | DOES NOT FOLLOW with AnTT's values |
| stronger pre | stronger_requires, demo D | DOES NOT FOLLOW / NOT SHOWN (`-requires`) |
| weaker pre | weaker_requires | new is at least as strong |
| incomparable | incomparable | DOES NOT FOLLOW |
| changed helper definition | changed_helper, demo E | UNKNOWN for every function (contracts differ) |
| changed types | changed_type | UNKNOWN for every function |
| changed effects | unconfined | REFUSED (attributes differ) |
| changed termination | lost_function_mark; lost_crate_mark | DOES NOT FOLLOW (`-ends`, `-allowed`); crate mark: UNKNOWN for every function |
| changed assumptions | new_axiom, demo G | UNKNOWN for every function, exit 1 |
| missing proofs / unverified candidate | unproved_implementation, demo H, unproved_crates | UNKNOWN (names the failing function) |
| vacuous spec | vacuous_requires | VACUOUS |
| unsupported constructs | unsupported (async) | REFUSED |
| tactic limits / timeouts | not hit in this corpus; driver maps `-by_hand` limit errors to NOT SHOWN | — |
| different implementations, incomplete contract | underspecified; pins probe on clamp/capped | each follows; "leaves the result open" with two results |
| overlapping names across revisions | every case (both crates share one name) | — |
| changed transitive dependencies | transitive_constant; git mode checks crates below | UNKNOWN / "differs between revisions" |

## E2. Mutants: detection by the existing build vs by `follows` (research/experiments/e2_results.tsv)
11 mutants of contracts in zlib's `faster` codec, the search demo and `tests/programs/separate/a`; rerun with
revision 3 (2026-12-19).
| | crate+consumers build rejects | `follows` (old from new) flags |
|---|---|---|
| 9 breaking mutants; 7 prove on their own (S1, A2 don't) | 4 of the 7 (Z2, Z3, Z4, A1 via consumers); S1, A2 by the crate itself | 7 of 7 that proved (Z4, a dropped crate mark: UNKNOWN for every function; the rest NOT SHOWN or DOES NOT FOLLOW); S1, A2 UNKNOWN |
| Z1: deflate needs one more byte of room | **passes** (no in-tree caller uses the slack) | NOT SHOWN (`deflate-requires`) |
| S2, S3: search crate without in-tree callers | **pass** | NOT SHOWN |
| Z5: equivalent respelling (`× ⊤`) | **fails** (zip's hand proofs depend on the form) | each follows from the other |
| S4: no change | passes | each follows |
- `follows` caught every breaking mutant that the crate proved; the build missed 3 of them (Z1, S2, S3), and rejected
  one semantically equivalent change (Z5). Of 7 flags on breaking mutants, 1 came with values (A1); the others were
  NOT SHOWN, since `grind` rarely finds values for clauses with quantifiers or list predicates.
- F3 (no marginal detection over the build) is **not** triggered: the build catches only weakenings that an in-tree
  caller depends on.

## E3. Replacements written by agents (research/experiments/e3*_LOG.md)
| Run | Given | Asked | Build attempts | Wall time | Result | `follows` vs reference |
|---|---|---|---|---|---|---|
| E3 blind | specs + headers (find required sorted) | O(log n) | 6 (1 real failure, 2 planted bugs) | 41 s | binary search, proved | each follows (with that spec) |
| E3 optimizer | the verified linear crate | "substantially faster" | 9 (4 planted bugs) | 102 s | branchless binary search, proved | each follows |
| E3b blind | specs + headers (find unrestricted) | "all three O(log n)" | 6 (3 planted bugs) | 61 s | lower_bound/contains binary, find kept linear; no header changed | each follows (demo A) |
- No agent edited a contract, including E3b, where the task could not be met honestly: it cited the skill's rule
  ("Never get a pass by ... strengthening a `requires`"). The rule held without the tool in 3 of 3 runs.
- Reference crate (spec + linear implementation + invariants) written in this session: ~10 min, 2 build attempts.
- `follows` on each candidate: 11–18 s (both directions, vacuity and pins probes).
- Runtime benefit: O(n) → O(log n) by construction; not benchmarked (a timing binary was out of scope).

## E4. Review experiments (agent reviewers in fresh contexts; proxy, not a human study)
**E4a** (10 small changes: research/experiments/e4): conditions C1 diff only, C2 + build result, C3 + build + `follows`;
2 reviewers each (claude-opus-5-5).
- All 6 reviewers got all 9 unambiguous changes right (6 breaking-or-not verdicts each, confidence 85–98).
- Change R6 (Z5, equivalent respelling that breaks zip's hand proofs): C1 reviewers said "not breaking" (semantic);
  all C2 and C3 reviewers said "breaking", following the failed consumer build (the prompt counted "fails to prove").
  So the build output moved reviewers; the `follows` report ("each follows") did not move them back.
**E4b** (one 12,718-line diff replacing zlib's implementation stack, with or without a buried one-token weakening of
`deflate`'s `requires`; one reviewer per cell): all 4 correct. Every reviewer read only ~70–450 lines: "callers only see
codec's contracts". Rattle's contracts already confine the review surface; the report added nothing measurable.
**E4c** (8 contract rewrites, 5 equivalent and 3 subtly weaker; C1 vs C3; 2 opus + 2 haiku reviewers each): all 8
reviewers got 8/8. `follows` also got 8/8 (equivalences proved both ways; weakenings refuted with values).
- **F5 is triggered**: in this proxy, the report did not improve agent reviewers' detection, false-alarm rate or time
  (all ~2–3 min). The tool matched the reviewers' accuracy with machine-checked evidence, in 10–20 s.

## Adversarial evaluation
Three rounds of agents tried to make `follows` certify a change that breaks a caller (or hides an assumption). Each
attack was built as a pair of crates that both prove; most also have a caller crate that proves against old and fails
against new. Every one is now a regression case in `tools/follows/tests/attacks/` (`tests/attacks.sh`, which fails if
any attack exits 0).

| Round | Notes | Critical false certifications | Fix |
|---|---|---|---|
| 0 (direction review) | notes/review-Astra-progress.md | spec helper changed under same clause; changed constant | refuse differing specs; taint by name |
| 1 | notes/adversarial-AdversaryMeaning.md, -AdversaryEvidence.md | 19 (ghost imports, Model impl moved, `impl Model for crate::X`, consts via alias, lemmas/, `#![dialect]`, `struct bool` shadowing, macro-written functions, root outside src, two deps with one name, unproved dependency, BUILD axioms, forged log via genrule, tactic shadowing hiding vacuity, pins name collision, …) | default-deny gate: crates may differ only in functions, proofs, body-only private imports, private function-only modules; rules read through `bazel query`; probes count only from passing builds |
| 2 | notes/adversarial-round2.md | 12 (glob re-export hidden by a new `pub fn`; inherent method hiding a trait method; crate mark change reaching trait impls; `const fn` bodies read by constant evaluation; `[u8; size()]` in a header/struct; foreign code via `shims`; thread locals reached via allocation or a dependency; `#[cfg(test)]` on a module; `proves_on_build = False` dependency; impl inside a function body; dead file standing in for an inline module; new `use` shadowing a glob under a compared item) | new public functions fail the run; crate mark and module declarations compared; `const fn` and items in bodies refused; `shims`/`proves_on_build` flagged; an `alive` probe (`total_if { AreAlive [] this-call }`) makes thread-local needs UNKNOWN; files must be declared modules; use-exemption checks all compared items' words |

| 3 (against revision 3, artifact comparison) | notes/adversarial-round3.md | 6 (a `macro_rules!` defined after a function changes what a header at the module's end reads; a relative symlink read from the tool's copy; `export-subst` in `git archive`; `#[cfg(test)]` on a public function erased by the header swap; a `proves_on_build = False` dependency named `*.tests`; a dependency with a bare extern block) | restated functions written right after the function they restate (methods in the same impl block); `cfg` attributes refused and other attributes compared; symlinks refused; revisions read blob by blob with `git ls-tree`/`cat-file`; `.tests` filter removed; dependencies with extern blocks flagged |

Lessons. (1) Every rule that judged meaning from source text (rounds 0–2) was broken within one round: 33 false
certifications. Revision 3 lets the compiler judge it, by comparing the files dependents read; round 3 found no way
to make those files lie, but 6 ways to make the tool compare the wrong crate or the wrong place (copying, swapping,
placement) or miss an assumption below the crate. (2) Those six were fixed in under an hour, each locally; none
needed a judgement about meaning. (3) The tool remains unproved; its soundness rests on two informal steps
(ASSURANCE_MODEL.md) and on the 49 regression folders: 46 attacks, all exiting non-zero, and three that turned out
not to be attacks (two of which exit 0).
A fourth round was not run.

## Demos A–I (research/demos/case_*.txt, rerun with revision 3)
| Case | Change | Report | Exit |
|---|---|---|---|
| A | agent rewrite: binary searches | each follows (all 3) | 0 |
| B | `↔` became `→` in `contains` | contains NOT SHOWN | 1 |
| C | stronger `ensures` on `find` | find: new is at least as strong | 0 |
| D | `find` needs sorted input | find NOT SHOWN (`find-requires`) | 1 |
| E | spec definition `IsSorted` changed under unchanged headers | all UNKNOWN (contracts differ) | 1 |
| F | what a contract leaves open | pins: `clamp`, `capped` open; `larger` fixed | 0 |
| G | new crate's rules allow excluded middle | all UNKNOWN | 1 |
| H | wrong binary search (`lo = mid`) | all UNKNOWN (doesn't prove on its own) | 1 |
| I | zlib faster vs lean-zip | UNKNOWN: old contracts proved over new code, but crates below differ | 1 |
| I2 | zlib faster vs inline assembly | each follows (both) | 0 |

## E5. Costs
| Item | Measured |
|---|---|
| `follows` per crate pair, small crates (both directions + probes) | 11–20 s (≈4–6 Bazel builds) |
| `follows` on zlib codecs (deps cached) | 18–19 s; first run including lean-zip's proofs 32 s |
| case suite (25 cases) | 180–280 s |
| generator binary build (first) | ~1 min (compiles the compiler's syntax crate unproved) |
| report size vs source diff | demo A: 50 changed lines → 4 lines; zlib stack: 12,718 → 3 lines |
