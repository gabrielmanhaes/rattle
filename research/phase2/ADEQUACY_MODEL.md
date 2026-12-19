# What `adequacy.sh` establishes: a model of specification adequacy in Rattle

The question the tool serves: **what could a different verified implementation legally do that I might not
expect?** This note fixes the vocabulary, the evidence levels, and exactly which claims are proofs, which are runs,
and which are neither. File references are to `rattle/tools/follows/`.

## 1. Setting

A public function `f` of crate `C` has a contract: preconditions `P(x)` (`requires`), postconditions `Q(x, y)`
(`ensures`, where `y` is `result` and, for each `&mut` argument `a`, `a.new`; `a.old` is the incoming value), and a
mark that says whether it may panic or not end (`#[total]`, `#[never_panics]`, `#[partial]`, unmarked, or
`total_if`/`panics_only_if` clauses). Callers are proved against the contract only, never the body (GUIDE §Contracts).
So the set of programs a caller cannot tell apart *by proof* from `f` is the set of verified implementations of `f`'s
contract:

`Impl(f) = { g | g has f's header, and C with g in place of f's body proves }`.

"Contract" here is what dependents read (Phase I's byte-for-byte comparison of `.rti/.rtc/.contracts*`), so
constants, types and models in the clauses mean what the compiler resolved them to.

Two facts frame everything below.

- **Contracts see models, not bits.** `≡` compares the model a type gives (`impl Model`); two results with the same
  model may differ in fields the model leaves out (round 4's `pins_model`). Every "same result" below means *same
  model*, which for integers, `bool`, `Option` of integers and slices of integers is the value itself.
- **No contract here talks about resources.** Stack and heap exhaustion are never ruled out (GUIDE), and time and
  memory use are not stated. Those dimensions are reported as not analysed, for every function.

## 2. The questions and what answers them

| # | Question | Formula (informal) | How it is asked | A "yes" is | A "no" is |
|---|---|---|---|---|---|
| Q1 | Can anyone call it? | ∃x. P(x) | `requires` probe: a function with `f`'s `requires` whose body proves `⊥` (Phase I) | proved: P unsatisfiable (NO CALLER) | a case that ran: x admitted, proved at that x (Q4) |
| Q2 | Can an implementation return? | ∃x y. P(x) ∧ Q(x,y) | `returns` probe: call `f`, then prove `⊥` | proved: no result is allowed anywhere (NO RESULT); then only a non-returning body meets it, which `#[total]` rules out | the current verified implementation returned at a run input (Q4) |
| Q3 | Does the contract fix the result? | ∀x y1 y2. P(x) ∧ Q(x,y1) ∧ Q(x,y2) → y1 ≡ y2 | `pins` probe: call `f` twice on the same arguments and prove the results `≡` | proved: determinate (on models) | see Q5; AnTT's values are only a logical model |
| Q4 | Which inputs does `requires` admit? | P(x0) for a concrete x0 | a case function calls `f(x0)` with literal arguments; the build proves the call's `requires` | proved for that x0 | not shown (the case is dropped; it may still be admitted) |
| Q5 | What else may an implementation do at x0? | ∃g ∈ Impl(f). g(x0) ≠ f(x0) | write `g = if x == x0 { y } else { f(x) }` with `f`'s header; the build proves it | **a verified implementation that differs from `f` at x0**, by construction and run | not shown for that y |
| Q6 | May it panic or not end at x0? | — | as Q5 with body `panic!()` or `loop {}` | proved: a verified implementation panics / never returns at x0 | the mark rules it out (and the build refuses the body) |
| Q7 | Does the contract imply requirement R? | ∀x y. P(x) ∧ Q(x,y) → R(x,y) | R is the `ensures` of a caller in the requirements crate; the crate's build proves it | REQUIRED (proved) | NOT SHOWN, then Q8 |
| Q8 | Does some verified implementation break R? | ∃g ∈ Impl(f), x0. ¬R(x0, g(x0)) | for each Q5 alternative (x0, y): claims `holds` (R(x0,y)) and `breaks` (¬R(x0,y)), with `requires` fixing the arguments to x0 | `breaks` proved: NOT REQUIRED, with the implementation | see §4 |
| Q9 | Does the contract rule R out? | ∀x y. P ∧ Q → ¬R | a `never` claim: the requirement's body with `ensures ¬R` | PROHIBITED (proved) | — |

Every proved answer comes from a Bazel build of generated Rattle code that passes, and only if the generated function
is in the theorem that build proved (the same check as Phase I's `built`). The tool reads the compiler's errors only to
decide which generated functions to drop before the next build; a dropped function is "not shown", never "false".

## 3. Evidence levels, kept apart in the report

1. **Logical model.** AnTT printed values at which the hypotheses hold and a goal fails (e.g. a refuted `pins` goal).
   Values of the clauses: opaque calls are free, type invariants not stated in the clause are ignored (round 4's
   `pins_open`). Reported as "values", never as a behaviour.
2. **A concrete admitted input.** Q4: the compiler proved `P(x0)` at literal `x0`.
3. **A concrete permitted output.** Q5's alternative proved at `x0`: `Q(x0, y)` holds, since the alternative returns
   `y` there and proves.
4. **An executable, verified alternative implementation.** The same alternative is a complete implementation of the
   contract (it does what `f` does everywhere else), compiled and run: the report shows the result *as it ran*, next to
   `f`'s result as it ran. This is the strongest level, and the only one the report calls "another verified
   implementation".
5. **Two genuinely different verified implementations** (an independent rewrite): `follows.sh --behavior` runs the old
   and new implementations on the same proved-admitted inputs and lists where their results differ. Both are
   verified against the old contract when follows passed, so each difference is inside the old contract's freedom.

A failed proof is never a gap: "not shown" means the tactic didn't prove it. A Q5 alternative that did not prove may
still be allowed by the contract.

## 4. Requirements, and the classifications

A **requirement** is a public function of a separate crate (the requirements crate) that calls the API and states,
in its own `ensures`, what the developer needs: e.g. `first_match`, which calls `search::find` and ensures that no
earlier item is the key. Its build is ordinary Rattle. When its body is just the call, with its own arguments, it
proves exactly when the API's contract implies it; a body that does more (drops the result, returns a constant) can
prove its own `ensures`, and a `requires` that no input meets makes any `ensures` prove. (The first version of this
model said "exactly when" without these conditions; a persona review found both cases reported REQUIRED.) A
function in the requirements crate's module `accepted` declares instead that *any* result the named API function's
contract allows is acceptable. Both live in git next to the spec, so decisions persist across replacements: when a
replacement keeps the old contract (follows), every REQUIRED requirement still holds of it, by transitivity.

| Classification | Evidence |
|---|---|
| REQUIRED | the requirement's build proves (Q7), its body is just the API call, and its `nocall` claim (no input meets its `requires`) was not proved |
| HOLDS OF ITS OWN BODY | the build proves, but the body does more than the call: not a statement about the contract |
| VACUOUS | its `nocall` claim proves |
| PROHIBITED | the `never` claim proves (Q9) |
| NOT REQUIRED | a Q5 alternative is verified, and the `breaks` claim for its result at x0 proves (Q8) |
| NOT SHOWN, tells implementations apart | the `holds` claim proves for `f`'s own result at x0, the contract allows another result there (Q5, proved), and `holds` was not shown for that result. Strong evidence of a gap, but ¬R is not proved |
| NOT SHOWN | none of the above |
| NO ADMISSIBLE BEHAVIOUR | `f`'s `requires` or `returns` probe proved (Q1/Q2) |
| UNKNOWN | the requirements crate failed for another reason |

**Why ¬R is rarely proved.** A requirement like "first match" is `∀i. result ≡ Some i → ∀j < i. item j ≠ key`. Its
negation at concrete values needs the witness `i = 1, j = 0`; AnTT's default tactic does not instantiate it (measured:
`first__fails` in the spike; grind finds the values but flags them "may not break the goal"). So for nested
quantifiers the report stops at "tells implementations apart", which is stated as such. Requirements without
quantifiers (e.g. `result ≡ Some 0`) get a proved `breaks`.

## 5. Per-execution vs relational properties

Q5–Q8 are about one execution at one input. Relational properties (determinacy, idempotence, monotonicity) are written
as requirements that call the API more than once; they are asked by Q7 (REQUIRED or NOT SHOWN), and no alternative is
searched for them (an alternative changes one input's result; a relational witness needs two calls).

## 6. What is not modelled

- **Mutation beyond `&mut` arguments.** Rattle functions affect only their arguments and statics; statics and IO
  clauses are refused by this version (inventory: IO clauses refused), so "external state" is either absent or
  unsupported.
- **Interior mutability**: none in the supported types.
- **Generic functions, methods, custom types**: alternatives and runs are not tried ("this version tries only free
  functions over integers, `bool`, slices of integers and `Option` of an integer"); Q1–Q3 and Q7 still apply.
- **Input coverage**: inputs are the simplest few (up to 3 items; lists of 0s and 1s first, then with 2s; integers
  0–3 and the maximum), plus any the developer adds with `--inputs`. An open result that needs larger inputs is
  missed. No absence of findings means the contract is complete.

## 7. The three questions of a replacement

`follows.sh --behavior OLD NEW` answers:

1. Does the replacement keep the previous obligations? (Phase I.)
2. What freedom did the old contract leave? (`adequacy.sh OLD`, Q3 and Q5 on the old implementation.)
3. Which behaviours changed within it? Both implementations run on the inputs that the old `requires` was proved to
   admit; each difference is listed with both results, and marked *accepted* when the function is in the
   requirements crate's `accepted` module, else *for the developer to decide*. The old implementation's behaviour is
   evidence, not intent: a difference is never called a regression unless a REQUIRED requirement or the contract says so.
