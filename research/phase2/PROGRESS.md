# Phase II progress record (survives compaction; read this first)

Assignment: "Rattle Research — Phase II: specification adequacy and the economics of disposable implementations"
(condensed in `research/phase2/CHECKLIST.md`).

## Baseline
- Upstream: 3237c1496bb7566637d2bacf51c67d8c984d4e56 ("Initial release").
- PR branch `follows` at 501663297 (one commit, only `rattle/tools/follows`), PR https://github.com/gabrielmanhaes/rattle/pull/1.
- Research branch `research/semantic-review` at f5a599fd1 (Phase I end). Work continues on this branch; the PR branch
  is rebuilt from it by tree-copy of `rattle/tools/follows` (see Phase I PROGRESS) — never force-push; add commits.
- Disk: ~4 GB free after deleting scratch Bazel outputs (bazel-bin/build/{follows/adv*,agents,spike,e4*}). Delete
  scratch outputs again when below 2 GB.

## Constraints carried over
- Never push to Anthropic; PR only on fork. Research in `research/`; PR branch only tool files.
- One Bazel server: concurrent builds serialize. Agents share it.
- Models: task/reviewer subagents fall back to claude-fable-5-2 / own model; disclose.

## Log
- 2026-12-19: Phase II started. Disk cleanup. Baseline regression (cases.sh, attacks.sh) started.
- Baseline reproduced: cases.sh 26/26; attacks.sh 49/49 before Phase II edits (a mid-run rebuild caused spurious exit-2s, rerun clean later).
- Prior art: research/phase2/notes/pa-{adequacy,relational,replacement-economics}.md. Closest: DafnyCert (arXiv 2611.15548),
  IronSpec, Lahiri FMCAD'24, SAST'26 postcondition completeness (call-twice determinacy).
- Adversarial round 4 (research/notes/adversarial-round4.md): 2 critical (sibling crate in package; multi-line extern),
  probe wording, vac_abs, vis, marks false negative, kinds words, JSON. All fixed; 11 cases in tests/attacks/round4_*.
- Tool: lib.sh (shared), adequacy.sh (standalone adequacy), follows.sh --behavior/--requirements/--inputs; generator
  commands describe/inputs/candidates/cases/others/claims/skeleton (src/adequacy.rt). Model: research/phase2/ADEQUACY_MODEL.md.
- Experiment: PROTOCOL.md (preregistered), DESIGNER_BRIEF.md, orchestrator.py (threads in eval kernel). Hidden material
  in ~/.rattle-exp/{public,hidden}; 9 families designed (search select dedup merge rle parse stock alloc(freemap) zbytes(bytes)).
- Flagship act 3 evidence: build/flagship/recent (agent rewrite scanning from the end): follows OK, --behavior shows
  find returns last match ([0,0],0: Some(0) vs Some(1)).
- Pilot started 2026-12-19 ~08:30: search, select × A–D × events 1–2 (runs in research/phase2/experiment/runs).
