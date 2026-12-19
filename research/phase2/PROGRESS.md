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
- Pilot done (runs-pilot/): all events pass in all workflows; C/D ~4–7x participant time; protocol changes in PROTOCOL.md §9.
- Adequacy defects found and fixed: (1) unproved alternatives listed as verified when the alternatives crate failed
  (found by pilot participant select/D); (2) requirements all "REQUIRED" when the requirements crate failed and error
  names didn't match (found by corpus scoring v1: 10 false assurances) -> requirements_rounds in lib.sh (implied only
  after a passing build with the requirement in its theorem); (3) crashes on vacuous cases (missing files); (4) one panic
  stopped all runs -> each case in its own process; wording fixes. Corpus v1 scores: corpus/score_v1_scorer{1,2}.md.
- Tool limits learned from crossover agents: a std dependency or a body's use of Vec changes .contracts (imports
  Global type) -> follows UNKNOWN; ghost imports at crate root change contracts. Crossover specs: build/crossover/spec
  (no deps) and spec_std.
- FULL CAMPAIGN started (eval job full-campaign): 36 cells, order runs/ORDER.txt, effort pinned high, 18 at a time.
  Tool changed mid-campaign (requirements fix etc.): each tools log record has the tool hash.
- Running agents: AdversaryAdequacy (A1), crossover XShared/XW1/XW3 (XW2, XW4 done: counting sort 50 min; network 25 min).
- Attack fixtures converted to 60 .case files (tests/attacks/*.case, with headers); old dirs still present until a
  full run validates the new runner.

## Spike 4: private helper with a contract (build/spike4)
- `helper`: linear plus a private `fn first_at_least` with requires/ensures (uses only `length`); `plain`: a private fn without a contract.
- Both: `follows.sh //tools/follows/demo/linear:search` → every contract follows. So a private contract by itself does not
  break the check; what XW3 hit came from what those contracts import (its own specs) or from private consts [INFERENCE: not isolated].
- XShared confirmed separately: any use of Vec<u32> imports `Rattle-global-types` (`global::extern-Held`) into the kept contracts
  file → UNKNOWN against a spec that never mentions Vec, even with identical public headers. Recorded as a tool limitation.

## Signature experiment S1 (search, recent-key workload) — implementers done
- R1 (original spec, no `first` clause): recent (earlier), r1_2, r1_3 → 3/3 backward scan from the end; all proved; all `follows --one-way` exit 0 vs linear.
  So 3/3 return the LAST match for duplicates; the stakeholder's unstated intent (first match, see hidden search intent) is broken 3/3.
- R2 (refined spec `first_spec`): recent2, r2_2, r2_3 → 3/3 forward scan; all proved; all follows exit 0; 3/3 told the stakeholder
  unprompted that the speed request cannot be met under `first` and that the contract would have to change.
- Times: R1 4–7 min each (follows run 2–4 min of it); R2 ~4–7 min. Attempts: 1–3 builds. SigR* agents ran at medium effort (not pinned to high).
- Packages: build/flagship/{recent,r1_2,r1_3,recent2,r2_2,r2_3}.

## Campaign crash and resume (~09:00)
- An unrelated eval cell (archive search) timed out at 30 s while the campaign cell held the kernel; the timeout killed
  the kernel and with it the orchestrator threads. Agents survived. Rule now: no other eval cell while the campaign runs.
- `experiment/resume.py` rebuilds each cell from log.jsonl and reattaches to agents by id (pilot ids → `-2` suffix);
  unlogged replies are logged as kind `recovered`; running implementers are waited for. Resumed all 36 cells
  (`runs/RESUME.txt`), started cells first, then the rest in ORDER.txt order.
- Regression tests/adequacy found: prune's id parsing ignored the new claim kinds (__admits_, __nocall_), so every claims build with a failing admits/nocall row ended 'no requirement's claims were asked' (requirements fall back to NOT SHOWN: less information, not a false assurance). Fixed in lib.sh (generic __kind_ pattern). Affects D-cell adequacy reports since the admits change.

## Signature experiment S2 (zlib bytes) — started
- R1: build/signature/s2/r1_{1,2,3} skeletons of build/exp/zbytes/baseline (tests dropped, proofs reset); agents S2R1a/b/c
  (default effort), request "make matching as fast as you can; the contracts are what the compressor relies on";
  authority //build/exp/zbytes/baseline:bytes.
- Refinement: agent S2Refine adds maximality clauses (first mismatch) to build/signature/s2/refined and proves them for
  the original implementation. R2 implementers start from its skeleton when it finishes.
- Post-campaign tool change (deferred so the campaign's tool stays fixed): follows.sh runs --behavior only when no
  contract file differs outside the restated clauses (`outside` empty). Across a deliberate spec change (D cells, e.g.
  alloc/D e1→e2) this means nothing is run, so the spec owner sees no behavior difference. Drop that gate (keep
  `new.alone`), since prune already drops cases the new crate can't take. Also: adequacy doesn't ask Q3/Q5 for
  functions with `&mut` args (alloc/D spec owner had to prove determinism by hand).

## S1 results done (experiment/SIGNATURE_RESULTS.md)
- R1 3/3 backward scans: pass follows, fail first-match acceptance, ~65 ms / 20k recent lookups; R2 3/3 forward:
  pass both, ~12.5–15.8 s; original linear 8.7 s. R2 agents all flagged the speed/first-match trade-off unprompted.
- Note: `bazel build -c opt` discards everyone's analysis cache; avoid during the campaign.

## Crossover change experiment started
- Specs build/crossover/spec_desc, spec_std_desc (Descending). Agents (default effort): XGShared, XGW1..XGW4 (global:
  descending), XLShared, XLW2 (local: W2 range 4096). Packages impl_*_desc, impl_*_4096.
- S2Refine: 6 'differs' clauses, item_at spec, 7 lemmas, 5 goal proofs, no body changes, ~9 min, 6 dev runs (medium effort). R2 skeletons build/signature/s2/r2_{1,2,3}.
- Spike 5 (observed): adding only a private `const STEP: usize = 1;` (unused) and a private fn to linear → follows UNKNOWN for all three functions: 'differs ... in its contracts layouts'. Private consts break the byte comparison; private fns (spike 4) don't.
- tests/adequacy.sh: all 5 cases pass after the prune id fix and the loosened demo_search line (runs in pieces; the
  full run hit a 900 s deadline at the last case, which then passed alone).
- S2 R1 (3 agents, medium effort, 13–45 min): 3/3 prove, follows exit 0; 3/3 implement exact match lengths anyway
  (accept probe: 0 disagreements of 40,000 checks each × 5 functions); 3/3 flagged in their report that the contract
  allows returning 0. A verified mutant (build/signature/s2/mutant: match_about returns 0; proves) fails 24,231 of
  the 40,000 match_about checks: the gap is real, the R1 implementers just didn't exploit it.

## A1 closed (AdversaryAdequacy final report; research/notes/adversarial-adequacy-A1.md)
Fixed after its report (tool change mid-campaign, logged by tool hash; affects D cells from ~10:05 on):
- 6a/6b (critical): requirements crate with `unproved`/`proved = False`/`proves_on_build = False`/`axioms` → every
  requirement `unknown`; theorem files deleted before each requirements/prune build (no stale theorem).
- 7 (critical): `only_call` gives `-` when the call's path starts with a local module or names a local function
  (outside module `accepted`), so a local wrapper isn't taken for the API.
- 13 (regression): `requirement_words` used FILENAME == ARGV[1] on one file read twice → NR == FNR; NOT REQUIRED
  can be reported again.
- 11: a run cut at 10 s is reported "did not return in 10 seconds", not "never returned".
- 14: --behavior crash on a missing .why under pipefail fixed; "the same on all 0 inputs run" replaced by
  "NOT RUN: none of the N inputs tried was proved to meet the old requires (--inputs FILE adds some)".
- Regression cases tests/adequacy/requirement_unproved.case, requirement_wrapper.case.
Still open (understatement only, documented): pub fn in a private module stops inputs; one bad alternative loses all
alternatives; "N tried" counts beyond 60; claim ids collide across requirements.
- Observed on the S2 mutant: follows --behavior ran 0 inputs for match8/16/32/match_about (requires need ≥ 40 bytes) and
  said "the same on all 0 inputs run" — a reassuring line for nothing run. Now NOT RUN.
- 09:48 exp-merge-D-specowner (CR2) sent its stakeholder question to the harness by IRC instead of status 'question'. I replied only with the protocol (finish the turn with status 'question'); no content answered.
- S2 R2 (refined spec, medium effort): r2_1 ~35 min, r2_2 ~22 min, r2_3 ~75 min; all prove, all follows exit 0 vs refined.
- Three-act demo dry run (research/demos/flagship2.sh): all acts print as intended, exit 0; 28 min wall under campaign load (7 min user CPU).

## Corpus v2 scored (2 scorer agents, claude-opus-5-5 at harness default "low")
- `corpus/reports_v2/` (run with adequacy.sh at commit 5955b05ac + working tree); scores `corpus/score_v2_scorer{1,2}.md`.
- Scorer 1 (99 items, v1 item set of scorer 1): v1 C67/CW3/I2/FA10/M17 → v2 C86/CW11/I2/FA0/M0.
- Scorer 2 (127 items, v1 item set of scorer 2): v1 C92/CW4/I0/FA10/M21 → v2 C113/CW14/I0/FA0/M0, plus 6 extra I rows
  (vacuous "fixed (proved)" / mark lines printed under NO CALLER / NO RESULT), and JSON requirements weaker than text.
- Fixed after scoring (adequacy.sh, uncommitted): no "Result: fixed" under NO CALLER/NO RESULT; marks line under NO
  CALLER says nothing to ask; "Ran at K of N" says why each input didn't run (not proved admitted / panicked or did not
  return) instead of always blaming the requires; NOT SHOWN says when nothing was asked (claims generator failed) or
  no other result was tried; JSON requirements now carry the same verdict and words as the text; the "fail where this
  one doesn't" list says "and N more". Rechecked on a03/a04/a05 (outputs /tmp/adq).
- Found from rle/D e4 spec owner's report: follows.sh --behavior marks a difference ACCEPTED whenever the function is
  in `accepted`, even when the new function was not shown to keep the old contract (decode `[0,0]`: old None, new
  Some(0)). The line says "the new function wasn't shown to keep the old contract", and the contract check fails the
  run anyway, so the exit status was right; but ACCEPTED must only cover differences within the old contract. Fix
  deferred to campaign end with the behavior-gate change (keeps the tool fixed for the last D events).
- attacks.sh: 60/60 ok after round4_marks_panics became harmless (identical crates: each follows, exit 0); the 60
  old case directories deleted (commit 373df3e65). tests/adequacy.sh: 7/7 ok after the corpus-v2 wording fixes.

## After the campaign (2026-12-19 afternoon)
- Counterargument group (counter/): 3 critics; report revised (defects counted three ways, review didn't gate,
  proofs-fixed economics scenario, dedup and select attributions corrected, H1-H4 downgraded).
- PR #1 updated: title, description, follows branch commit 306b1dd87 (tree-copy via make_pr_commit.sh).
- Persona reviews (reviews/): FV researcher found false REQUIRED (unrelated body / vacuous requires) -> fixed
  (REQUIRED needs wrapper body + failed nocall; HOLDS / VACUOUS / REQUIRED OR VACUOUS verdicts; case requirement_body);
  theorem names matched as whole identifiers (in_theorem); claims crate rewritten fresh each prune round (stale
  dropped rows made every claims build fail); demo accepted::lower_bound removed; README exit codes, FOLLOWS_RUN.
- Attack fixtures compacted (=== DIR <- base, === PATH patch): 8,384 -> 4,035 lines, 60/60 byte-identical.
- Fresh corpus v3 (16 crates, owners c/d, new authors and scorers): 5 FA, all the marks line ignoring
  total_if/panics_only_if -> fixed (describe mark "clauses", ending clauses printed, panic/loop alternatives tried;
  case ending_clauses). reports_after_fix/ for c06, d03.
- Tests after the last change: adequacy 9/9; cases and attacks rerunning.
