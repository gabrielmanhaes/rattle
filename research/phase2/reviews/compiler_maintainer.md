# Review: PR #1 (`follows`) as a Rattle compiler maintainer

**Verdict: revise.** The idea fits Rattle well: callers see only contracts, so "does the old contract follow from the new one" is something the compiler can answer. The way it gets the answer doesn't fit. Every verdict comes from parsing English diagnostics and Bazel's log framing with awk, and nothing in the compiler's tests pins that text. If I reword one error message, `follows` breaks or, worse, quietly reports a different result. I wouldn't take that maintenance cost as the patch stands.

## Evidence I gathered
- `git diff --stat main follows`: 117 files, +13,248 lines. About 1,270 lines are bash (`follows.sh` 415, `adequacy.sh` 409, `lib.sh` 446). About 1,760 lines are `.rt` (`src/*.rt`). The other ~10k are test `.case` files (60 attacks, 7 adequacy cases) and demo crates.
- The diagnostic parser is `rattle/tools/follows/lib.sh:104-126`. It matches these strings:
  - `` `X` has goals that `` (the compiler emits it at `compiler/cli/rattle/src/sources.rt:302,309`)
  - `no proof can be generated yet`
  - `` `…-by_hand` ``
  - `^    goal [^,]+,`
  - `The hypotheses hold, and the goal fails` and `^ *-- at `
  - `^found [0-9]+ error`
  - `^ *--> `
- `rg "hypotheses hold"` outside `tools/follows` finds nothing in this tree. The witness wording comes from outside the repo (AnTT). A wording change there can't be caught by any test here.
- Bazel coupling:
  - `lib.sh:131-137` and `lib.sh:355-357` split the log on `^(ERROR|INFO|WARNING|Target|DEBUG): ` and `"<label> failed"`.
  - `lib.sh:69-75` reads the rule text from `bazel query --output=build` line by line, including the exact string `^  root = ":src/lib.rt",$`.
  - `lib.sh:79` keeps a hardcoded allow-list of private rule kinds (`_library|_dev|filegroup|_crate_test`, `_binary … _harness`).
- Artifact coupling:
  - `lib.sh:144-145` and `lib.sh:348` decide "proved" by running `grep -a` for a function name inside the binary `bazel-bin/…/NAME.theorem`.
  - `interface.bzl:9-13` reads the internal `ProofInfo` fields `layouts`, `contracts` and `passed_on`, plus `CrateInfo.interface` and `codegen_interface`.
  - `src/inventory.rt:7,169` depends on the in-tree `compiler/syntax` AST (`syntax::{Function, Item, ItemKind, …}`, `parse_borrowed`).
- Run: `FOLLOWS_RUN=review-compilermaint tools/follows/follows.sh --keep //tools/follows/demo/linear:search //tools/follows/demo/binary:search` took 155 s:
  - `lower_bound: each follows from the other`
  - `contains: each follows from the other`
  - `find: NOT SHOWN: old may not follow from new — goals not shown (old from new): find-requires`

  That matches the README. The kept log (`build/follows/review-compilermaint/*.log`) shows the parser's input really is the human text: ``error: `find__restated` has goals that its tactic doesn't prove``.
- Description checks:
  - `origin/follows` and `origin/research/semantic-review` both exist (`git ls-remote`).
  - The demo, report and experiment paths exist on the research branch.
  - The `#10-limitations` anchor matches `REPORT.md:218` (`## 10. Limitations`).
  - 26/26, 60/60 and 7/7 match `REPORT.md:88,92`. The case counts are 60 files in `tests/attacks/` and 7 in `tests/adequacy/`.
  - "three of three fresh agents" matches `REPORT.md:104-105` (3/3 proved and passed follows, 3/3 failed hidden acceptance).
  - I didn't re-run the three test suites myself.

## The ten questions
1. **Title.** "What if implementations were disposable?" is an essay title. A maintainer looking at PRs wants "tools/follows: check that a crate's contracts follow from another's". I'd open it out of curiosity, not because I can tell what it changes.
2. **30 seconds.** The third paragraph of the description gets you there (`follows.sh OLD NEW`, `adequacy.sh CRATE`). The first two paragraphs are motivation. The README's first lines (`README.md:3-10`) are clearer than the PR body.
3. **Demonstration.** Yes. Linear vs. binary search shows a real refutation of `requires`. The backward-scan `find` story (REPORT 3/3) is a concrete example of contracts that leave behavior open, which is exactly what the tool is meant to catch.
4. **Scope.** Too wide for one change. `follows` (contract implication) and `adequacy` (generating rival implementations, running them, checking requirements) are separate tools with separate trust stories. `--behavior` also brings `adequacy`'s execution machinery into `follows`.
5. **Reviewability.** The `.rt` generator can be reviewed. The bash can't really be reviewed, because the meaning sits in awk regexes over text another component produces. Example: `follows.sh:300-358` builds JSON with `sed` escaping (`esc`, `follows.sh:289`). The roughly 10k lines of `.case` files are mostly copies of the same 200-line fixture.
6. **Overstated claims.**
   - The description says "has the compiler prove each old contract from the new one". What actually happens: the compiler builds a generated crate, and bash decides "proved" from the build status plus a `grep -a` of the theorem (`lib.sh:141-146`).
   - The "proved" label in the README tables (`README.md:90`, "NOT REQUIRED … (proved)") is only as reliable as `parse()`.
   - "Checks: 60/60 attacks" doesn't cover a diagnostic changing its wording.
