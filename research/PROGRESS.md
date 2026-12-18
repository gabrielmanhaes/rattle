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
