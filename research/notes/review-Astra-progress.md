# Review (Astra): direction check of `follows` against the mission

Scope: a direction check, not an end-of-project audit. Reviewed commit 40635fc1f on `research/semantic-review`
(tool) plus the untracked `research/` folder. Statements marked [INFERENCE] come from reading code or docs and were
not run. Everything else was observed. Scratch reproducers are in `rattle/build/follows/astra/`.

## 0. Verdict

Keep the core mechanism: restating the authority's headers over the implementation and letting the compiler's call
rule produce the goals (D1). It is the right mechanism for "old header against new header in one vocabulary", it
adds no trusted code to the proof, and it handles mutable state, termination and panics without new rules.

Change course on four things before building more:

1. **The environment gate is where soundness lives, and it is a word-matching heuristic.** Two of three quick
   probes produced a false "follows" with exit 0 (§2). Make the gate default-deny instead of enumerating cases.
2. **In the mission's central scenario the tool's answer is trivially reflexive.** When an agent rewrites a body
   and leaves the headers alone, the existing build does the proving and `follows` compares a header with itself.
   The tool does not yet say what the human must review. Make that an explicit output: contract-surface diff,
   trust-surface diff, and what the contract leaves open. A probe shows the third is cheap with the same
   mechanism (§2.4).
3. **The dependency rule blocks the mission's named example.** zlib's `faster` and `lean_zip` variants have
   different `deps`, so `follows.sh` will print "Differs outside the crate, so no result counts" and exit 1
   [INFERENCE from `follows.sh` lines 107-110 and the two BUILD files; not run]. D7 also requires identical deps
   for a replacement, which rules out any rewrite that adds a helper crate.
4. **Nothing that tests the hypothesis has been measured.** The agent replacement runs (E3) have the longest lead
   time and the largest unknown (whether an agent gets proofs through at all). Start them now, in parallel with
   the fixes, rather than after more generator work.

## 1. Status per mission section (brief)

| # | Section | Status | Evidence |
|---|---|---|---|
| 1 | Premise as a hypothesis | partial | Falsifiers F1-F5 are pre-registered in `EXPERIMENTS.md`; none tested. |
| 2 | Two contributions, one workflow | partial | A works on a toy crate. B is only "run follows against a revision". The central demo question has no evidence yet. |
| 3 | Repo etiquette | mostly done | Upstream commit recorded; branch exists; upstream push URL disabled; one tool commit (40635fc1f). `research/` is untracked. |
| 4 | Phase I source investigation | done, one gap | `SOURCE_INVESTIGATION.md` (256 lines) and four notes. The six-way distinction (equal specs ... identical executable behaviour) is not written down anywhere; grep for "observational" finds nothing. Citations not re-checked by me. |
| 5 | Phase II prior art | done | `PRIOR_ART.md` with classification §9. Sources not re-checked by me. |
| 6 | Phase III design review | done | Five reviews cover the seven perspectives; strategies A-F in `review-AlternativesReview.md` §5. I found no explicit answers to "the 10 questions". |
| 7 | Contribution A | partial | 21 cases on one 72-line crate. Two incorrect certifications found (§2). Effects give UNKNOWN (case 13). Exit codes do not separate refuted from unknown. |
| 8 | Contribution B | not started | No replacement workflow, no second implementation, no agent runs. |
| 9 | Integration | partial | One tool by construction. |
| 10 | Demos A-I | partial | Toy analogues of B-H in `cases.sh`. A: `demo/search` has only the linear version. I (zlib): not started, predicted blocked (§0.3). |
| 11 | Testing and adversarial evaluation | partial | End-to-end cases only. No generator unit tests, cross-revision, determinism or exit-code matrix. No upstream suites (disk). This review is the first independent adversarial pass. |
| 12 | Experiments | plan only | `EXPERIMENTS.md`; no `RESULTS.md`. |
| 13 | Engineering quality | partial | No change to `compiler/`, `logic/`, `bazel/` (good). One 1,956-line commit. |
| 14 | Flagship demo | draft | `demo/search` crate only. |
| 15 | PR | not started | |
| 16 | Deliverables | partial | Missing: ASSURANCE_MODEL, RESULTS, LIMITATIONS, demo, PR package, executive summary. |
| 17 | Standards | respected so far | Real builds; the relabel in case 11 is disclosed. `PROGRESS.md` is stale: all boxes unchecked, "Next" still says "compile follows tool", no record of a suite run. |

I did not run the 21-case suite. `build/follows/cases/` held reports for two cases only when I looked.

## 2. Soundness probes

Each probe is a copy of `tools/follows/tests/base` as old and new. Run from `rattle/`:
`tools/follows/follows.sh //build/follows/astra/pN/old/base //build/follows/astra/pN/new/base`.
Reports are in `build/follows/astra/pN.report`.

### 2.1 P1: a constant changed through another constant. FALSE "follows", exit 0