7. **What blocks adoption.**
   - (a) It parses unversioned English output: compiler, AnTT and Bazel.
   - (b) It reads private Starlark providers and a private rule-kind list, so a refactor of `bazel/rules.bzl` or `proofs.bzl` breaks it with no test in `bazel/` to say so.
   - (c) `BUILD.bazel:8`: `proved = False` with `//compiler/syntax` as a dep, in a language whose pitch is proof. That's acceptable for a tool, but any change to the AST API now has to update this tool too.
   - (d) Builds are serial and slow: 155 s for a 3-function demo, with one lock per work dir (`README.md:16`).
8. **What would make it feel native.**
   - Make it a compiler mode, e.g. `rattle check-refines --old … --new …`, or a Bazel rule/aspect that writes a structured result file (TSV/JSON) per goal: function, goal id, status, witness.
   - Have the restate generator name its probe functions in that output, so no shell code recovers names with `sed -E 's/^.*(case|__[a-z]+)_//'` (`lib.sh:362`).
   - Expose a stable `ProofInfo` field for "what dependents read" instead of the private `interface.bzl`.
   - Write the driver in Rattle (`src/main.rt` already exists) rather than bash.
9. **What I would remove.**
   - `adequacy.sh` and `--behavior` from this PR. Land them separately.
   - The `parse()` text scraping, once the compiler emits structured results.
   - The 60 near-duplicate attack fixtures; keep shared fixtures plus small per-case diffs (the round4 cases already show this, at 40-90 lines).
   - The `--json` built by string concatenation in bash.
10. **Unresolved technical concerns.**
    - Parse failures fall into `other`/`unchecked` (`lib.sh:111-112`, `lib.sh:261-263`), so a wording change makes results degrade rather than error out. I'd want to confirm that a rename never turns into a pass. `[INFERENCE]` A rename of the "has goals that" text causes `kind = "other"`, which makes `unchecked`, not `proved`. That's safe in direction but silent in effect.
    - The witness regex depends on text that isn't in this tree at all.
    - `grep -a` of a binary theorem for `_${id}` is a substring heuristic. It isn't structured.
    - `query --output=build` format changes across Bazel versions.
    - The demo's `find` result is "NOT SHOWN" for what is actually a refutation of `requires` that has no witness values. The wording doesn't separate "refuted" from "couldn't decide".

## False assurances
- `README.md:33`: "a function follows if the build passes with it in, and its restated function is in the theorem". "In the theorem" means a byte substring match (`lib.sh:145`). Neither the compiler nor AnTT confirms it.
- `README.md:90`: "NOT REQUIRED … (proved)". The verdict comes from scraped `witness` lines (`lib.sh:121-124`), whose source text I couldn't find in this repo.
- "Checks on this branch" (PR body). They're green, but they pin the tool's own output, not the compiler's diagnostic format it depends on. Nothing in `compiler/` fails when that format changes.

## Findings
**Blocker**
- B1. Results come from regexes over human-readable diagnostics (`lib.sh:104-126`). The compiler and AnTT need to emit a structured, versioned result (goal, status, witness), and `follows` should read only that. Until then, every diagnostic wording change is an undetected break.

**Major**
- M1. `interface.bzl` and `lib.sh:79` depend on private providers and rule kinds. Move "what dependents read" into `bazel/proofs.bzl` as a public output, and add a test in `bazel/` that pins it.
- M2. "Proved" means a substring of a binary theorem (`lib.sh:145,348`). Replace it with a manifest of discharged goals emitted by the theorem step.
- M3. The PR does two tools at once. Split `follows` (implication) from `adequacy` and `--behavior` (generation and execution).
- M4. A hard dependency on `compiler/syntax` internals from an unproved tool (`BUILD.bazel:8-13`, `inventory.rt:7`). Either document it as a compiler-owned tool with an owner, or go through a stable surface.

**Minor**
- m1. Bazel log framing (`lib.sh:133-136`) and `--output=build` line formats (`lib.sh:70,75`) are brittle. Use `--output=streamed_jsonproto` or `cquery --output=starlark`.
- m2. JSON built in bash with `sed` escaping (`follows.sh:289-319`). Emit it from `src/main.rt`.
- m3. The 60 attack `.case` files repeat a ~230-line fixture. Factor it so each case is a diff.
- m4. Reword "NOT SHOWN" for refutations that have no witness, so "refuted" and "undecided" stay separate.

**Nit**
- n1. The title should say what changes (`tools/follows: …`).
- n2. Move the cost and defect statistics (~5x, ~2x) out of the PR body into the report. They describe the experiment, not the patch.
