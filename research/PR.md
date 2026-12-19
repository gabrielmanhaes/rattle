# PR package

## Title (recommended)
tools/follows: check that a rewritten crate keeps its old contracts

## Alternative titles
1. Let an implementation be replaced: prove the old contracts follow from the new
2. tools/follows: compare crates by what their callers can rely on

## Description

I've been testing an idea: when writing an implementation costs almost nothing, the contract is the part of a program
that lasts, and implementations become replaceable. Rattle's proofs already see only contracts. What's missing is a check that a rewrite kept them.

This adds `tools/follows`. Given two versions of a crate, it asks two questions with
ordinary Bazel builds. Do the old headers mean the same in the new crate? It swaps them in and requires the interface,
layouts and contracts that dependents' compile and proof steps read to be byte-identical to the old crate's. Do the old
contracts follow from the new? It writes each old header beside the new function, calling it, and the compiler proves
the call. The script and one small Bazel rule decide the exit status.

An agent rewrote the search demo from its specs: every contract follows. A one-term weakening of `deflate`'s
`requires` passes zlib's build; `follows` flags it. A passing result doesn't mean that callers' hand-written proofs
still check, and it covers direct calls only.

Adversarial review found 39 ways past earlier versions: comparing source text, copying files, and missing assumptions
below the crate. All are fixed, and all but one are regression tests; a fourth round wasn't run. The comparison is
byte-exact, so a renamed parameter, a new public function or different crates below give UNKNOWN. Agent reviewers in
my experiments caught every break from the diff, so I'd treat this as a CI gate for replacements, not as a
review aid.

## Persona reviews
Full text: notes/pr-persona-reviews.md (four personas, run on claude-fable-5-2).

| Persona | Verdict | Strongest objection | Addressed |
|---|---|---|---|
| Rattle maintainer | not in-tree; fine on the fork | exit status decided by bash reading Bazel and compiler text | rule allowlist tightened; stated in the description; recommend a compiler step instead (EXECUTIVE_SUMMARY) |
| Formal-methods researcher | merge with changes | three informal steps, not two (W is never built) | ASSURANCE_MODEL now lists three |
| Skeptical staff engineer | experimental only | exit 1 is the normal answer to ordinary work; names only the file | stated as a limit; not fixed (needs a decoder) |
| Agent-workflow practitioner | merge with changes | never run inside an agent's loop | stated in LIMITATIONS; not done |

Description fixes from the review: "every file that dependents read" → the five that compile and proof steps read;
"adds no trusted rules" → the script and a Bazel rule decide the exit; "6 times in how it copied files" → 39 findings
by class; dropped "linear scans became binary searches" (one function stayed linear) and the `find` example (the
agent was given that spec); added Z5 and direct calls to the limits.
