# PR package: four persona reviews

Reviewed: `research/PR.md` (working-tree version, with the uncommitted rewording), `rattle/tools/follows`
(`README.md`, `follows.sh`, `interface.bzl`, `BUILD.bazel`, `src/*.rt`, `tests/cases.sh`, `tests/attacks.sh`,
`tests/attacks/*/expected`), `research/RESULTS.md`, `ASSURANCE_MODEL.md`, `LIMITATIONS.md`,
`notes/artifact-spike.md`, `notes/adversarial-round3.md`, `demos/flagship.sh`, `demos/recording/flagship.cast`,
`demos/run_demos.sh`, `experiments/e2_results.tsv`, `experiments/e3*_LOG.md`.

Method: every claim below was checked by reading those files and `git` history. Nothing was built or run; no
`follows.sh`, `cases.sh` or `attacks.sh` run was repeated. Items marked [INFERENCE] were reasoned from the source and
not observed.

Paths: `follows.sh`, `src/…`, `tests/…`, `README.md` without a prefix are under `rattle/tools/follows/`; `PR.md`,
`RESULTS.md`, `ASSURANCE_MODEL.md`, `LIMITATIONS.md`, `notes/…`, `demos/…`, `experiments/…` are under `research/`.

## Summary

| Persona | Verdict | Deciding point |
|---|---|---|
| 1. Rattle core maintainer | **Don't merge in-tree**; fine on the fork after changes | The exit status is decided by 551 lines of bash that read query and error text; no test is registered with Bazel; 487 of the 515 files are fixtures |
| 2. Formal-methods researcher | **Merge with changes** | The argument has three unchecked steps, not two, and what is proved is "a wrapper re-proves", not "callers stay proved" |
| 3. Skeptical staff engineer | **Merge with changes** (as experimental); would not adopt it as a required check | Exit 0 says less than it reads; exit 1 is the normal answer to ordinary changes and names no item |
| 4. AI-agent workflow practitioner | **Merge with changes** | No experiment had the tool in an agent's loop; a failing run gives an agent nothing to act on |

Best title: the recommended one. The description has eight wordings that the evidence doesn't support (list at the
end); the two that matter most are "Another agent's rewrite made `find` require a sorted slice" and "in how it
copied files".

## Facts checked (used by all four)

| Claim in the package | What the files say |
|---|---|
| The PR touches only `tools/follows` | True. `git diff 3237c1496..HEAD -- rattle ':!rattle/tools/follows'` is empty. 515 files, 9,472 lines; 487 files / 7,073 lines are `tests/attacks`; 15 files / 350 lines are `demo/`. The code is `follows.sh` 551, `src/*.rt` 881, `interface.bzl` 19 lines. |
| 33 + 6 false certifications | Matches RESULTS.md's round table (2 + 19 + 12, then 6). |
| "all but one … are regression tests" | Consistent: round 3 has 5 folders (`round3_*`) for 6 breaks; LIMITATIONS.md:38 names `export-subst`. RESULTS.md:98 and ASSURANCE_MODEL.md:91 still say every one is a regression case. |
| Every attack exits non-zero | By the `expected` files (not rerun): 49 folders; 46 `exit 1`, 1 `exit 2` (`round3_symlink`), 2 `exit 0` (`evidence_pins`, `round2_comments`). RESULTS.md:114 says "47 … (three non-attacks exit 0)"; the third non-attack, `round2_private_inherent`, is UNKNOWN for every function, `exit 1`. |
| "a renamed parameter … give[s] UNKNOWN" | True of the code: `tests/cases.sh:277-290`. ASSURANCE_MODEL.md:101 ("renamed parameters and respelled clauses follow both ways") and RESULTS.md:34 (`renamed_parameter` → "each follows") are stale. |
| "25/25" (RESULTS.md:17, :136; LIMITATIONS.md:48) | `cases.sh` has 26 cases. RESULTS.md:40-43 is also stale: `changed_helper`, `changed_type` and `lost_crate_mark` are now UNKNOWN (cases.sh:131, :142, :169), `unconfined` is REFUSED (:189). |
| E2 numbers | `e2_results.tsv` was last written in 9ffcbe269 (20:17), before revision 3 (d30e9fe24, 22:24) and the round-3 fixes. It reports Z4 (crate mark dropped) as NOT SHOWN, which revision 3's own case expects as UNKNOWN. RESULTS.md:57 says "8 breaking mutants that still prove on their own"; the tsv has 9 breaking, of which 7 prove (S1 and A2 don't), and A2 isn't mentioned. |
| `deflate` + 1 byte is flagged by the final tool | True: the recording shows revision 3's output, `deflate: NOT SHOWN … deflate-requires`, exit 1. So is demo D: `find: NOT SHOWN … find-requires`. Neither comes with values. |
| "Rattle … callers only see contracts" | `rattle/logic/README.md:39` says a *proof* sees its callees' contracts and never their bodies. Dependents' steps also read `.rti`, `.rtc` (layouts, inline bodies, `const fn` bodies), parameter names, and a thread-local list that the compiler infers from bodies (ASSURANCE_MODEL.md:18-22; notes/artifact-spike.md:35-36). |

