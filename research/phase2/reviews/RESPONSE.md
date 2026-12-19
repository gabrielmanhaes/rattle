# Persona reviews of PR #1: findings and what was done

Five fresh agents (claude-opus-5-5, harness default effort "low") reviewed the PR as published at commit 306b1dd87,
each answering the ten questions of the assignment (§26) with evidence. All five said **revise**. Their files are in
this folder.

| Finding | Who | Severity | Done |
|---|---|---|---|
| REQUIRED reported for a requirement whose body drops the API's result and returns a constant, and for one whose `requires` no input meets (reproduced with a scratch crate) | FV researcher | blocker | **Fixed.** REQUIRED now needs the requirement's body to be just the API call and its `nocall` claim to fail; new verdicts *HOLDS of its own body* and *VACUOUS*; case `tests/adequacy/requirement_body.case`; README and `ADEQUACY_MODEL.md` §4 corrected |
| "proved" decided by a substring search of the theorem file | compiler maintainer | major | **Fixed** for the substring part: names must stand alone (`in_theorem` in `lib.sh`), so `find__restated` no longer matches `x_find__restated`, `find__restated__pins` or a module path ending in it. Reading names from the theorem at all remains; stated in README Known limits |
| Results depend on compiler error wording, private `ProofInfo` fields and Bazel log formats | compiler maintainer | blocker for upstream | **Documented**, not fixable in a script: README Known limits now names all three and the fix (a structured goal report from the compiler). A wording change makes answers *unchecked*/UNKNOWN, never proved |
| Report §3.1 "fresh corpus" was a placeholder; no held-out evidence for "no false assurances" | skeptic, agent developer, FV researcher | blocker | **Done**: 16 new crates by two new authors, scored by two new scorers (report §3.1). They found 5 false assurances, all one defect (the marks line ignored `panics_only_if`/`total_if`); fixed, case `ending_clauses` |
| PR too large; split follows from adequacy | all five | major | **Partly.** Attack fixtures shrank from 8,384 to 4,035 lines (`=== DIR <- base` and `=== PATH patch` in `.case` files; all 60 cases materialize byte-identically to before). Not split: `follows --behavior` and `adequacy.sh` share the generator's `describe`/`inputs`/`cases` subcommands and `lib.sh`'s build rounds, so a split PR would either duplicate them or leave the first PR with dead code |
| Description oversells: doesn't say the tool changed no outcome in the campaign | skeptic, agent developer | major | **Fixed** in the description |
| Demo's `accepted::lower_bound` documents a freedom that the contract doesn't have | PL designer, FV researcher | minor | **Removed** from the demo requirements crate |
| `adequacy.sh` exit status undocumented; `follows.sh` without `--behavior` exits 0 on the demo's bug; concurrent runs need `FOLLOWS_RUN` | agent developer | major | **Documented** in README |
| Novelty overstated (DafnyCert, Fonseca, RAT/RATSY cover the parts) | FV researcher | major | **Fixed** in the report §2.1: the new part is narrower |
| `first_match` reported NOT SHOWN where a verified alternative breaks it | PL designer, FV researcher | minor (understatement) | Not fixed: the `breaks` claim needs a witness `j = 0` that the default tactic doesn't find. Correct-but-weaker, never a false assurance |
| `lower_bound` "not shown to be fixed" though its contract fixes it | FV researcher | minor | Not fixed: the double-call proof needs a uniqueness lemma for sorted boundaries the default tactic lacks |
| Title reads as an essay and promises a thesis the data refutes | skeptic, agent developer, compiler maintainer | nit | Kept: it is the assignment's option for when adequacy is a primary contribution, and it is a question, not a claim; the description states the negative economic result |
| Requirements and accepted freedoms are naming conventions; `accepted` waives a function's whole freedom | PL designer | major (language) | Documented as a language-level gap in the report §10; first-class requirements would be a language feature |
