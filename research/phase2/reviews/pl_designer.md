# Review of PR #1 (`follows`) — programming-language designer

Reviewed: `gh pr view 1 --repo gabrielmanhaes/rattle`, `git diff main follows` (117 files, +13,248; `follows` =
`origin/follows` = 306b1dd87), `rattle/tools/follows/README.md`, `interface.bzl`, `src/{inventory,restate,adequacy}.rt`,
the demo crates, `research/phase2/REPORT.md`, `research/demos/recording/flagship.txt`. Ran (from `rattle/`, on
`research/semantic-review`):

```
FOLLOWS_RUN=review-pldesigner tools/follows/adequacy.sh --requirements //tools/follows/demo/requirements:reqs //tools/follows/demo/linear:search
```
(123 s; output matches `flagship.txt` line for line; excerpts below.)

My lens: is "a contract is the interface; an implementation is disposable" a coherent model in Rattle as the language
stands, and where is the tool compensating for something the language should own?

## Short answer

The model is coherent at its core — `follows` is behavioural subtyping / refinement checking (old `requires` ⇒ new
`requires`, new `ensures` ⇒ old `ensures`, termination/panic marks preserved), and it delegates every judgement to the
compiler. But three things the tool builds out of text and byte comparisons are really missing language features:

1. **A public-interface artifact.** "What dependents read" is approximated by byte-comparing compiler outputs that also
   carry body-dependent material (`Vec` allocator types, private consts, crate-level `ghost` imports). The tool's own
   README admits the consequence: "Implementations written to pass therefore inline constants and avoid `Vec`"
   (`rattle/tools/follows/README.md`, Known limits, last bullet; REPORT.md §10: "agents inline to get past it. A
   compiler-produced public-interface artifact would fix this"). A tool that reshapes the code it judges is working
   around the language.
2. **First-class refinement between two implementations of one contract.** `follows` re-pastes the old header "word for
   word" beside the new function and then has to prove separately that the pasted text *means* the same thing in the
   new scope (`restate.rt:6-9`). That second check exists only because headers are lexically scoped text, not a
   resolved, nameable object. Rattle already has the right shape elsewhere: trait methods carry the trait's clauses
   and the README notes the tool skips them because "the comparison covers" them. zlib's variants "state their
   contracts over their implementations, by hand" (README, How it works). That is a language feature asking to exist
   (`impl search::Contract for linear` / a contract-only module that implementations are checked against).
3. **Requirements and accepted freedoms.** Requirements are encoded as wrapper functions in an ordinary crate whose
   `ensures` restates a property (`demo/requirements/src/lib.rt:13-25`); accepted freedoms are a module named, by
   convention, `accepted`, whose function names must coincide with API names (`adequacy.rt:555-565` special-cases the
   string `"accepted"`). This is an encoding of "contract ⊨ P" and "I waive determinism of f" via naming. It works, but
   it is stringly-typed, all-or-nothing per function (REPORT §10: "`accepted` waives every freedom of a function at
   once"), and invisible to the compiler.

So: the tool is a useful *probe* of what the language lacks. As a permanent addition it would be better replaced by
(a) a compiler-emitted contract interface, (b) a refinement relation the compiler checks, (c) requirement/lemma
declarations over a crate's contracts. Verdict: **revise** (as a proposal: good; as a tool to adopt: not yet).

## The ten questions

**1. Would the title make me open this PR?** Yes, but for the wrong reason. "What if implementations were disposable?"
is a manifesto question; the PR adds two shell scripts. A PL designer opens it to argue with the thesis, then finds the
REPORT concludes the thesis "did not survive in this data" (REPORT.md:40, §1.4; disposable cost ~5x, §1.3). The title
promises the conclusion the research refutes. Evidence: title from `gh pr view`; REPORT.md:33-42.

**2. Understandable in 30 seconds?** The second and fourth paragraphs are: "`follows.sh OLD NEW` has the compiler prove
each old contract from the new one … `adequacy.sh CRATE` writes other implementations of each contract". What is *not*
understandable in 30 s is the semantic relation: "follows" is refinement/behavioural subtyping, and the description never
uses a term a language person would recognise, nor says which direction is the Liskov one. README:"the old `requires`
has to give the new one, and the new `ensures` the old one" is the precise statement and should lead.

**3. Does the demonstration justify further investigation?** Yes. Act 3 is a clean, real instance of
"contract-preserving yet caller-breaking": `find` returns `Some(1)` vs `Some(0)` at `([0, 0, 0], 0)`, both proved
against the contract (my run: `find … Result: OPEN … 3 of 166 tried were proved against this contract`), and one clause
(`ensures first`, `demo/first/src/lib.rt:37`) makes the rewrite fail with `returns-clause-first` (flagship.txt). That is
exactly the underspecification phenomenon a contract language must surface. It justifies the *language* question more
than the scripts.

**4. Appropriately scoped?** No. Two different tools (refinement checking; specification-adequacy/mutation by
alternative implementations) plus a requirements DSL-by-convention, 60 attack cases and 7 demo crates land in one PR
(`git diff --stat main follows`: 117 files). Each of the three ideas would be a separate design discussion in a language
project.

**5. Reasonably reviewable?** The core is ~1,270 lines of shell (`follows.sh` 415, `adequacy.sh` 409, `lib.sh` 446) +
~1,760 lines of Rattle (`adequacy.rt` 725, `inventory.rt` 519, `restate.rt` 295, `main.rt` 220). Reviewable. But
~9,000 lines are `.case` fixtures (many `round2_*` at 220–280 lines each, holding full crates and recorded reports).
They are regression goldens of adversarial rounds, not readable specs of intended behaviour. Shell carrying
correctness-critical logic (parsing compiler errors: README Known limits "It reads the compiler's errors, so a change to
their wording can make it report *UNKNOWN*") is hard to review for a soundness-oriented project.

**6. Overstated claims.**
- "has the compiler prove each old contract from the new one" (description ¶3): true per function, but the meaning
  check is a byte comparison that *refuses* or yields UNKNOWN on ordinary code (`Vec`, private const). It's "proves
  when it can ask, which excludes common code", not a general check.
- "`adequacy.sh` shows that freedom beforehand" — on bounded inputs (ints 0–3 and max, lists ≤3; README) and five types.
  The description doesn't carry the bound; README and REPORT §10 do.
- REPORT §1.1 "without false assurances" holds on its corpus; in a language sense "no alternative found" is not
  adequacy and the tool says so (my run: "A result that no other implementation was found for may still be open").
- "In my agent experiments … introduced about twice the defects" — matches REPORT §8 H1 row ("about twice"); fine, but
  REPORT §1.3 numbers (A 5, B 4, C 9, D 8) are 1 repetition per cell (§10) and the ratio is driven by 4 of 9 families
  (§1.3). "About twice" is a point estimate with no uncertainty.

**7. What prevents adoption.**
- Body-dependent interface bytes: refactoring an implementation to use `Vec` or a named constant turns a refinement
  question into UNKNOWN. For a "disposable implementations" story this is fatal: the tool constrains implementations.
- Fragility on compiler diagnostics wording (README Known limits).
- Coverage: free functions over ints/bool/int slices/`Option<int>` only (README); no generics, traits, structs as
  inputs; refuses `spec` clauses, ghost parameters, IO clauses, `specs/Allows.antt`.
- Requirements by naming convention (`accepted`) is not something I'd want users to learn: it can't be checked for
  typos (a misspelled `accepted::lowr_bound` is just another function).

**8. What would make it a natural part of Rattle.**
- Compiler emits a *contract interface* (resolved headers, specs, layouts; no body-derived imports) as a stable
  artifact; `follows` becomes "compare two interfaces + prove refinement obligations", no text restatement.
- A declaration form for "this crate implements that contract" (the zlib-variants pattern, made first-class), so
  refinement is checked by `rattle_library`, not a script.
- Requirements as proof-level declarations over another crate's contracts (an AnTT theorem/`lemma` that quantifies over
  any implementation), and acceptance as an attribute on the API function or clause (`#[result_open]` /
  `ensures … allows …`), so "which freedoms are intended" lives with the contract, not in a separate crate keyed by name.
- Determinism ("fixes the result") as a stated property of a contract, which the compiler can check, rather than a
  tool-side probe.
- Bazel rules (`follows_test`, `adequacy_test`) instead of shell entry points.

**9. What I would remove.**
- `follows.sh --behavior` (running both and diffing): it re-introduces "old implementation as oracle", which the README
  itself says is "evidence of what it did, not of what was intended". It muddies the contract-as-interface model.
- The `accepted` module convention (replace with an attribute, or drop until designed).
- Most of the `round2_*`/`round3_*` attack fixtures from the PR: keep a minimal set naming each soundness hole closed.
- The essay framing in the title.

**10. Unresolved technical concerns.**
- Soundness of "meaning check by bytes": equality of compiler outputs is a sufficient-but-arbitrary proxy; it is not
  argued that equal bytes ⇒ equal meaning for every construct (e.g. impl coherence, trait resolution through glob
  imports). The 60 attacks are evidence, not an argument.
- Higher-order use: README Known limits "A function passed by name as a closure, or called through a pointer or a
  `dyn`, reads its clauses as bare predicates, which the restated function's goals may not match" — so "every caller
  stays provable" is restricted to direct calls; the description's "keep every guarantee its callers rely on" doesn't
  say so.
- Proof robustness: "a proof by hand can depend on how a clause is written" (README) — semantic entailment ≠ caller
  proofs still checking. In a language, refinement should preserve *proofs*, or the claim should be scoped.
- Determinism probe is incomplete: for `lower_bound` (whose result *is* unique given `IsSorted`, `AllBelow`,
  `NoneBelow`) my run says "not shown to be fixed: the proof that two calls return the same failed, without values",
  and the demo's requirements crate then "accepts" it with a docstring that describes a different function
  ("Any position of the key will do for `lower_bound`'s callers", `demo/requirements/src/lib.rt:28`). Acceptance is
  being used to silence an incompleteness of the prover, not to record an intended freedom.
- The headline requirement in the demo is reported `first_match: NOT SHOWN`, not `NOT REQUIRED`, though a verified
  alternative returning `Some(1)` at `([0, 0, 0], 0)` plainly violates it (my run). The machinery that should make the
  central verdict crisp doesn't in the flagship case.

## False-assurance check (report lines)

- `contains: each follows from the other … the new contract fixes the result` (flagship Act 1): accurate (proved).
- `find: old follows from new` (Act 3) next to differing behaviour: accurate as stated — it says "old follows" and
  separately lists differences; not a false assurance.
- `Accepted: any result that the contract allows` for `lower_bound` (my run): not false, but misleading — the contract
  allows exactly one result; the docstring motivating it is wrong (see Q10).
- `Every old contract follows from the new one, as far as the restated clauses say.` (Act 1): the qualifier is honest;
  but "follows" there excludes indirect calls and proof robustness (README Known limits). The summary line should say
  "for direct calls".
- `a_match: REQUIRED by the contracts that it calls (proved)`: correct.
- No line I saw says *proved/fixed/REQUIRED* where it isn't. The issue is under-assurance (`NOT SHOWN` where `NOT
  REQUIRED` holds), not false assurance.

## Description accuracy

- Links: `research/demos/recording/flagship.txt`, `flagship.gif`, `research/phase2/REPORT.md`, `research/phase2/experiment/`
  all exist on `origin/research/semantic-review` (`git cat-file -t` → blob/blob/blob/tree); `#10-limitations` anchors
  `## 10. Limitations` (REPORT.md:218). OK.
- Branch names `follows`, `research/semantic-review`: exist locally and on origin; `follows` == `origin/follows`. OK.
- "three of three fresh agents" / "One added clause closes it": consistent with REPORT §1.2 and flagship.txt. OK.
- "~5x the agent time": REPORT §1.3 A 113 / B 127 vs C 562 / D 663 min → 4.4–5.9x. OK.
- "about twice the defects": REPORT §8 H1 ("about twice"); §1.3 counts 9+8 vs 5+4 = 1.9x. OK, but n=1 per cell.
- Test counts 26/26, 60/60, 7/7: fixture counts match (attacks dir has 60 `.case`, adequacy 7). I did not rerun the
  suites; not verified by me.

## Findings

### Blocker
- *(none for a fork proposal)*. If this were proposed for adoption: the body-dependent interface comparison (Vec /
  private const ⇒ UNKNOWN, README Known limits) is a blocker for the "disposable implementations" use case — fix by
  having the compiler emit a body-independent contract interface and comparing that.

### Major
1. **Frame it as refinement and as a language-feature probe.** State the relation (contravariant `requires`, covariant
   `ensures`, marks) in the description and README lead; add a section "what the language would need" (interface
   artifact, `implements` relation, requirement declarations). Currently REPORT §10 buries the key one.
2. **Replace the `accepted` naming convention** with something checked: at minimum reject `accepted::X` where `X` is
   not an API function; better, an attribute on the API or per-clause. Also allow waiving a specific freedom, not the
   whole function.
3. **Fix the demo's `accepted::lower_bound`.** Its docstring describes `find`; `lower_bound`'s result is unique. Either
   prove determinism (a lemma) or report it as "not shown fixed" without acceptance; don't model accepting a prover gap.
4. **Make the flagship requirement verdict crisp**: `first_match` should be `NOT REQUIRED` at `([0,0,0],0)` with
   `Some(1)`; investigate why refutation of the requirement at a concrete alternative isn't shown.
5. **Scope "keep every guarantee its callers rely on"** to direct calls and to entailment (not proof text), in the
   description and the summary line.
6. **Split the PR**: refinement (`follows.sh`) vs adequacy/requirements (`adequacy.sh`, `--behavior`); trim attack
   goldens to one per closed hole.

### Minor
1. Title: describe what lands ("Check that a rewrite refines its contracts; show what contracts leave open").
2. Replace compiler-error-text parsing with structured diagnostics or a compiler flag, or document the pinned compiler.
3. Ship Bazel test rules instead of shell entry points for CI integration.
4. Type handling in `adequacy.rt` is string-matched (`shape(ty: &str)`, `adequacy.rt:28-70`); use the parsed type AST
   that `inventory.rt` already gets from `syntax`.

### Nit
1. "the new contract fixes the result: two calls with the same arguments return results that contracts can't tell
   apart" — call it "deterministic (proved)"; the long gloss obscures it.
2. "Word" table headings mix verdict words with prose (`new is at least as strong` vs `new is stronger`): define both or
   keep one.