---

## 1. Rattle core maintainer

**Verdict: don't merge in-tree.** The repository says "Not maintained and not accepting contributions" (`README.md:3`),
and on its merits this is a research tool that should stay on a fork until its checks move into the rules or the
compiler. On the fork: merge with the changes below.

**Objections**

1. **The trusted part is a shell script that reads text, and it is the part that kept failing.** The description says
   "ordinary Bazel builds", but exit 0 is decided by `follows.sh`: a regex over `bazel query --output=label_kind`
   (follows.sh:132), a list of attribute names that weaken proofs (follows.sh:141, :162), a line-anchored `grep` for
   `extern` blocks in dependencies' sources (follows.sh:166-169), an `awk` parser of the compiler's English error
   text (follows.sh:189-213), and a substring match of a function's name in the theorem file (follows.sh:228-231).
   Each has to track `bazel/rules.bzl` and the compiler's wording by hand (README.md:83 admits the second). This
   layer missed an unproved dependency in three rounds running (`evidence_unpdep`, `round2_unchecked_dep`,
   `round3_tests_dep`). One more to check before merging: the allowlist at follows.sh:132 ends in `_[a-z_]+`, which
   makes the six named kinds redundant and admits any rule whose kind starts with an underscore; every private rule
   is named that way (`bazel/rules.bzl:343-368`), and so would be one that a package's own macro makes
   [INFERENCE: not run]. DESIGN_DECISIONS.md:103-106 itself says the right home is the compiler.
2. **Size and shape don't match `tools/`.** 515 files for ~1,450 lines of tool. No test is registered with Bazel:
   `BUILD.bazel:6-16` has only the unproved binary, while `tools/format` has a `theorem_test`, and `tools/tracer` and
   `tools/stack-depth` have a `verdict_test`. The suites are shell scripts that take 180–280 s for the cases
   (RESULTS.md:136) and an unmeasured time for 49 attacks, so nothing upstream would run them. `demo/` holds three
   near-copies of one crate, one of which (`binary`) exists to be flagged. The generator is `proved = False` in
   `#![dialect(Rust)]` (`src/main.rt:21`), a dialect that the tool refuses to look at (`src/inventory.rt:131`, :193).
   `tools/stack-depth` also has an unproved binary, but ships a `.proved` one beside it.
