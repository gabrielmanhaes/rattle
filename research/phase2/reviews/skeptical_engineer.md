# Review: PR #1 (gabrielmanhaes/rattle), as a skeptical senior engineer

Verdict: **revise**. The tools work as demonstrated, and the honest negative results in the report are the best part. But the PR asks me to accept about 13k lines on the strength of one constructed demo. The report it links has an unfilled section. And the description leads with the tool's win while the campaign shows the tool changed no outcome.

## What I ran
- `gh pr view 1 --repo gabrielmanhaes/rattle`; `git diff --stat main follows` (117 files, +13,248, two commits).
- `FOLLOWS_RUN=review-skeptic tools/follows/adequacy.sh //tools/follows/demo/linear:search` from `rattle/` (77 s). The output matches `flagship.txt:73-100` line for line: `find` is OPEN with `[0,0,0]: Some(0)` vs `Some(1)`.
- `git rev-parse follows origin/follows` gives `306b1dd8` for both. The `research/semantic-review` branch also matches its origin (`f62ff1cf`).
- Counted fixtures on `follows`: 60 `tests/attacks/*.case` and 7 `tests/adequacy/*.case`, which match "60/60" and "7/7". I did not rerun the three suites.

## The ten questions
1. **Would the title make me open it?** Yes, but as an essay, not a patch. "What if implementations were disposable?" is a thesis that the report's own data mostly refutes (REPORT.md:33-40: C was never cheaper, and it cost about 5x). A title such as "tools/follows: check a rewrite keeps contracts; show what a contract leaves open" tells me what I would merge.
2. **Is it understandable in 30 seconds?** Mostly. Paragraph 3 of the description names both scripts and what they do. Paragraphs 1-2 are motivation I have to get through first.
3. **Does the demo justify further investigation?** Yes, narrowly. Act 3 (`flagship.txt:38-109`) shows a real class of bug: a verified backward scan that returns the last match, which I reproduced. Caveat: the demo crates are hand-placed fixtures. `demo/recent/src/lib.rt` is a 10-line backward loop, so the demo shows the mechanism, not that it finds anything in code nobody seeded. The report's campaign is the real-world test, and there the tool "did not change an outcome" (REPORT.md:37, 145-146).
4. **Is it appropriately scoped?** No. Two tools, six demo crates, 60 attack fixtures and a requirements-crate convention land in one PR. `follows.sh` alone, plus `--behavior`, would be a coherent first step. `adequacy.sh` and requirements crates could be a second.
5. **Is it reasonably reviewable?** Not as one unit. Of the 13,248 lines, about 8.4k are attack fixtures (each `round2_*`/`round3_*` case is 217-278 lines of whole crates). The logic sits in about 1.3k lines of bash (`follows.sh` 415, `adequacy.sh` 409, `lib.sh` 446) and 1.8k lines of Rattle (`src/*.rt`). The fixtures are reviewable in bulk; the bash, which does the trust-critical orchestration, is not easy to audit.
6. **Which claims are overstated?**
   - The description's "`adequacy.sh` shows that freedom beforehand" is true of S1. But it sits beside an omission: in the 300-session campaign the tool's output changed no outcome (REPORT.md:37, 145). The description should say so.
   - REPORT.md:22-24 says "a fresh corpus is in §3". §3.1 (REPORT.md:94-96) is the placeholder "(Filled in from `corpus/v3/`.)", and `corpus/v3/` exists neither locally nor on `origin/research/semantic-review` (`git ls-tree … | grep -c corpus/v3` gives 0). The only held-out evidence for "no false assurances" is therefore missing.
   - "Without false assurances" (REPORT.md:19): v2's 0 FA is measured on the corpus that was used to fix it (the report admits this). That leaves no held-out FA number.
   - "Three of three fresh agents": n=3 with one model, and the prompt "make it fast for recent keys" practically dictates a backward scan. That is evidence that the spec gap is reachable, not that agents tend to exploit spec gaps.
