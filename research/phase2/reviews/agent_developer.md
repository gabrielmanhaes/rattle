# Review of PR #1 (fork) from a developer who uses coding agents every day

Verdict: **revise.** `follows.sh` (with `--one-way --behavior --json`) is a gate I'd actually put after an agent's
rewrite. `adequacy.sh` works and gives the same answer each time, but it can't act as a gate yet, and the report has
an unfilled section.

## Runs I did (from `rattle/`, `FOLLOWS_RUN=review-agentdev`, shared Bazel, warm cache)

| Command | Wall time | Exit |
|---|---|---|
| `follows.sh --one-way --json //…/linear:search //…/recent:search` | **50 s** | **0** |
| `follows.sh --one-way --behavior --json --requirements //…/requirements:reqs linear recent` | **165 s** | 1 |
| `adequacy.sh --requirements //…/requirements:reqs //…/linear:search` | **73 s** | **0** |

The adequacy text matched `research/demos/recording/flagship.txt` line for line, so the output is reproducible. The
only differences were the per-function header line and the closing caveat line, which my diff extraction trimmed. The
`--behavior` JSON includes structured rows, for example `{"function":"find","input":"[0, 0], 0","old":"Some(0)",
"new":"Some(1)","decision":"undecided"}`, which an agent can parse directly.

## The ten questions

1. **Title.** "What if implementations were disposable?…" frames it as an essay, not a tool, so I almost skipped it.
   For a tool PR I'd want something like "tools/follows: check an agent's rewrite keeps every contract, and show what
   a spec leaves open".
2. **30 seconds.** Mostly yes. The paragraph in the description that starts "This adds two scripts" is clear. The
   first two paragraphs are motivation, and the useful content starts in the third.
3. **Demonstration.** Yes. Act 3 (`flagship.txt`, the `--behavior` block) is the agent failure I see all the time:
   the code type-checks, the contract is kept, the tie-breaking changes. It shows `old gives Some(0), new gives
   Some(1)` without anyone reading code. That alone is worth investigating further.
4. **Scope.** Too wide for one PR. 117 files and +13,248 lines (`git diff --stat main follows`), of which 60 files and
   8,384 lines are attack fixtures. The tool code is about 3,000 lines (`wc -l tools/follows/*.sh src/*.rt`). The
   six-crate demo set could shrink.
5. **Reviewable.** The code itself, yes. In practice no: 1,270 lines of bash (`follows.sh`, `adequacy.sh`, `lib.sh`)
   that call into 1,759 lines of Rattle code generators. I'd split it in two: (a) `follows.sh` with `--behavior`, and
   (b) `adequacy.sh` with the requirements crates.
6. **Overstated.**
   - Report §1.1: "works … without false assurances". The fresh-corpus result that would back this is a placeholder
     (REPORT.md:94-96 "(Filled in from `corpus/v3/`.)"), and `research/phase2/corpus/v3` doesn't exist (`ls` fails).
     v2's 0/0 was scored on the corpus its own fixes were tuned on (the report says so itself).
   - "`adequacy.sh` helps check" (description) against §1.3: "the adequacy tool's output did not change an outcome in
     the campaign". The description should say this.