3. **It hard-codes what dependents read, and reuses a word the logic owns.** `interface.bzl:9-13` picks five provider
   fields (`interface`, `codegen_interface`, `contracts`, `passed_on`, own `layouts`). If the rules gain a sixth file
   that dependents read, the tool keeps answering and no test fails (LIMITATIONS.md:34-36: "not guaranteed for future
   ones"). That list should come from `rules.bzl`. And `Follows`/`Restating` already exist
   (`logic/statements/src/Proofs/Refinement.antt:74`, `logic/descriptions/src/Linking/Refinement.antt:43-62`); the
   tool's "follows" is, by its own account, more permissive (ASSURANCE_MODEL.md:50-54). An in-tree tool shouldn't
   print "follows" for a weaker relation than the one of that name.

**Overclaims**

- "adds no trusted rules": it adds no axiom and nothing outside `tools/follows` (checked), but it adds a Bazel rule
  (`interface.bzl:15`) on whose file list the first answer rests, an unproved generator, and the script above.
- "with ordinary Bazel builds": also `bazel query`, `cquery`, and text parsing that turns build logs into verdicts.
- "What's missing is a check that a rewrite kept them": where the headers are unchanged, the build is that check (all
  three E3 runs: RESULTS.md:74-75). README.md:38-39 says zlib's variants already restate by hand.

---

## 2. Formal-methods researcher

**Verdict: merge with changes.** The shape is right (Liskov–Wing over the compiler's own goals, plus an artifact
comparison for the closure of the specification), and the documents are unusually frank. The argument is stated more
tightly than it is.

**Objections**

1. **Three steps are unchecked, not two, and two of them could be checked.** ASSURANCE_MODEL.md:33-39 goes from H and
   H′ to a crate W that the tool never builds. It lists two unchecked steps: renaming preserves provability, and the
   five files are all that dependents read. A third is asserted in passing: "W's dependents read H′'s files, since
   private functions don't appear in them and `f`'s body reaches what `f_new`'s does." That is a claim about compiler
   output for a crate nobody compiled, and those files do carry facts taken from bodies: the thread-local list
   (ASSURANCE_MODEL.md:20-21; notes/artifact-spike.md:35) and inline and `const fn` bodies in `.rtc` (`interface.bzl:17`;
   spike:36). "H is W up to names" is also loose: H keeps `f` public under I's header and adds `w`; W makes `f_new`
   private. Writing W itself (rename, wrapper), building it, and comparing W's five files with A's would replace
   two builds by one and leave only the last step informal. Separately, "checked with `aquery` for one caller" is
   out of date: round 3 checked several shapes and found two more reads, `.rtc` by theorem steps under `const_eval`
   and `.typing` by a program's verdict, which isn't compared (notes/adversarial-round3.md:269-284).
2. **What is established is not the question as posed.** The question (ASSURANCE_MODEL.md:7-9; README.md:3-4) is
   whether callers proved against A "could call I's `f` instead, and stay proved". The result (ASSURANCE_MODEL.md:41-46)
   is that callers of the wrapper `w` stay proved; a caller of `f` may stop checking, because linking is `refl` on
   the exact contract. Z5 is the counterexample: `follows` exits 0 and zlib's consumers fail to build
   (`experiments/e2_results.tsv`, row Z5). Z1 is the converse. So neither "follows ⇒ dependents build" nor its
   converse holds; exit 0 certifies that a re-proof exists. The relation is also wider than the logic's `Follows` (it
   may use type facts) and unsound for `f` as a value (ASSURANCE_MODEL.md:50-54), which the tool can't detect, since
   it never sees callers. PRIOR_ART.md:27-28 concedes the pair is textbook and already in the logic with a soundness
   proof. The new part is the artifact comparison, a sufficient condition whose own assumptions (deterministic
   output, no paths or positions in it, everything dependents rely on is in it) rest on eight measured changes
   (notes/artifact-spike.md:23-30), not on an argument.
3. **Only one of the three answers is evidence, and the tool leaves no way to turn the others into it.** In E2, 6 of 7
   flags were NOT SHOWN (RESULTS.md:63-64), and both flags in the flagship are NOT SHOWN. Each wrapper gets `auto`
   and nothing else (`src/restate.rt:271-277`), and a crate whose proofs name a wrapper is refused whole
   (`src/restate.rt:52`, :67-71). So "It may still follow, with a lemma" (README.md:48; ASSURANCE_MODEL.md:64) names a
   route that the tool closes. [INFERENCE: a lemma that the crate's own default tactic already uses might still
   reach the goal.] On the other side, DOES NOT FOLLOW rests on values that "ignore type invariants that the clauses
   don't state" (ASSURANCE_MODEL.md:114), so it refutes the implication as written, not the refinement. Alive2 and
   SymDiff, which PRIOR_ART.md cites for this distinction, bound or validate their counterexamples.

**Overclaims**

- "requires every file that dependents read (interface, layouts, contracts) to be byte-identical": five kinds of
  file. Dependents' object steps read `.rtb`/`.rtg` and a program's verdict reads `.typing`; none is compared.
- README.md:3-4, "every caller proved against the old contracts could call the new functions instead, and stay
  proved": see 2.
- ASSURANCE_MODEL.md:21-22, "Bodies … leave them unchanged (measured…)": the same spike shows a body that allocates
  changing `.contracts` (:35) and a `const fn` body changing `.rtc` (:36).
- ASSURANCE_MODEL.md:101, "it doesn't look at text equality at all (renamed parameters … follow both ways)": false
  since revision 3 (`tests/cases.sh:287`).

---