7. **What would stop me adopting it?**
   - The checker of a verified language is itself unproved: `BUILD.bazel` sets `proved = False` ("run it only on trusted input"). It also parses compiler error text, and README "Known limits" says a wording change gives UNKNOWN.
   - `Vec`, private `const`s and crate-level ghost imports give UNKNOWN (README "Known limits"; REPORT §10). Agents "inline to get past it", so the tool pushes code toward worse style.
   - Adequacy only covers integers, bool, int slices and `Option<int>`, inputs of up to three items, and free functions. That excludes almost every real API.
   - Runtime: 77 s for a 3-function demo crate, and one run at a time per work directory.
8. **What would make it feel native to Rattle?** A compiler-produced public-interface artifact instead of byte-comparing Bazel outputs and parsing errors (the report proposes this itself, §10). Making `follows` a Bazel rule or test target rather than a `.sh` wrapper. Proving the generator, or at least having it emit structured output instead of the compiler's text.
9. **What would I remove?** The essay framing and the economics in the description. The `round2/round3` fixtures collapsed to minimal crates: most of each 250-line file is the copied base crate. Act 2 (zlib `+1`) from the demo, since it shows nothing about disposability. Every research link to a report with unfilled sections.
10. **Which technical concerns remain unresolved?**
   - Soundness rests on bash plus text matching of compiler errors, which is unproved.
   - `&mut` results are not pinned (REPORT §10). This is the exact gap behind the campaign's dedup failure.
   - `accepted` waives a function's whole freedom, which caused D's dedup loss (REPORT.md:142-143).
   - There is no satisfiability check of spec skeletons (the parse self-contradiction).
   - "Fixed" detection fails on `lower_bound`, whose result its contract does determine ("not shown to be fixed", my run). That is understated noise in every report.

## False-assurance check
- I found no line that says "proved" where no build proved it. In my run, "fixed by the contract (proved)" for `contains` is correct. `find` is OPEN.
- Borderline: `flagship.txt:19` "Every old contract follows from the new one" for `linear` vs `mixed` is printed without `--behavior`, and `find` there is open (`flagship.txt:96`). A reader can take this as "safe rewrite". The qualifier "as far as the restated clauses say" is easy to miss. Either the follows summary should mention open results, or Act 1 should run `--behavior`.
- `flagship.txt:16`/`48` "the new contract fixes the result: … return results that contracts can't tell apart" is fine, but the wording is hard to read.
- The report's "fresh corpus" row (REPORT.md:86) presents evidence that doesn't exist. This is a false assurance in the report, not the tool.

## Description accuracy
- 5x: C 562/113 = 5.0, D 663/127 = 5.2. OK.
- "About twice the defects": 9 and 8 vs 5 and 4. OK.
- 26/26, 60/60, 7/7: the fixture counts match. Not rerun.
- "Rattle doesn't accept contributions": `README.md:3` on main says "Not maintained and not accepting contributions". OK.
- Branch names and link targets (`flagship.txt`, `flagship.gif`, `REPORT.md`, `experiment/`) exist on `origin/research/semantic-review`. The `#10-limitations` anchor matches the heading `## 10. Limitations`.

## Findings
**Blocker**
- REPORT.md §3.1 is an unfilled placeholder, and `corpus/v3/` doesn't exist, yet §1 and §3 cite it as the held-out test of "no false assurances". Fill it in, or remove the claim and say the FA rate is not held out.

**Major**
- The description omits that the adequacy tool changed no campaign outcome (REPORT.md:37, 145). Put that in paragraph 4.
- Split the PR: (1) `follows.sh` + `--behavior` + its tests; (2) `adequacy.sh` + requirements crates.
- The follows summary "Every old contract follows" should not read as an all-clear when a result is OPEN. Add a line, or default to `--behavior` in the demo.
- The unproved bash/text-parsing trust base needs to be stated in the description, not only in `BUILD.bazel` and README.

**Minor**
- Shrink the `round2_*`/`round3_*` fixtures to minimal diffs over `tests/base`.
- Retitle to describe the tools; keep the thesis for the report.
- The demo crates are hand-written. Say so, or use an actual S1 agent output.
- `lower_bound` reported "not shown to be fixed" adds noise. Tune the fixedness proof, or label it as a tool limitation.

**Nit**
- Paragraph 1 of the description is rhetoric; cut it.
- `flagship.txt` wording such as "results that contracts can't tell apart" and "shown of neither crate's contracts (not-shown, not-shown)" is hard to parse.