7. **Blockers to adopting it in an agent loop.**
   - **Latency.** 50 s per plain `follows` and nearly 3 min for `--behavior`, on a tiny crate with a warm cache. Too
     slow to run after every agent edit; fine as a pre-merge gate. One run at a time per build dir ("a second waits",
     README) blocks parallel agents unless each sets its own `FOLLOWS_RUN`, and that isn't documented as the way to
     run in parallel.
   - **`adequacy.sh` exit status.** It exits 0 when a result is OPEN and a requirement is NOT SHOWN (my run;
     `adequacy.sh` ends with `((${#outside[@]} == 0)) || exit 1; exit 0`, so it only fails on "Not asked"). An agent
     loop can't gate on it, and the README doesn't document its exit status (`grep -n Exit README.md` only finds
     follows' line 55).
   - **`follows.sh` without `--behavior` exits 0 on the bad rewrite.** That's correct by design, but an agent given
     the README's first command passes the exact bug the demo is about. `--behavior` should be the default for the
     agent use case, or at least documented as such.
   - **Working around UNKNOWN.** README "Known limits": a body using `Vec` or a private `const` gives UNKNOWN, so
     "implementations written to pass therefore inline constants and avoid `Vec`" (also REPORT §10). Agents will
     optimize for the gate, which means this pushes them to write worse code.
   - Only free functions over integers, bool, integer slices and `Option` are covered (README). Most real crates are
     out of reach.
8. **Making it feel native to Rattle.** A Bazel rule or `bazel run //tools/follows -- OLD NEW` instead of
   cwd-sensitive shell scripts ("run this from Rattle's folder"). Compiler-produced interface artifacts instead of
   parsing error wording (README: "a change to their wording can make it report UNKNOWN"). A stable JSON schema that
   is documented in the README.
9. **What I'd remove.** Most of the 60 attack `.case` files from this PR; keep a representative dozen and move the
   rest to the research branch. Also the near-duplicate demo crates (`mixed`, `binary` are only in Act 1 and the
   README). And the philosophical framing in the title and first two paragraphs.
10. **Unresolved technical concerns.** Fresh-corpus validation is missing (Q6). `adequacy` only explores tiny inputs
    ("A result that no other implementation was found for may still be open"), so a clean run tells an agent little.
    The tool is bash scraping compiler output. Lock contention under parallel agents. And `&mut` results aren't
    pinned (REPORT §10).

## False assurances in the reports I read

- None in the tool output I generated. "Every old contract follows …, as far as the restated clauses say" is
  appropriately hedged. Adequacy prints "may still be open".
- One risk: Act 1's follows output says "Every old contract follows" for `linear`→`mixed`, and the same tool says the
  same for `linear`→`recent` (my JSON run: `"follows": true`, exit 0). For a reader driving agents this line reads as
  "safe to merge". The report should put the `--behavior` caveat next to it, not two acts later.
- REPORT §3 table row "Fresh corpus … see `corpus/v3/`": that's a citation to evidence that doesn't exist.

## Description accuracy

- Links: the branch `research/semantic-review`, `flagship.txt`, `flagship.gif`, `REPORT.md` and `experiment/` all
  exist on `origin/research/semantic-review` (`git ls-tree`). The `#10-limitations` anchor matches the heading
  "## 10. Limitations".
- "~5x the agent time": 562/113 = 5.0 and 663/127 = 5.2 (REPORT §5 table). Accurate.
- "about twice the defects": C 9 and D 8 against A 5 and B 4, so 1.6–2.25x. Fair.
- "three of three fresh agents": matches REPORT §1.2 and §4.
- Test counts: there are 60 attack cases and 7 adequacy cases (`ls | wc -l`), which matches 60/60 and 7/7. I didn't
  rerun `cases.sh` (26/26) because of the time it takes, so that count is unverified.

## Findings

**Blocker**
- REPORT.md:94-96: §3.1 "Fresh corpus" is a placeholder and `corpus/v3/` doesn't exist, yet §1.1's "without false
  assurances" rests on it. Fill it in, or drop the claim to "on its tuning corpus".

**Major**
- `adequacy.sh` always exits 0 except for "Not asked". Add an exit code (or `--strict`) that fails on OPEN or NOT
  SHOWN results, and document the exit status in the README, so agent loops can gate on it.
- Make the agent gate obvious. The README's first example (`follows.sh` without `--behavior`) passes the demo's
  buggy rewrite with exit 0. Add an "agent gate" recipe: `follows.sh --one-way --behavior --json --requirements …`.
- Latency: 50 s and 165 s on a 3-function demo, warm. Report timings in the README, and document setting
  `FOLLOWS_RUN` per agent to avoid serializing on the lock.
- UNKNOWN on `Vec` or private `const` pushes agents to contort their code to pass the gate. Fix it (compiler interface
  artifact) or flag it prominently as a reason not to use the tool yet.

**Minor**
- Split the PR into follows/--behavior and adequacy, and move most attack fixtures to the research branch.
- Document the JSON schemas (field meanings such as `decision: "undecided"`, `old_from_new: "shown"`).
- The description should say that adequacy's output changed no outcome in the campaign (REPORT §1.3).

**Nit**
- Retitle as a tool PR. Many JSON fields are empty strings rather than absent or null (`"new_from_old": ""`), which
  makes them noisy for agents to parse.