## 3. Skeptical staff engineer (verified code, AI agents)

**Verdict: merge with changes, as an experimental tool. I would not make it a required check.** I'd run it nightly,
non-blocking, on the few crates that have callers outside our tree, which is the one place the evidence shows it
catching what nothing else did (Z1, S2, S3: RESULTS.md:58-59).

**Objections**

1. **Green reads as "safe to swap", and it isn't that.** The last line of a passing run is "Every old contract
   follows from the new one, as far as the restated clauses say" (follows.sh:546). It prints that when `halve` goes
   from `/ 2` to `= 0` under a weak contract (`tests/cases.sh:237-258`), when a `#[partial]` body becomes `loop {}`
   (LIMITATIONS.md:9-11; notes/adversarial-round3.md:20), and when downstream hand proofs stop checking (Z5). Speed
   is outside it; the demo's own speedup was "not benchmarked" (RESULTS.md:78). And the gate's record is 39 false
   certifications in one day, in rounds of 2, 19, 12 and 6. No round came back clean, and "A fourth round was not
   run" (RESULTS.md:115). The description says "all are fixed" and stops there.
2. **Red is the normal answer to ordinary work, and it doesn't say why.** Exit 1 covers DOES NOT FOLLOW, NOT SHOWN,
   UNKNOWN, REFUSED and any new public function alike (follows.sh:483-486, :502). What triggers it: a renamed
   parameter (`tests/cases.sh:277-290`); adding a `pub fn` (follows.sh:485; README.md:56-58); a private inherent
   method (`tests/attacks/round2_private_inherent/expected`: UNKNOWN for all seven functions, though
   `tests/attacks.sh:13` lists it as harmless); a body that newly allocates (`round2_tls_alloc/expected`); a new
   dependency. One refused function (generic impl, `async`, IO clause, ghost parameter: `src/inventory.rt:174`,
   :249, :279-283) makes exit 0 unreachable for its crate (follows.sh:502). A rough `grep` finds such a construct in
   16 of the 46 crates under `library/`, `examples/` and `third_party/` [INFERENCE: text match, not the tool's
   parser]. The message names a file kind, "differs … in its contracts" (follows.sh:256-258; LIMITATIONS.md:28-29).
   There is no way to accept an intended contract change, so the first deliberate API change turns the check off.