Both sides: `pub const BASE: u8 = 200; pub const LIMIT: u8 = BASE;`. New: `BASE = 250`. `capped` is untouched and
still says `ensures { result ≤ types.LIMIT }`.

Observed: `capped: each follows from the other`, then "Every old contract follows from the new one", exit 0.
Truth: old promises `result ≤ 200`, new promises `result ≤ 250`, and the new body returns up to 250. Old does not
follow from new.

Cause: ``restate.rt`, `plan`` refuses a function only if its header *words* contain the changed item's name. The header
says `LIMIT`; the changed item is `BASE`. The comparison is not transitive. The same hole exists for a constant in a
type (`[u8; N]`), a constant set by a `const fn` whose body changed (bodies are never compared), and a type alias
chain [INFERENCE for these three].

This is the mission's "hidden semantic change via a referenced definition" (Case E) and its transitive-dependency
requirement. Case 10 (`changed_constant`) passes only because the header names the changed constant directly.

### 2.2 P2: a public function made private. FALSE "follows", exit 0

New: `pub fn larger` becomes `fn larger`. Nothing else changes.

Observed: `larger: old follows from new`, final line "Every old contract follows from the new one", exit 0.
Truth: the function left the public interface; every outside caller breaks.

Cause: `implementation.function(&key)` ignores visibility, `signature` leaves it out, and the restated module is a
child module, so it can call a private function. The reverse direction skips the function silently because the new
side no longer lists it as public. The same applies to a `pub mod` made private and to `pub` narrowed to
`pub(crate)` [INFERENCE].

### 2.3 P3: both crates `proved = False`, one `ensures` weakened. Not certified, but misdiagnosed

Observed: every function reported `vacuous: old's goals are shown only because requires returnscan't hold`, exit 1.
The canaries "passed" because nothing is checked, so the tool failed closed by luck. The message is wrong (the
crate is unproved, not vacuous) and has a missing space. Refuse `proved = False` and any `unproved` module up front,
and keep the canary as an explicit positive control ("a false goal must fail in this harness").

### 2.4 P4: does a contract determine its result? Feasible with the same mechanism

Added to a copy of the base crate (`build/follows/astra/det/base/src/lib.rt`), then one `bazel build`:

    #[partial]
    pub fn capped__determined(value: u8) {
        let a = capped(value);
        let b = capped(value);
        prove! { a ≡ b };
    }

Observed: the same function over `larger` (`ensures { result ≡ specs.larger x y }`) was proved. Over `capped`
(`ensures { result ≤ types.LIMIT }`) the build failed with AnTT's values: `capped-a.result = 1`,
`capped-b.result = 0`, `args.value = 0`. So one more generated function per contract tells a reviewer whether any
two implementations of it must return the same result, and gives values where they need not. See §3.2.

### 2.5 From reading the code, not run

- `vacuity-unchecked` is written to the results file but never read: `status_of` returns the earlier `shown` line
  and `vacuous_of` reads only `vacuous`. If the canary build fails for another reason, the function is reported as
  following with no vacuity check and no notice. [INFERENCE]
- Methods of trait impls are never listed. `inventory.rt` records a trait impl only as a `Declared` item. D3 says
  they are "refused in this version"; in fact they are absent from the report, and a crate whose only change is a
  trait method's clauses can still end with "Every old contract follows" if no listed function names a type.
  [INFERENCE]
- "Shown" is the absence of an error in a build that passed. The failure paths I traced fail closed (an unmatched
  goal name becomes UNKNOWN). A positive check, that the restated functions' goal names appear in the build's
  output, would make this robust to a module that was silently not written.

## 3. Direction: what to change now

### 3.1 Make the environment gate default-deny
Three quick attempts found two false certifications, and both come from the same design: a list of things to
compare, matched by name. Each adversarial pass will find another. Invert it: any difference in a non-function item
(constant, static, type, impl, macro, `use`, ghost import, visibility, module tree) refuses every function, unless
a dependency closure computed from the parse shows the function's contract cannot reach it. Then relax case by
case, each with a regression case. D8's sentence "a bug in the generator can ask the wrong question but cannot
forge a proof" understates this: for a semantic diff, asking the wrong question is the unsoundness, and the
generator, the awk parser and the bash state machine are all trusted for the verdict.

Default-deny raises the refusal rate, which collides with falsifier F1. That is the real trade-off of D2, and it
needs measuring now: run each of two or three real crates against itself and count refusals by reason. That list
should set the generator's priorities, not guesses.

### 3.2 Output the review surface, not only per-function verdicts
The question to answer is "what does the human need to review after an agent rewrites the implementation?". Under
this design the honest answer has four parts, and the tool prints only part of the first:
1. Contract surface: headers, `specs/`, types, constants. Unchanged, or changed with the follows verdict.
2. Trust surface: axioms, `unproved`, `proved`, `extern`, `#[unconfined]`, `logic`, over the dependency closure.
3. What the contract leaves open, per function (§2.4): "determined" means two proved implementations agree on the
   result wherever `requires` holds; "open, at these values" is what the reviewer or a test must look at.
