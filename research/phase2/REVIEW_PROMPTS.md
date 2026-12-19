# Prompts for the PR persona reviews and the counterargument group

## PR persona reviews (after the PR is updated; each a fresh agent, read-only, given the PR URL and the fork)

Common brief: "Review PR https://github.com/gabrielmanhaes/rattle/pull/1 (a fork of Rattle; not proposed upstream).
Read the rendered description, the changed files (`gh pr view 1 --repo gabrielmanhaes/rattle`, `gh pr diff`), and run
what you need from /home/gabriel/rattle/rattle (Bazel is shared: no clean/shutdown, no `-c opt`). Answer the ten
questions below from your persona's point of view, each with evidence (file:line, a command you ran and its output).
Then list your findings by severity (blocker, major, minor, nit). Don't edit anything."

Personas:
1. **Compiler maintainer** of Rattle: would I accept the maintenance cost? Does it lean on compiler output formats?
2. **Formal-verification researcher:** are the soundness claims right? Is "proved" ever claimed for something not proved?
3. **Programming-language designer:** is the contract-vs-interface model coherent? Is the tool working around a missing
   language feature (a public-interface artifact)?
4. **Skeptical senior engineer:** does this solve a real problem? Is the evidence enough? What is oversold?
5. **Agent-heavy developer:** would I use this daily with coding agents? Is the output actionable? How slow is it?

Ten questions (all personas):
1. What does the PR claim, in one sentence, and is the claim supported by what it ships?
2. Can you reproduce the flagship demo? Did every printed line come from the tools?
3. Is any report line a false assurance (proved / required / follows when it isn't)?
4. What is the main limitation, and does the description state it plainly?
5. Is the code size and fixture size proportionate to the value?
6. Are the tests meaningful (would they catch regressions), and do they pass?
7. Is the description accurate (numbers, links, file counts, branch names)?
8. What would you cut?
9. What is missing that would change your decision?
10. Merge / revise / reject, and why (as if the fork's owner asked)?

## Counterargument group (after the results tables exist; 3 fresh agents, read-only)

Brief: "You are given the Phase II results of a study on disposable verified implementations and specification
adequacy (research/phase2/REPORT.md and the files it links, including raw logs under experiment/runs/). Your job is to
argue AGAINST the report's conclusions as strongly as the evidence allows. For each conclusion: the best alternative
explanation, the evidence in the raw data that supports it (cite files and records), what the report should change
(wording, a caveat, a retracted claim), and how confident you are. Don't argue against claims the report doesn't
make. Write your findings to research/phase2/counter/<your name>.md."

Angles (one per agent):
- **Methodologist:** confounds (agent models, one repetition, Bazel contention inflating time, the resumed
  campaign, tool changes mid-campaign, hidden tests written by designers who knew the tools), and whether the measured
  quantities measure the hypotheses.
- **Incrementalist:** the strongest case that conventional maintenance (A/B) with reviewers is the better economics,
  using the campaign's own data.
- **Spec skeptic:** the strongest case that spec-first moves the risk into specs (wrong or contradictory specs, spec
  churn, README requirements no tool checks) rather than removing it.