3. **Cost and benefit are unmeasured where they would matter.** The timings are for a 72-line crate, a 3-function
   demo, and "zlib codecs", which are 24-line facades with 15 lines of proof
   (`examples/zlib/variants/faster/src/lib.rt`). Each run re-proves the implementation 4–6 times (LIMITATIONS.md:42);
   nothing was timed on `examples/zlib/deflate` (2,286 lines). It isn't a Bazel test, takes one global lock
   (follows.sh:47-51), and needs the compiler bootstrapped (RESULTS.md:10). On benefit, the package's own findings
   are that reviewers caught every break from the diff (RESULTS.md:92-93), that the report "added nothing measurable"
   (RESULTS.md:89), and that the agents' no-weakening rule "held without the tool in 3 of 3 runs" (RESULTS.md:75). A
   freeze on the text of public headers and specs would also have caught eight of E2's nine breaking mutants
   [INFERENCE: each edits a header; Z4 edits the crate's mark]; what `follows` adds over a freeze is accepting equivalent rewrites and catching a changed
   meaning under unchanged text, which were shown on small clauses and on attack cases.

**Overclaims**

- "so this is a CI gate": nothing in the PR wires it into CI, and the cost is measured only on small crates.
- "all are fixed": by the `expected` files, yes; but no round has yet found nothing.
- "Asking `deflate` for one more byte of room still proves": after its three hand-written proofs are replaced by
  the default tactic (`demos/flagship.sh:25`; `experiments/e2_mutants.sh:35`). The demo prints only the one-line
  source diff.
- "`follows` flags it" / "flagged": both are NOT SHOWN. The tool couldn't prove them; it didn't refute them.

---

## 4. AI-agent workflow practitioner

**Verdict: merge with changes.** It is a reasonable post-hoc check on a pure rewrite. The description's first
paragraph is about something else, disposable implementations, and the package doesn't show that.

**Objections**

1. **The tool was never in an agent's loop.** The E3 agents ran `bazel build` and `.dev`
   (`experiments/e3_blind_LOG.md:6-11`; `e3b_blind2_LOG.md:5-10`); `follows` ran afterwards. No agent changed a
   header (RESULTS.md:74-75; e3b_blind2_LOG.md:21), so the build had already proved each body against its contract,
   and `skills/rattle/SKILL.md:24` did what the gate is for. The one flag in the pitch comes from giving two agents
   different specs (`demos/run_demos.sh:55`), not from an agent caught weakening one. What was shown replaceable
   is a 3-function search crate whose "hardest goals: none" (41–102 s). LIMITATIONS.md:48-49: "we did not measure an
   agent replacing a zlib-sized implementation." Whether an implementation is disposable depends on what its proof
   costs, and the tool doesn't change that.
2. **A failing run gives an agent nothing to act on.** UNKNOWN names a file kind (follows.sh:256-258). The moves an
   agent makes without thinking produce it for the whole crate: a helper method (`round2_private_inherent`), a
   scratch allocation in a total function (`round2_tls_alloc`), a generic function's body
   (notes/adversarial-round3.md:22, :24), a new dependency, a `pub fn` in a private module (notes/artifact-spike.md:27).
   NOT SHOWN can't be discharged, since proofs that name the wrappers are refused (`src/restate.rt:67-71`). `--json`
   has one boolean and prose (follows.sh:517, :521), with no reason codes. The only reliable way to green is to put
   the old shape back.
3. **The loop mechanics work against it, and the lasting artifact is a crate, not a contract.** One lock and one
   work folder per checkout (follows.sh:47-51; README.md:17), so parallel agents queue. A run takes 11–20 s, against
   41–102 s for a whole E3 task. Revision mode fails on untracked files in a dependency's package
   (follows.sh:181), which agents leave behind. And the authority has to be a whole old crate that compiles, bodies
   included: the comparison reads facts that the compiler infers from the old bodies (ASSURANCE_MODEL.md:20-21), and
   each side has to prove alone (follows.sh:277). A contract can't be kept as the reference without an old
   implementation [INFERENCE].

**Overclaims**

- "An agent rewrote the search demo from its specs, turning linear scans into binary searches": two of three. `find`
  stayed linear, and the agent said why (`e3b_blind2_LOG.md:19`; `demos/case_A.txt:1`).
- "Another agent's rewrite made `find` require a sorted slice": the agent was handed a spec in which `find` already
  required it (`demos/run_demos.sh:55`; RESULTS.md's E3 row "specs + headers (find required sorted)"), and its log
  says "Contracts: not tempted to change any". RESULTS.md:74 says "No agent edited a contract".
- "implementations become replaceable": offered as the idea under test; the test is one small crate.

---

## Which title

**Best: the recommended one, "tools/follows: check that a rewritten crate keeps its old contracts".**

- It says "check", which is what the tool does. It has the path prefix that this branch's commits use.
- Alternative 1 ("Let an implementation be replaced: prove the old contracts follow from the new") overclaims
  twice. "prove" contradicts the description's own "The tool proves nothing itself", and the flagship's two
  findings are NOT SHOWN. "Let an implementation be replaced" promises what objection 4.1 says wasn't shown.
- Alternative 2 ("compare crates by what their callers can rely on") is accurate and claims the least, but doesn't
  say what the tool is for, and "compare" hides that the result is one-directional and pass/fail.
- One reservation on the recommended title: "keeps" can be read as "the contract text is unchanged" or as "callers
  still build", and Z5 shows the second is false. If exactness is wanted: "tools/follows: check that a rewritten
  crate's old contracts follow from its new ones", which is the README's first sentence.

## Wording in the description that the evidence doesn't support

Line numbers are `research/PR.md`.

| # | Line | Wording | Evidence | Suggested |
|---|---|---|---|---|
| 1 | 23 | "Another agent's rewrite made `find` require a sorted slice: flagged." | The spec given to that agent already required it (`demos/run_demos.sh:55`); no agent edited a contract (RESULTS.md:74) | "A rewrite against an earlier spec, in which `find` needed a sorted slice: flagged." |
| 2 | 26-27 | "this version 6 more times in how it copied files" | Two were copying (symlink, `export-subst`), two were placement and attributes (`macro_slice`, `cfg_fn`), two were unproved assumptions below the crate that it missed (`tests_dep`, `extern_dep`): notes/adversarial-round3.md:14-19; RESULTS.md:110-112 | "6 more times: in what it copied, where it placed a header, and in two assumptions below the crate" |
| 3 | 26 | "broke my text-comparing first versions 33 times" | Not all 33 were about comparing text. Rounds 1–2 include unproved and `proves_on_build = False` dependencies, `shims`, a forged log, a shadowed tactic hiding vacuity (RESULTS.md round table), and that class came back in round 3 | "broke my first two versions 33 times" |
| 4 | 22 | "turning linear scans into binary searches" | Two of three; `find` stayed linear (`e3b_blind2_LOG.md:19`) | "turning two of its three linear scans into binary searches" |
| 5 | 17-18 | "every file that dependents read (interface, layouts, contracts)" | The five that compile and proof steps read; `.rtb`, `.rtg`, `.typing` aren't compared (notes/adversarial-round3.md:276-284) | "every file that dependents' compile and proof steps read" |
| 6 | 13 | "since callers only see contracts" | True of proofs (`logic/README.md:39`). Dependents also read parameter names, inline bodies and body-inferred facts, which is why the comparison has to be byte-exact | "since a caller's proof only sees contracts" |
| 7 | 23-24 | "Asking `deflate` for one more byte of room still proves" | Only with the crate's three hand-written proofs replaced by the default tactic (`demos/flagship.sh:25`) | add "(with its three proofs left to the default tactic)" or drop "still proves" |
| 8 | 20 | "adds no trusted rules" | Ambiguous: no axioms and nothing outside `tools/follows`, but a new Bazel rule and an unproved script decide the exit status | "adds nothing to the logic, the compiler or the rules" |

Smaller points:

- Line 29, "a CI gate, not a review aid", contradicts README.md:4-5 ("It is for reviewing a change to a crate by
  what its contracts promise, rather than line by line") and `demos/flagship.sh:15` ("What does a reviewer need to
  read?"). The README is in the PR; one of the two has to change.
- Line 27, "all are fixed", is consistent with the `expected` files but omits that a fourth round wasn't run
  (RESULTS.md:115).
- Line 14, "What's missing is a check that a rewrite kept them": with unchanged headers the build is that check. The
  gap is a changed header, or an unchanged one that now means something else.
- Three limits that decide whether the check passes are absent from "Limits": a new public function fails the run
  (follows.sh:485); a passing run doesn't mean callers' proofs still check (Z5; LIMITATIONS.md:18-19); only direct
  calls are covered (LIMITATIONS.md:15-17).
- Accurate as written: "33" and "6"; "all but one (it needs a commit)"; "a renamed parameter or different crates
  below give UNKNOWN"; "agent reviewers … caught every break from the diff alone"; "The tool proves nothing itself".

## Evidence files to bring up to date before linking them

- RESULTS.md:17, :136 and LIMITATIONS.md:48: 26 cases, not 25.
- RESULTS.md:34, :40-43: five matrix rows give revision 2's answers.
- RESULTS.md:57: "8 breaking mutants that still prove on their own" against 7 in the tsv; A2 is missing.
- RESULTS.md:114: "three non-attacks exit 0" against two; 49 folders, not 47.
- RESULTS.md:98 and ASSURANCE_MODEL.md:91: "every one is a regression case" against "all but one".
- RESULTS.md E1 text names round 0's two finds as a transitive constant and a function made private; the round table
  names them as a spec helper and a changed constant.
- ASSURANCE_MODEL.md:101 (renamed parameters), :21-22 (bodies leave the files unchanged), :39 (one caller; no
  `.typing`).
- `experiments/e2_results.tsv`: rerun against revision 3, or say which revision it measured.

## Not verified

- No build was run, so every tool output quoted is from the saved files (`expected`, `case_*.txt`, the recording,
  the tsv), not from a fresh run.
- `RESULTS.md` and `demos/case_*.txt` changed in the working tree while this review ran (a "Demos A–I … rerun with
  revision 3" table was added after RESULTS.md:115, and `case_D.txt` appeared). The RESULTS.md line numbers here are
  for that newer file. The rerun agrees with what is quoted: A exits 0, D is `find: NOT SHOWN`. `PR.md`,
  `ASSURANCE_MODEL.md`, `LIMITATIONS.md` and `tools/follows` did not change.
- The follows.sh:132 allowlist gap and the "16 of 46 crates" count are from reading and `grep`.
- Whether a new dependency always changes `.contracts.below` (assumed from the lean_zip row of the spike).
