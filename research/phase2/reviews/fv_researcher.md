# Review of PR #1 (fork): formal verification researcher

Verdict: **revise.** The Q1–Q6 machinery is sound as described, and the PR is careful about "not shown" vs "false".
But REQUIRED, the classification most likely to be read as a guarantee, can be reported "(proved)" for a requirement
that the contract does not imply. I reproduced this on a three-function crate. Also, the report's novelty sentence
contradicts the project's own prior-art note, and the fresh held-out corpus (§3.1) is an empty placeholder.

## Reproduced false assurance (blocker)

The crate was scratch, under gitignored `build/`, and I deleted it afterwards. The API is `f(x: u32) -> u32 requires
{ x ≤ 3 } ensures { result ≤ 1 }`. The requirements crate holds three public functions. Each `ensures { result ≡ 0 }`:

- `honest`: body `x::f(x)`;
- `unrelated`: body `let _y = x::f(x); 0`;
- `vacuous`: `requires { x ≤ 3 } requires { x > 3 }`, body `x::f(x)`.

`FOLLOWS_RUN=review-fv-vac tools/follows/adequacy.sh --requirements //build/follows/fvcrates/reqs:reqs //build/follows/fvcrates/crate:x`
printed:

```
  honest: NOT REQUIRED: a verified implementation breaks it: at (0) it returns 1 (proved)
  unrelated: REQUIRED by the contracts that it calls (proved)
  vacuous: REQUIRED by the contracts that it calls (proved)
```

`honest` and `unrelated` have the same `ensures`, and the tool calls one REQUIRED and the other NOT REQUIRED.
`vacuous` has no admissible input, yet it is called REQUIRED rather than VACUOUS. Cause:
`adequacy.sh:241-242` returns REQUIRED as soon as `requirements_rounds` (`lib.sh:401-446`) sees the function in the
theorem. The VACUOUS (`nocall`) probe and the `only_call` "is it about the API" check (`adequacy.rt:536-575`,
`adequacy.sh:189-200`) run only for requirements that are *not shown*. `#[partial]` requirements with `loop {}`
bodies probably take the same path: nothing checks the requirement's mark (not run; [INFERENCE] from the code). These
claims are therefore false as written:

- `ADEQUACY_MODEL.md` §4: "Its build is ordinary Rattle: it proves exactly when the API's contracts imply it".
- `tools/follows/README.md:81-82`: the same sentence. Line 88: "REQUIRED | The contracts imply it".
- REPORT §1.1 and §2.1: "without false assurances" and "Nothing is reported as proved unless a passing build proved
  it". The build did pass. What it proved is not what the label says.
- `follows --behavior` LOST detection inherits this. A vacuous requirement is "implied by both" forever. The
  transitivity argument in model §4 ("every REQUIRED requirement still holds of it") is sound only for requirements
  that are non-vacuous, total and about the API.

The rule should be stated once and enforced: REQUIRED only if (a) the `nocall` probe fails *and* some input is shown to
be admitted (the `admits` machinery already exists), (b) the body is `only_call` of the API, as for claims, and
(c) the requirement is `#[total]` or `#[never_panics]` and ends. Otherwise report VACUOUS or NOT ABOUT THE API. Add the
three functions above as a `tests/adequacy/*.case`.

## The ten questions

1. **Title.** Yes, but for the second half ("finding gaps in their specifications"). "Disposable implementations" is
   a thesis that the report's own data rejects (REPORT §1.4, H4 "Not supported"). From the title I expect a
   spec-adequacy tool, which is what is actually here.
