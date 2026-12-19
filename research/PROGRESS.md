# PROGRESS — Rattle semantic review / disposable implementations

Living record. Survives compaction: read this first after any restart.

## Setup (2026-12-18)
- Repo: /home/gabriel/rattle, fork git@github.com:gabrielmanhaes/rattle (origin), upstream anthropics/rattle (push disabled).
- Upstream commit investigated: 3237c1496bb7566637d2bacf51c67d8c984d4e56 ("Initial release").
- Branch: research/semantic-review. Research artifacts live in /research (NOT part of the upstream-facing patch).
- Hardware: Ryzen 9 7900 (12C/24T, AVX-512), 124 GiB RAM, ~17 GiB free disk (tight; full test suite needs 100 GB -> infeasible).
- Toolchains: rustup nightly-2026-08-15 (+musl target), bazelisk 1.25.0 at ~/.local/bin/bazel (bazel 9.3.1 per .bazelversion), gcc, GNU coreutils 9.11. No Lean (x86-model Lean side not needed for bootstrap).
- README: "Research preview. Not maintained and not accepting contributions." -> no upstream PR; PR only against own fork.

## Bootstrap
- Started `rattle/bootstrap.sh` at (see /tmp/bootstrap-start), log /tmp/bootstrap.log. Docs say 4-6 h on 12 cores.

## Status
- [ ] Phase I source investigation (subagents -> research/notes/*.md)
- [ ] Phase II prior art
- [ ] Phase III design decision
- [ ] Implementation A (semantic diff)
- [ ] Implementation B (replacement workflow)
- [ ] Demos, tests, adversarial eval, experiments, PR

## Log
- 17:10 fork + branch; bootstrap started (~17:53). antt binary available early at rattle/build/cargo/release/antt.
- Phase I: 4 source agents -> research/notes/src-{frontend-cli,logic-contracts,antt,examples}.md
- Phase II: 2 prior-art agents -> research/notes/prior-art-{diff,replace}.md; consolidated research/SOURCE_INVESTIGATION.md, research/PRIOR_ART.md
- Phase III: 5 reviews -> research/notes/review-*.md; decisions in research/DESIGN_DECISIONS.md (supersedes DESIGN_DRAFT.md)
  Key: mechanism = restate authority headers verbatim over implementation code (zlib-variant idiom); harness = copy of
  implementation crate + `restated` module per module; refuse on differing specs/types/consts/Allows/attrs; proved only
  from full bazel builds; vacuity canaries; no lock file (authority = git rev or crate); name "follows".
- Freed disk: `uv cache clean` (user-approved).
- Drafted rattle/tools/follows/{BUILD.bazel,src/main.rt,src/inventory.rt,src/restate.rt} (uncompiled; Rust dialect, proved=False).

## Next
1. When bootstrap ends: build library (`bazel build //library/std`), then experiments by hand on tests/programs/separate/a:
   reflexive restatement, goal names, default tactic naming (`m-restated-default_tactic`), method AnTT names, marks.
2. Compile follows tool, fix errors; write follows.sh driver.
bootstrap: 6128s, sha256 f33002fb...

## 19:30 status
- Compiler bootstrapped (1h42m). Library build 225 s. Disk: freed build/stage1-4 (~6 GB).
- tools/follows works end to end; committed 40635fc1f. Case suite: 25 cases, all pass after fixes.
- Direction review (requested as Astra 6.3; the harness ran it on fallback model claude-fable-5-2): research/notes/review-Astra-progress.md.
  Found 2 false "follows" (transitive constant; function made private) -> fixed with transitive taint + visibility check,
  regression cases 22-24. Also: unproved crates now not asked; vacuity-unchecked blocks "follows"; BUILD compared by
  trust attributes only; wording "DOES NOT FOLLOW" (witness over clause values) instead of "BREAKS CALLERS";
  new "pins" probe: does the new contract fix the result.
- E3 (AI replacements) first run: blind agent (spec only) wrote+proved binary search in ~41 s, 6 attempts;
  optimizer agent: branchless binary search in ~1m42s, 9 attempts (4 deliberate bug probes). Both: follows -> each
  follows from the other, exit 0, ~12 s per check. Logs: rattle/build/agents/*/search/LOG.md.
## Next
- zlib faster vs lean_zip (Case I); refusal rate on real crates (reflexive runs); E2 mutant corpus; E4 review experiment;
  economic model; ASSURANCE_MODEL/LIMITATIONS/RESULTS; flagship demo; PR.
## 19:50
- E2 mutants done (research/experiments/e2_results.tsv): Z1 (deflate +1 byte room) passes the full zlib build incl. consumers but follows flags it; Z5 (equivalent respelling) breaks consumers' hand proofs while follows says each follows; S2/S3 (no consumers) only follows flags.
- E3b: blind agent asked "make all O(log n)" with find unrestricted: kept find linear, changed no header (cited SKILL rule). demo/mixed.
- Demos A-I run: research/demos/case_*.txt (script research/demos/run_demos.sh). zlib faster vs lean_zip / assembly: each follows (18 s).
- E4 review experiment running: 6 reviewer agents (C1 diff, C2 +build, C3 +follows) on 10 blinded changes (research/experiments/e4).
- Adversarial agents AdversaryMeaning / AdversaryEvidence running.
- ASSURANCE_MODEL.md written; tools/follows/README.md written.

## 2026-12-19: revision 3, round 3, PR
- Revision 3 replaced the source-text gate with a comparison of what dependents read (interface.bzl), after the user
  asked to fix the root cause instead of narrowing the contribution. Spike: notes/artifact-spike.md.
- Adversarial round 3 against revision 3: 6 findings (copying, placement, `cfg`, assumptions below); all fixed.
- Final checks: cases.sh 26/26; attacks.sh 49/49 (as reviewed; every attack exits non-zero); demos A–I and E2 rerun.
- Persona reviews: notes/pr-persona-reviews.md; description revised accordingly.
- PR branch `follows` (one commit, 501663297, only rattle/tools/follows) pushed to the fork;
  PR: https://github.com/gabrielmanhaes/rattle/pull/1; patch: research/patch/.