4. What no contract covers: time, memory, stack.

Part 3 turns the mission's Case F from a disclaimer into a finding, and gives the flagship a real answer. For
`demo/search`, I would expect `lower_bound` and `contains` to be determined and `find` ("a position") to be open,
which is exactly where a binary search may differ from the linear one [INFERENCE; the tactic may leave the
quantified goals unshown, which would be reported as unknown]. Without part 3, a maintainer can fairly say the
tool is `git diff -- specs/` plus a grep of headers.

### 3.3 Replace BUILD byte-equality with a trust comparison
Compare trust attributes over the transitive closure, and require equality only for the dependencies that the
authority's contract vocabulary comes from (for zlib, `//examples/zlib/common`, which supplies
`Rattle.common.specs.Claims`). The harness build already proves the implementation against its real dependencies.
Then run `faster` against `lean_zip` immediately. The variants are 24 lines each, and the mission says zlib first.

### 3.4 Refusing on any spec difference is too coarse for real changes
Adding one unrelated definition to `specs/Lib.antt` refuses every function. Refusal is an acceptable answer under
the mission ("or explicit unknown"), but at file granularity it will dominate real histories. Minimum: refuse per
definition cone (names reached from the header through the spec files). Do this after 3.1-3.3.

### 3.5 Smaller
- Exit codes: refuted, not shown, refused and unknown all exit 1. Separate "refuted with values" from the rest.
- No cross-revision case exists, though `REV://` is the authority mechanism for B.
- `cases.sh`: `case_` deletes every case's folder even when the run is filtered to one case [INFERENCE]; case 6
  has an edit that replaces a string with itself; case 17 checks no exit status.

## 4. Biggest risks to the mission

1. **Narrow value band (F3).** The tool discriminates only when clause text changes while specs, types and
   constants stay identical. Outside that band it is reflexive or refuses. If the mutant corpus shows the existing
   build already rejects most weakenings that a consumer uses, A's measured margin is "unused weakenings" plus
   localisation. Run a small E2 early and position the work on what it shows, including a negative result.
2. **Proof cost of a replacement.** `review-HypothesisSkeptic` §1 puts zlib at about 2.7 proof lines per code
   line. Whether an agent can deliver a *proved* binary search from the spec alone is unknown, and the flagship,
   Case A, E3 and the economic model all depend on it.
3. **Soundness by enumeration** (§3.1).
4. **Refusal rate on real crates** (generic impls, trait methods, spec bytes, deps). Unmeasured.
5. **Schedule and disk.** 5.8 GB free; upstream suites are infeasible and must be recorded as a limitation.
   Sections 8, 10 (A, I), 12, 14, 15 and three required documents are not started.

## 5. Most efficient order

1. Fix P1 and P2 by default-deny, surface `vacuity-unchecked`, refuse unproved crates; add the four regression
   cases. Small.
2. Start E3 now, in parallel: blind and optimizer agents on `demo/search`. It is independent of tool polish and
   yields the second implementation the flagship needs.
3. zlib `faster` against `lean_zip`, with the dependency rule changed (§3.3).
4. Reflexive runs on two or three real crates to measure refusals by reason.
5. Review-surface report with the determinism check (§3.2); build the flagship on it.
6. Small E2 (F3), then E4 and E5, then `RESULTS.md`.
7. `ASSURANCE_MODEL.md` (with the six-way distinction), `LIMITATIONS.md`, PR package, persona reviews.

Not now: wider generator coverage (generic impls, async, trait methods) and JSON polish, until step 4 says which
refusals matter.

## 6. Overclaims in docs and wording

- **"BREAKS CALLERS"**: the values are a witness over the clauses, as D4 says. The new body may never produce them
  and no caller may rely on the lost fact. Say "old does not follow from new (values over the contracts)".
- **"Every old contract follows from the new one, as far as the restated clauses say."** Printed in P1 and P2,
  where it is false. "Public functions of the old crate" also omits trait-impl methods.
- **D8 "no new trusted code"**: true of the proof, not of the verdict (§3.1).
- **D3 "compared by text; any difference refuses each function whose header names one of them"**: accurate as
  written, but presented as carrying A's environment; it is not transitive (P1).
- **D3 "after a crate-name rename when the two crates are named differently"**: `follows.sh` exits 2 when the
  names differ.
- **D3 "`axioms` on I is printed on every result"**: not implemented; only a BUILD difference is printed.
- **D3 "trait impls' methods: refused"**: they are not listed at all.
- **D6 "never as follows" for vacuity**: `vacuity-unchecked` falls through to "follows" (§2.5).
- **D7 (acceptance rules for a replacement)**: reads as built; no replacement mode exists.
- **"vacuous: ... can't hold"** for an unproved crate (P3) is a wrong diagnosis.