2. **30 seconds.** Yes. The fourth paragraph of the description plus the flagship lines 96-105 ("at ([0, 0, 0], 0):
   this one gives Some(0); another gives Some(1)") get the point across quickly. The ten-row model table (Q1–Q9) is
   not 30-second material, but it is not meant to be.
3. **Demonstration.** Yes. I reran `adequacy.sh //tools/follows/demo/linear:search`
   (FOLLOWS_RUN=review-fvlin, 100 s, exit 0) and got the same three alternatives for `find` that the recording shows.
   A verified, executed point-update witness is the right kind of evidence (DafnyCert's "weak certificate" is the
   same artifact). It is about as convincing as a demo can be. It is also a one-quantifier, three-item example.
4. **Scope.** Too wide for one PR. It ships a proof-preservation checker (`follows.sh`, Phase I) and an adequacy
   analyser with requirements, `accepted` and `--behavior`. The two have different trust stories: follows is a
   reduction to compiler proofs, while adequacy is partly heuristic search plus a classification layer. Split them.
5. **Reviewable.** The 725-line `adequacy.rt`, 409-line `adequacy.sh` and 446-line `lib.sh` are reviewable. The 60
   attack `.case` files (≈8k of the 13,248 lines) are fixtures. The soundness-critical logic, though, lives in awk
   one-liners over tab-separated tables (`adequacy.sh:200-215`, `249`, `253-261`). The bug above sits exactly in
   that glue, not in the compiler. That is the part a verification reviewer most needs to read, and the hardest to
   read.
6. **Overstated claims.**
   - REQUIRED "exactly when the contracts imply it": false; see above.
   - REPORT §2.1: "none produce *verified* alternative implementations of a Rust contract and run them". The scoping
     to "Rust" carries all of the novelty. `ADEQUACY_PRIOR_ART.md` §2 says, for Q5, "Same artifact as DafnyCert's
     (verified, run, differs at x0)", and Fonseca et al. generated verifying patches automatically. Q1/Q2 are smoke
     tests ("Nothing new"). Q3 is the published JML double-call harness. Q7–Q9 descend from RAT/RATSY. The defensible
     novelty claim is narrower: requirements as an ordinary dependent crate, kept in git and re-checked across
     replacements via follows, plus an `accepted` record of intended freedom. PA-A found no tool doing the latter.
     Say that.
   - REPORT §1.1 "without false assurances": this rests on corpus v2, which the report itself says is not held out.
     §3.1 "Fresh corpus" reads "(Filled in from `corpus/v3/`.)", and `research/phase2/corpus/v3` does not exist
     locally or on `origin/research/semantic-review` (`git ls-tree -d origin/research/semantic-review
     research/phase2/corpus/v3` prints nothing). The headline has no held-out support.
   - The model's §1 title for `Impl(f)`, "the set of programs a caller cannot tell apart *by proof*", needs "and
     with f's mark". Q5 also builds `f__other_ID` next to `f` and delegates to `f`, not "in place of f's body". The
     two are the same for non-recursive `f` only; say so.
7. **What would stop me adopting it.** First, the REQUIRED unsoundness: a requirements tool whose positive verdict
   can be vacuous is worse than none. Second, the trusted base is undocumented. "Proved" here means: the Bazel
   build passed, the name was grepped in a `.theorem` file, and awk joined the tables correctly. That is acceptable
   only if it is written down and the classification is a small checked function, not shell. Third, inputs are
   limited to ≤3 items, values 0–3 and simple types. On `lower_bound`, the tool reports "not shown to be fixed"
   (my run) although `AllBelow ∧ NoneBelow ∧ result ≤ length` determines the result uniquely. It is honest, but it
   shows that the Q3 tactic gives up on ordinary determinate contracts.
8. **Natural part of Rattle.** Requirements should be a compiler-recognised attribute, e.g. `#[requirement(of =
   search::find)]`. The compiler would then check non-vacuity, totality and "calls the API" itself, instead of
   `only_call`'s whitespace-stripped string match (`adequacy.rt:536-543`). `accepted` should be per-clause, not
   per-function. A compiler-emitted public-interface artifact would replace the byte comparison (REPORT §10
   already says this).
9. **What to remove.** The economics and campaign framing (it belongs in the research branch, not the tool PR). The
   heuristic "NOT SHOWN: it tells apart two verified implementations" wording, or demote it: it is "NOT SHOWN" plus
   a hint, and its "(proved)" tags inside a NOT SHOWN line invite misreading. The demo's `accepted::lower_bound`
   docstring "Any position of the key will do": `lower_bound`'s contract admits exactly one result. The docstring
   models `accepted` wrongly in the flagship example.
10. **Open technical concerns.**
    - REQUIRED soundness (above), and LOST detection in `--behavior`, which builds on it.
    - Q8 `breaks` claims are `#[partial]` with `requires` fixing the arguments. They are sound only because the
      `admits` row is checked (`adequacy.sh:248-249`). That dependency is load-bearing and has no regression case
      of its own; `requirement_prohibited` and `unproved` don't isolate it.
    - Nested-quantifier requirements almost never reach NOT REQUIRED (model §4). That is the common case
      (`first_match`), so the strongest verdict is usually unavailable. Supplying the witness (`i = 1, j = 0` from
      the run) as explicit `prove!` steps would close it.
    - `&mut` results are never pinned (Q3) and only three output mutations are tried. This is how dedup's order
      freedom was missed in the campaign (REPORT §5).
    - The sentence on soundness of the trusted base: is the `.theorem` grep (`lib.sh:426`) robust to a name that is
      a prefix of another (`first` vs `first_match`)? `grep -F` on `antt_of` names suggests not. [INFERENCE, not
      tested.]

## False-assurance audit of report lines

- `REQUIRED by the contracts that it calls (proved)`: false for vacuous or non-API requirements (reproduced).
- `implied by both crates' contracts (proved)` (flagship.txt:60, follows `--behavior`): the same mechanism, so the
  same exposure.
- flagship.txt:19, "Every old contract follows from the new one, as far as the restated clauses say": properly hedged.
- flagship.txt:80, "Other verified implementations: none of the 70 tried proved" for `lower_bound`: accurate, and
  paired with the "may still be open" footer. Fine.
- REPORT §1.1, "without false assurances": unsupported (no held-out corpus; reproduced counterexample).

## Description accuracy

- The links resolve: `origin/research/semantic-review` (f62ff1c) contains `demos/recording/flagship.{txt,gif}`,
  `phase2/REPORT.md` (§10 at line 218) and `phase2/experiment/`.
- The numbers match their sources. 3/3 backward scans: `SIGNATURE_RESULTS.md:19-21,33`. ~5x: 562/113 and 663/127
  (REPORT §5). About twice the defects: 9 and 8 vs 5 and 4.
- I did not rerun the 26/26, 60/60 and 7/7 test claims. They would not catch this bug anyway, because no case
  covers a vacuous or non-calling requirement.
- REPORT §3.1 is a placeholder pointing at a directory that does not exist.

## Findings

| Severity | Finding | Action |
|---|---|---|
| blocker | REQUIRED is reported "(proved)" for vacuous requirements and for requirements that don't use the API (reproduced above; `adequacy.sh:241-242`) | Gate REQUIRED on `nocall` failing plus one `admits`, on `only_call`, and on a total/never-panics mark; add a regression case; fix model §4 and README:81-88 |
| major | No held-out evidence for "no false assurances"; §3.1 is a placeholder and `corpus/v3` is absent | Run and publish v3, or drop the claim from §1.1 |
| major | Novelty sentence (REPORT §2.1) contradicts `ADEQUACY_PRIOR_ART.md` (Q5 = DafnyCert's weak certificate; Fonseca's verifying patches) | Restate the novelty as the requirements crate + `accepted` + preservation across replacements |
| major | Soundness-critical classification is in awk over TSV, with no stated trusted base | Move the classification into `adequacy.rt` and document what "proved" relies on (build pass, theorem membership, table joins) |
| major | `follows` and `adequacy` in one 13k-line PR | Split into two PRs |
| minor | `breaks` soundness relies on the `admits` join; untested in isolation | Add a case where the requirement's `requires` excludes x0 |
| minor | Q3 fails on determinate contracts (`lower_bound`) | Document it, or add a uniqueness lemma pattern; don't let users read "not shown to be fixed" as open |
| minor | Model §1: `Impl(f)` ignores the mark, and "in place" ≠ "next to and delegating" for recursive `f` | Amend the definition |
| nit | Demo `accepted::lower_bound` docstring describes a freedom that the contract doesn't have | Pick a genuinely open function, or fix the docstring |
| nit | "(proved)" fragments inside NOT SHOWN lines | Put the proved sub-facts on separate lines, or tag them as "facts" |
