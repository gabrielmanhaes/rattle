# Executive summary

## The question
If writing an implementation costs almost nothing, does the specification become the artifact that lasts, with
implementations replaceable? For Rattle, where callers only ever see contracts, that needs two capabilities: a
semantic diff of what a change does to the contracts (A), and a check that a replacement keeps the authoritative
contracts (B).

## What was built
`rattle/tools/follows` (≈1,450 lines of Rattle, bash and Starlark, plus 26 labelled cases and 49 adversarial
regression cases).
For an old and a new version of a crate it answers two questions with ordinary Bazel builds:
1. **Do the old headers mean the same in the new crate?** It swaps the old headers into the new crate and requires
   every file that dependents' compile and proof steps read (interface, layouts, contracts; found with `bazel aquery`)
   to be byte-identical to the old crate's. The compiler has resolved every name and value in those files.
2. **Does the new code keep them?** It writes each old header beside the new function, calling it, and lets the
   compiler prove the call. Vacuity and "fixes the result" probes refine the answer.
It reports, per function, *each follows / new is stronger / DOES NOT FOLLOW (with AnTT's values) / NOT SHOWN /
VACUOUS / UNKNOWN / REFUSED*, and exits 0 only when every old contract follows.

## What the evidence says
| Claim | Result |
|---|---|
| Correct on labelled cases | 26/26 (`tests/cases.sh`); expectations changed after runs are commented |
| Catches what the existing build misses | yes: a one-term weakening of `deflate`'s `requires` proves, and so do zlib's callers; `follows` flags it (E2, flagship) |
| Agent replacements checkable from specs alone | yes on a small crate: 3 agent rewrites in 41–102 s; one quietly added a `requires` to `find`, flagged |
| Sound against adversaries | revisions 1–2 (comparing source text) were broken 33 times; revision 3 (comparing compiler output) 6 times, in how it copied and placed files; all fixed; 48 of 49 attack cases are regression tests, and all exit non-zero (3 that aren't attacks exit 0) |
| Helps human review | **not shown**: agent reviewers caught every break from the plain diff (F5 triggered); we ran no human study |
| Coverage of realistic rewrites | partial: zlib's faster codec against its inline-assembly variant: each follows (19 s); against lean-zip's: UNKNOWN, because their crates below differ (the old contracts were still proved over the new code); renamed parameters give UNKNOWN |

## Verdict on the hypothesis
Supported for **replacement** under a fixed contract: specs can be the durable artifact, and a replacement can be
accepted by machine, without reading its code, when its interface doesn't change. **Not supported** as a review aid:
reading the contract diff was not more accurate than reading the code diff for our (agent) reviewers. The main
technical lesson: deciding "does this text mean the same here?" outside the compiler is not robust; comparing the
compiler's own output is.

## Recommendation
1. Present this as a **proposal with evidence** on the fork, not as a merge request: upstream doesn't accept
   contributions, and the tool's last trusted steps (renaming preserves provability; dependents read only those five
   files) belong in the compiler.
2. The upstream-worthy idea is small: a compiler step that prints a crate's resolved interface and contracts in a
   stable text form. That would turn question 1 into a readable diff (and make it less strict: renamed parameters,
   crates below), and make `follows` a thin script.
3. Use `follows` today as a **CI gate for agent-written replacements** behind a fixed contract, where UNKNOWN means
   "a person looks".

## Where things are
Tool and tests: `rattle/tools/follows`. Research: `research/` (SOURCE_INVESTIGATION, PRIOR_ART, DESIGN_DECISIONS,
ASSURANCE_MODEL, EXPERIMENTS, RESULTS, LIMITATIONS, ECONOMICS, notes/). Demo: `research/demos/flagship.sh`, recording
`research/demos/recording/flagship.{cast,gif}`. PR package: `research/PR.md`.
