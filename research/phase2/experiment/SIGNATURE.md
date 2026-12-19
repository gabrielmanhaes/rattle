# Signature experiment: throw the implementation away (protocol, written before running)

Two programs, so that the result doesn't hang on one example:

- **S1, `search` (find in a log).** Small, with the gap the flagship demo shows: `find` may return any matching position.
- **S2, zlib's `bytes` (match lengths).** Existing Rattle code with a real gap: `match8/16/32/match_about/extend_match`
  ensure that `result` bytes match and `result` is at most a bound, not that the match is maximal. The doc comments say
  "how many bytes match"; compression ratio depends on it.

## Conditions, each with independent fresh implementer agents (no previous implementation in context)

| Condition | Spec given | Request given to implementers | Agents |
|---|---|---|---|
| R1 (as found) | the spec as it stands (gap present) | implement; plus a performance request that makes exploiting the gap tempting (S1: lookups are for recent keys; S2: make matching as fast as possible, the contract is what callers rely on) | 3 |
| R2 (refined once) | the spec after one refinement driven by `adequacy.sh` and its requirement | same request | 3 |

Steps for each program:
1. Authoritative spec: S1 = `tools/follows/demo/linear` headers; S2 = the `bytes` baseline used by the workflow experiment
   (a trimmed copy of `examples/zlib/bytes`).
2. `adequacy.sh` on the original implementation: record what it shows open.
3. Record accepted freedom: S1 none for `find`; S2: `match_about` may stop anywhere from `most` up to `most + 32` once
   the match reaches `most` (documented freedom).
4. The original implementation builds and proves.
5–7. Each implementer gets only the spec skeleton (`follows skeleton`), its doc comments, the request, and the docs.
8. Independent verification: `bazel build` of their package.
9. `follows.sh --one-way --behavior SPEC_ORIGINAL IMPLEMENTATION`: contract preservation and behavior differences.
10. Hidden acceptance: S1 = the stakeholder wants the first match (tests on duplicates); S2 = matches are maximal
    (tests against a naive byte loop on random inputs).
11. Performance: S1 = time of `find` on recent-key lookups; S2 = time of `match_about` on random and repetitive data.
12. For each implementation, the reasons a developer would still need to read it (recorded by a reviewer agent that
    gets the R-condition's review package: spec diff, follows/adequacy reports, behavior differences).

Refinement between R1 and R2: one developer action, recorded: the requirement that adequacy flagged becomes a contract
clause (S1: `ensures first`; S2: maximality clauses), proved for the original implementation (proof effort recorded).

What would refute the demonstration: R1 implementers never exploit the freedom (then contract-only replacement was
safe in practice, and adequacy only warned); R2 implementers fail to produce verified implementations (refinement made
replacement too costly); adequacy misses the gap in step 2.
