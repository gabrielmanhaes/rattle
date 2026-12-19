# PR package

## Title (recommended)
tools/follows: check that a rewritten crate keeps its old contracts

## Alternative titles
1. Let an implementation be replaced: prove the old contracts follow from the new
2. tools/follows: compare crates by what their callers can rely on

## Description (first person, ~230 words)

I've been testing an idea: when writing an implementation costs almost nothing, the contract becomes the part of a
program that lasts, and implementations become replaceable. Rattle nearly supports this already, because callers only
ever see contracts. What's missing is a check that a rewrite kept them.

This adds `tools/follows`. Given two versions of a crate, as packages or git revisions, it answers two questions with
ordinary Bazel builds. First, do the old headers mean the same in the new crate? It swaps them in, and requires every
file that dependents read (interface, layouts, contracts) to be byte-identical to the old crate's. Second, does the new
code keep them? It writes each old header beside the new function, calling it, and lets the compiler prove the call.
The tool itself proves nothing and adds no trusted rules.

An agent rewrote the search demo from its specs (linear scans became binary searches): every contract follows. A
second agent's rewrite made `find` require a sorted slice: flagged. Adding one byte to `deflate`'s required room still
proves, as do zlib's callers; `follows` flags it.

Three adversarial rounds broke my first two versions 33 times, by comparing source text; each attack is now a
regression test, and all fail closed. Limits: the comparison is byte-exact (a renamed parameter, or different crates
below, gives UNKNOWN), and agent reviewers in my experiments caught every break from the diff alone, so this is a CI
gate rather than a review aid.

`tools/follows/tests/cases.sh`, `tests/attacks.sh`; demo: `research/demos/flagship.sh` (not in this PR).

## Persona reviews
(below, after the reviews are run)
