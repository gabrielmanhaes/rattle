# Review (SoundnessAdversary): can the delegating-wrapper harness certify something false?

Reviewed: `research/DESIGN_DRAFT.md` at upstream `3237c149`. Nothing was built or run; every claim is from
reading source/docs, or marked [INFERENCE].

Citation keys (all under `/home/gabriel/rattle/`):
`S:n` = `rattle/compiler/proving/statements/README.md:n` · `D:n` = `rattle/compiler/proving/derivation/README.md:n` ·
`P:n` = `rattle/compiler/proving/proof-terms/README.md:n` · `T:n` = `rattle/docs/THREAT_MODEL_DETAILS.md:n` ·
`R:n` = `rattle/docs/REFERENCE.md:n` · `L:n` = `rattle/logic/README.md:n` ·
`LR:n` = `rattle/logic/descriptions/src/Linking/Refinement.antt:n` ·
`PR:n` = `rattle/logic/statements/src/Proofs/Refinement.antt:n` · `C:n` = `rattle/logic/descriptions/src/Callable.antt:n`.

## 0. Verdict

The core claim "the wrapper `w` (header A, body `I::f(args)`) proves ⇒ `w` meets A" is sound: `w` is ordinary
code checked by the ordinary call rule. The design then makes three larger claims that do **not** follow:

1. **"`w`'s contract is A's contract."** False as drafted. The wrapper's contract is *A's header text evaluated in
   I's crate*: I's `types`/constants, I's crate marks, I's `specs/Allows.antt`, I's traits and impl ghost members,
   I's dependencies, and body-inferred parts taken from I through the delegating body. Every one of these is a
   channel through which a real change is compared with itself and reported `equivalent` (§2, attacks E1–E9).
2. **"A caller proof that relies on A stays valid."** True only while `w` is the function callers call. Capability B
   adopts I by `git merge`, without `w`. Callers then link against I's header by `refl`
   (`rattle/logic/statements/src/Linking/Crates.antt:219-232`) and several caller-side rules are syntactic (§3).
3. **"proved" in trial/`--only` mode.** Not a proof of the claim (§6).

So: the mechanism is fine; the *environment* in which A's header is re-read, and the *claim* attached to a green
result, are where it breaks. Ranked required changes are in §8.

## 1. Q1 — wrapper proof vs `Restating` / `Follows`

`Restating.follows` (LR:59-62): `∀ g m π. Req_weak g m π → Req_strong m π × (∀ r. Ens_strong m r π → Ens_weak g m r π)`
over **raw** `Model`s and one shared `Ends`. `Follows` (PR:74-78) adds `is_total : type.IsTotal → code.IsTotal`
and `allowed : DoesNoMore code.Allows type.Allows`, at one shared `ThisCall`; `restating` (PR:101-145) packs these
into the `clauses_at` precondition (C:142-157).

| Aspect | `Follows`/`Restating` | Wrapper goals (`f-requires`, `returns`, `-ends`, `-allowed`/`-effects`) | Consequence |
|---|---|---|---|
| Domain of arguments | every raw model `m` | only typed values: the goal's record carries `ranges` (number ranges, array lengths, **type invariants**), `x-length`, `x-items`, `x-facts`, `target` (D:101, D "What a goal knows" table; P:30) | wrapper is **weaker** (proves more) |
| Domain of result | every raw `r` | callee result comes with its own `range` facts (D:101) | weaker |
| `this-call` | one `this` for both | callee's is rebuilt at the call site; same `lock_limit`/`alive`/`depth` for a direct call (`rattle/logic/descriptions/src/Calls.antt:40-41`, C:133-139) | same [INFERENCE on generated goal shape] |
| `Ends` (`x.new`) | one `π` in pre and post | callee sees the reborrow's last value; wrapper relates it only by `end-x` after the call (zlib: `rw known.end-out …`, `rattle/examples/zlib/variants/faster/proofs/Lib.antt:11-15`) | equal for `ensures`; **stricter** for a `requires` that reads a last value |
| Effects | all operations (`DoesNoMore`) | panics only, unless the *wrapper* has a `spec`/limit or sits under an `Allows.antt` entry (P:35, S:101) | equal only if the wrapper carries A's limit — see E2 |
| Totality | `IsTotal_A → IsTotal_I` | `-ends` goal only if the *wrapper* is total (R:190) — which depends on the harness crate's mark, see E3 | equal only if marks are A's |
| Starred clauses, `needs` | must be identical (LR:51, LR:78) | by-hand proof needed (D "When you prove by hand") | wrapper stricter in practice (unknown) |
| Frames/subtyping | `Demands` (LR:35-41) | real type/borrow check of the call | wrapper stronger, but hides signature drift (S5) |

**Answer:** wrapper-proved is strictly **weaker** than `Follows`: `Follows ⇒ wrapper goals` (modulo tactic power),
not conversely. It is "refinement relativised to well-typed arguments and results". That is sound for *direct
calls* (a real caller owns typed values). It is **not** the relation the compiler itself demands when `f` is used
as a value: a function passed by name has `pre`/`post` equal to its `requires`/`ensures` as bare predicates
(S:587), and pointer/`dyn` coercions leave exactly the `Follows` goals (PR:4, PR:73-78).

*Attack Q1-a.* A: `fn f(x: u8) -> u8 ensures { result ≤ 255 }`; I: no `ensures`. The wrapper's `returns` goal is
discharged by the result's range fact → "forward proved". But `F-Fn.post f` weakened from `λ x r. r ≤ 255` to `⊤`
over ℕ-models; any contract downstream that quotes it (`rattle/examples/chunks/src/lib.rt:10-17` style
`AllDone (λ it. F-Fn.post work.now it tt)`) silently means less, with no header changed anywhere.
*Design falls for it* (it equates the two relations in "Rattle already has"). *Mitigation:* two tiers.
`proved (typed call)` = wrapper. `proved (Follows)` = an extra generated AnTT lemma in the harness `proofs/` stating
`FollowsAt` between `Rattle.C.contracts.f-contract` and the wrapper's `…-contract` at `pick = id`
(terms exist: `rattle/docs/BY_HAND.md:190`), which is literally the premise of `restating` and so inherits
`consequence_is_sound` (PR:354-364) [INFERENCE: statable without coercions because both live in one crate].
Only the second tier may be reported as "equivalent/at-least-as-strong" without the qualifier "for direct calls".

## 2. The wrapper's environment is I's, not A's (misses and self-comparisons)

Format: **scenario** → *falls?* → mitigation.

**E1. Constants and types cited by an unchanged clause (kinds 2, 5).** `types.LIMIT` "is whatever the code defines,
so editing that constant changes each claim that cites it, with no edit to a contract" (T:123, S:426). Base
`LIMIT = 100`, head `LIMIT = 50`, clause `requires { n < types.LIMIT }` unchanged. Forward harness = head's crate:
both A's header and I's header read 50. Reverse harness = base's crate: both read 100. Both directions prove →
**`equivalent`** for a breaking change. Same for `types.X-stage`, variants, `impl Model` decoders (`x.now`),
struct field order (S:328), and anything A's relocated spec files import from `Rattle.C.types`.
→ *Falls.* The draft's "constants … checked separately → unknown" is attached to fast-path step 1 only; step 2 says
"otherwise forward harness". → Gate **both** steps: compute, per function, the closure of `types.*` names reachable
from the header and from the spec closure; if any item in that closure differs between revisions (value of a
constant, type definition incl. private and ghost fields, model, `facts`), classify `unsupported: shared
vocabulary changed`. For scalar constants a cheap exact fix exists: materialise A's value as a relocated spec
constant and rewrite `types.NAME` to it.

**E2. `specs/Allows.antt` (kinds 1, 3).** The table is per crate, exactly one file, keyed by item path (S:76, S:90);
no entry = "Anything" (S:99). The wrapper lives at a new path, so it gets I's `""` entry or nothing — never
A's allowance for `m::f`. Relocating A's `specs/Allows.antt` under `specs/<relocated>/` either violates "no other
file … may be named `Allows`" (S:76) or leaves an inert module. A call has an `-effects` goal only when the callee's
allowance is larger than the caller's (S:101); an unrestricted wrapper has none.
A: `("", no_more)`; I: deletes the line and does system calls. Forward harness: zero effect goals → "effects:
proved". → *Falls*; `Allows.antt` is also absent from the draft's "changed assumptions" list (item 4). Note the
upstream red-team already "had a module's limit silently ignored" (T:384). → The harness table must be A's
allowance re-keyed to each wrapper path (longest-prefix lookup done by the tool, then one explicit line per
wrapper), and the report must show "wrapper allowance = …" per function. The table "passes over" several kinds
of function (S:106); for those report `effects: not limited by A`.

**E3. Crate marks and `this-clauses` (kinds 1, 3).** `#![total]`/`#![never_panics]`/`#![total(derives)]` are crate
defaults (S:141); `limited_to … this-clauses` means "what its other clauses **and its crate's mark** say" (S:64).
"Verbatim header" + I's crate root ⇒ the wrapper is total iff *I's* crate says so. A's crate `#![total]`, I drops
it: wrapper is partial, no `-ends` goal, I may loop → "termination: proved". The zlib note in
`research/notes/src-examples.md` §1.3 already records "drops `#![total]` → variant proves".
→ *Falls* (item 4 reports the mark change, but the per-function lattice still says equivalent, and JSON consumers
read the lattice). → Wrappers must be compiled under A's crate attributes. Attribute-materialising on each wrapper
is **not** meaning-preserving (a function's own mark is "never replaced", a crate default is replaced by
`total_if`; `limited_to` and a naming `spec` are refused beside an own mark: S:42, S:66, S:141). The clean fix
is E-fix below.

**E4. Unconfined crates.** Besides `#[unconfined]`, a function is unconfined when its *crate* is (root is `.rs` or
`#![dialect(Rust)]` with a clause-less `main`: R:139; `rattle/compiler/proving/statements/src/functions/summarizing.rt:107-108`). A confined;
I's crate becomes unconfined: I's `f` and the wrapper are both implicitly unconfined, the call type-checks, harness
green; real confined callers can no longer call `f`. → *Falls*; an attribute scan for `#[unconfined]` (item 4) does
not see it. → Same fix as E3; additionally compare `is_confined` of both `f-contract`s.

**E5. Thread locals alive (kind 3, body-inferred).** The list is inferred from the body's MIR and "added to the
contract" (S:477). The wrapper's body names `I::f`, so the wrapper's own inferred list absorbs whatever I now
reaches [INFERENCE: transitive, from "may reach"]; nothing compares it with A's list. It bites in destructors and
at `dyn` coercions (T:165, S:279). → *Falls* outside the fast path. → Make the wrapper's
list explicit: give each wrapper `total_if { AreAlive [..A's list..] this-call × … }`; then "each call in it that
needs a thread local has the goal `NAME-alive`" (S:479). A's list is itself body-inferred, so obtain it by a probe
wrapper with `AreAlive []` inside a copy of *A's* crate and read which `-alive` goals open. If either probe cannot
be run, classify total functions in crates with any `thread_local!` as `unknown`.

**E6. Returned `impl Trait` / `async`.** "Stated as if its header wrote the real type … changing it changes the
crate's contracts" (S:295). The wrapper returns I's hidden type, so A's `result-Trait.…` clauses are read at I's
impl. Callers may rely on properties the function "needn't prove" (`Unconditional`, `ExactClone`: T:171), on the
hidden type's drop marks, auto traits, layout. → *Falls* outside the fast path. → Any function with `impl Trait`
in return position or `async` ⇒ `unsupported` unless the resolved hidden type is identical in both revisions.

**E7. Traits, bounds, impl ghost members (kinds 2, 5).** For a generic `f<T: Tr>`, `#[total]` means "every method of
its bounds ends" and implied bounds count (S:124, T:166); clauses cite `T-Tr.member` (S:219). The trait is
I's in the harness. Adding a method to `Tr`, changing a default ghost member, or changing a supertrait changes
`f`'s contract with no header edit, and both sides of the wrapper see the new trait. Likewise an impl's
`ghost key_of = { λ _. 0 }` (`rattle/tests/programs/orders/sorted/src/lib.rt:12-26`) or a `specs/Impls.antt` member (S:361-363)
changes what every instantiation promises; `Impls.antt` is positional and becomes inert when relocated.
`T-Tr` also "goes by the trait's declared name", so a changed `use` retargets it (T:118).
→ *Falls*: the non-goal says "generic functions whose **bounds** changed", not "whose bounds' traits changed".
→ `unsupported` whenever the closure {traits in bounds, supertraits, associated-type bounds, implied bounds,
their impls' ghost members, `specs/Impls.antt`} differs. Trait and impl methods (incl. `Drop::drop`, derives) must
be *enumerated* and reported `unsupported`, not omitted (see M1).

**E8. Dependencies (kind 5; Capability B hole).** Headers routinely cite another crate's specs (zlib: all seven
headers cite `Rattle.common.specs.Claims`, `research/notes/src-examples.md` §1.2). Only the crate's own `specs/`
is relocated; dependency specs are the harness build's, i.e. the candidate worktree's. A candidate that edits
`common/specs/Claims.antt` (`Deflated := ⊤`) passes the forward harness: A's relocated header and I's header cite
the same weakened predicate. → Capability A lists "dependency crates that differ" as unsupported (fine if
enforced on the *transitive* closure incl. `core`/`std`, `rattle_logic` libraries and the compiler+logic hash,
since this repo vendors all of them). **Capability B's accept list omits it entirely.** → Add to B: dependency
closure (sources of `specs/`, `lemmas/`, types, traits, BUILD attrs) byte-identical to the authority revision, or
each changed dependency itself passes a replacement check first (bottom-up).

**E9. `#![targets]`, processor, cfg.** Without `#![targets("x86_64-linux")]` goals "have to hold for a 32-bit `usize`
too" (R:44, S:464). I adds the pin: the wrapper's goals gain 64-bit facts, A's all-target contract is "proved" for
one target. Features/`cfg`/`--env`/edition change what a contract means and are not recorded by a proof (T:253).
→ *Falls* (not in item 4). → Add `targets`, `processor`, `crate_features`, `crate_env`, `crate_edition`,
`debug_assertions`, `const_eval`, type-depth limits to the assumption diff; build harness under A's values.

**E-fix (structural, covers E2–E4 and most of §4/§5).** Do not host wrappers inside a copy of I's crate. Use the
zlib shape literally: a **separate wrapper crate H that depends on I's crate, unmodified**. H's root carries A's
crate attributes; H's `specs/` *is* A's spec tree (no `specs.` rewriting in clauses, `Allows.antt`/`Lib.antt`
keep their special positions); H's BUILD carries A's attributes and no axioms; I is built by its own untouched
full build. Types stay shared because H imports I's `types`. Costs: pub items only; inherent methods need a free
function (clause text mentions `self`) → `unsupported` or the in-crate fallback with the checks above; A's spec
files' self-imports `Rattle.C.specs.*` must be retargeted to `Rattle.H.specs.*` (see R2). H also sees I as an
external caller does (private-field invariants hidden: S:390; hidden readers: S:526), which is the right
vantage point for "holds for real callers". [INFERENCE: not built.]

## 3. Semantic ≠ syntactic, in both directions

**S1. Fast path keyed on "header text".** A header is not self-contained. Its meaning also depends on: enclosing
`ghost { … }` imports of the file/module/trait/impl (S:546) — swap `from A use Bound` for `from B use Bound`, header
bytes unchanged; Rust `use` items and aliases that resolve its types and traits (T:118; `type u32 = Nine`, T:73);
module dialect (S:456); macros that write clauses (`research/notes/src-frontend-cli.md` §1.1);
the prelude/logic/compiler version. → *Falls* (none are in step 1's list). → Fast path only on a Merkle hash of the
compiler's resolved view (per-definition `Module::fingerprint` "of all but its locations, and of the imports that
serve it", `rattle/compiler/antt/src/module.rt:245-253`) plus the closures of E1/E7/E8; otherwise run the harness.

**S2. Text normalisation.** In AnTT layout is meaning: "an operator with no spaces around it is part of a name"
(`x∷[]` is one variable: T:117), `--` after a tab is not a comment (T:97), homoglyph imports exist (T:193). → Compare
bytes or the compiler's parse, never whitespace- or Unicode-normalised text. Same for `CONTRACTS.lock` hashes.

**S3. "Equivalent" does not mean "drop-in" for existing callers.** Caller-side rules that read the *form* of a
callee contract: `Unconditional` refuses a by-name function with any `requires`, "even one that always holds"
(S:590); total function pointers need a callee "with no bounds, `total_if`, `panics_only_if` or `spec`" (S:273);
under `#![total]` callers get new goals if the callee writes `total_if`/`panics_only_if`/ghosts (S:64-66); goals are
skipped only for the literal forms `⊤`/`Unit`, "no definition is unfolded" (D:50); caller proofs cite
`.ensures.NAME` by clause name (R:188); the link is `refl` on the contract term. → The draft's exit code 0
("every function compatible") over-claims. → Either (a) B requires the candidate's pub headers and their context
to be **identical** to the authority (then I's own full build already proves I against A and the harness is only
the explanation tool), or (b) the tool installs `w` as the exported function, or (c) "compatible" is defined as
"refinement proved; dependents must be rebuilt" and B rebuilds every in-repo dependent to a verdict.

**S4. `const fn` and other bodies visible past the contract.** A constant's initialiser is "run and not proved …
proofs see only the final value" (R:151; T:167). `pub const fn limit() -> usize
ensures { result ≤ 100 }`: body 100 → 50 refines; a dependent's `const LIMIT = dep::limit()` and every clause citing
`types.LIMIT` silently change. Also public constants/statics (`NAME-value`, S:430-432), auto traits and drop marks
derived from private fields (S:145, S:171-173), layouts. → *Falls.* → `const fn`, items reachable from constant or
static initialisers, and any public type change ⇒ `unsupported: observable beyond contract`.

**S5. "Signature unchanged" by compilation.** The wrapper type-checks whenever I's signature is reachable by
coercion, subtyping, alias or inference (`&String`→`&str`, lifetime generalisation, alias retargeting), and the
front end has known lookup surprises (T "It silently runs other code"). → Compare resolved signatures from both
revisions' `.rti` interfaces; never infer equality from the wrapper compiling. Method wrappers must reproduce the
impl header exactly, since contracts assume the outlives bounds "its impl's header implies" (S:255).

**S6. Counterexample labels.** `grind`'s kernel-checked values are for "the goal as posed", opaque calls free;
`grind_qf`/`omega` values are over atoms (`research/notes/src-antt.md` §3.3). A spurious reverse witness turns
`equivalent` into `stronger guarantee`. → A witness changes the classification only after the tool proves the closed
negation at those values in AnTT; otherwise `not proved (candidate witness)`.

## 4. Relocating A's specs (if E-fix is not adopted)

**R1. Position-sensitive files lose their role.** `specs/Allows.antt` (E2), `specs/Impls.antt` (S:361-363),
`specs/Lib.antt` exports with reserved names: `main-lock_limit` (S:487), `NAME-exit_level` (S:481), `NAME-fields`
(S:384), `X-map_values` (S:528); the field-order check reads `specs/Lib.antt` text
(S:328). After relocation A's versions are inert and I's apply. → *Falls silently.* → Refuse (`unsupported`) when any
of these differs between A and I.

**R2. A missed import rewrite never errors.** Both trees contain modules of the same names by construction. Any path
form the rewriter misses (`use … as`, a path started at a `mod` child: R:175, a `pub from` re-export, text produced
by a macro) resolves to **I's** module, so A's definition silently depends on I's helper — the exact transitive
change the relocation exists to expose. → After relocation, take the dependency closure from AnTT (not from text)
and require that no relocated module reaches `Rattle.C.specs.*` outside the relocated subtree.

**R3. Clause rewriting `specs.` → `specs.<r>.` is textual on AnTT.** A parameter/field named `specs` hides the
module (S:542); `.specs.` can be a field path; names may embed symbols. Also `pub mod` alone does not make
`specs.<r>.name` writable — it needs a `pub use … as <r>` line added to **I's** `specs/Lib.antt` (R:176), i.e. the
harness edits I's spec root. → Rewrite on the compiler's parse (`Wording.nodes`), fail closed on any shadowing.

**R4. Elaboration is context-dependent.** "A tactic, an instance or an `unfold` in a spec's definition may choose
otherwise … when specs are split into crates differently" (T:130); imported instances fill omitted arguments
(S:566). The relocated A is elaborated in a project that also contains I's specs. → `unknown` for any relocated
definition using a tactic, an `instance`, or omitted instance arguments, unless a `refl` check against A's
original build is done.

**R5. Opacity.** Every definition is opaque outside its module unless `abbrev`/`unfoldable` (R:180). An *unchanged*
opaque helper becomes two distinct constants → `not proved` for clauses that did not change. Sound, but it creates
pressure to "share identical files". → Sharing is allowed only when the file's whole import closure (incl. `types`
items and dependency specs) is hash-identical; never on the file's own text.

**R6. In-crate wrapper placement.** Wrappers nested in I's modules (needed for private items) inherit I's
file-level `ghost` imports (S:546) and shift impl counts (`impl-Name-2`), by which answers, `Impls.antt` members
and `Allows.antt` lines are matched (D:74, S:108, T:136). → Fresh top-level module in its own file only; private
functions are out of scope for a `proved` claim.

## 5. Copying I's `proofs/`, `lemmas/`, BUILD `axioms`/`logic` — vacuity and trust

**V1. Axioms and logic libraries.** A crate may list `lem`, `ac`, or any axiom "that a library of its logic declares"
(R:385-395); "a false axiom proves any contract" (T:85). The default tactic runs in the harness with I's
`default_tactic` ruleset (D:76). I's lemmas are all AnTT-checked, so the ruleset itself cannot introduce
falsehood; an axiom or a new `rattle_logic` library can. → A reports `proved` per goal even when the harness lists
axioms; B compares "vs the authority revision" only by name. → Wrapper goals must be proved in a build with
`axioms = []` and A's `logic` (E-fix gives this for free); if impossible, label `proved under axioms {…}` and
exit ≠ 0. Compare axiom **statements**, not names (`research/notes/src-antt.md` §7.2).

**V2. Assumed callee.** A library's proofs assume `extern` functions' contracts, `extern "Rattle"` functions with no
proved body, and `unproved` modules (T:36, T:266, R:72). Candidate replaces `f`'s body by an `extern "Rattle"`
declaration with the same clauses, or lists `f`'s module as `unproved`: the wrapper calls an *assumed* contract
and proves. B forbids "new" ones relative to the authority — if the authority already had the module `unproved`,
the candidate needs no body proof at all. → Absolute rule: `f` and everything it reaches must be in proved
modules with proved bodies; no relative comparison.

**V3. A library theorem is not a verdict.** "Only a program's verdict checks" that files below come from one build
and that dependencies prove what is imported (T:266); a library theorem "is empty under any bound that source
meets and the logic doesn't" (T:271); statics' descriptions are checked only by the `typing` step/verdict (T:280,
T:156). The harness is a library; B's "verdict-grade check" has no referent. → B must link the harness into a
generated program and obtain an actual verdict (non-sliced), and read the axioms the verdict prints. Generic
wrappers stay `proved (library theorem; bounds not shown inhabited)`.

**V4. Vacuous hypotheses.** (a) A's `requires` unsatisfiable by any caller: `⊥`, a last value reached through a
spec function or whole-reference comparison (text check only: S:149, T:133), contradictory lock account (T:169),
uninhabited ghost type. (b) Type facts contradictory: I adds a ghost-field invariant that no proved code
establishes because values come from constants, `unproved` or foreign code (S:390, T:167). (c) I's `ensures`
unsatisfiable because I never returns: OOM/abort bodies "meet any `ensures`, even as `#[total]`" (T:27, L:128).
(d) Both directions vacuous → `equivalent`. → *Falls* (open question 2 has no answer in the draft). → Per function
add two **canary wrappers** in the same harness: `c1` = A's requires, body calls a private fn with `requires { ⊥ }`
(proves ⇒ A.requires ∧ facts is contradictory); `c2` = A's requires, `ensures { ⊥ }`, body `I::f(args)` (proves ⇒
I never returns under A). A proved canary downgrades the function to `vacuous`. An unproved canary proves nothing;
say so. For (c) B additionally needs execution evidence (tests on the built artifact) — refinement cannot supply it.

**V5. Zero goals / absence of failure.** Clauses of the forms `⊤`, `Unit`, closure-`pre` only, or after a `⊥`
generate no goal (D:49-50); an unrestricted wrapper has no effect goal (E2); a partial wrapper has no `-ends`.
If the tool derives `proved` from "no diagnostic mentions this goal", a harness that stopped at a front-end error
certifies everything. → `proved` for a wrapper only from a harness whose full `theorem` step exited 0 (per-wrapper
crates, or drop failing wrappers and rebuild until green). Report "no obligation generated" distinctly from
"proved", per axis. "Go by Bazel's exit status, and not by whether [outputs] exist" (R:50).

**V6. Row-set non-monotonicity.** Returning and limit theorems read **every declared row**; "one declared row with a
weaker precondition voids it" (L:141, L:167). I adding `spec rows`/a second triple refines row 0 and voids those
theorems for callers of `f` (not of `w`). → Already `unsupported` for multi-triple specs; make it "either side".

## 6. Trial / `--only` / `.dev`

Not acceptable for any `proved` label.
- A trial "doesn't link the proofs, check the starts of statics or assemble machine code" (`rattle/bazel/dev.bzl:8`);
  the code adds an empty library instead of gathering layers (`rattle/compiler/proving/prover/src/theorem.rt:421-424`);
  "the full step can still fail after it" (`rattle/compiler/cli/src/arguments.rt:78-79`). The link is where ranks, cycles and
  "every use and export is found" are settled by `refl` (`rattle/logic/statements/src/Linking/Crates.antt:230-232`), so termination claims are
  the first casualty.
- `--only` proves the named functions "and those that they use"; `--no-callees` leaves even those unproved
  (`arguments.rt:77-80`). With it, "wrapper proved" says nothing about I's body.
- `.dev` keeps AnTT's cache between runs; "a verdict counts only if each of its steps began with an empty cache
  folder of its own … Bazel's steps do, and `.dev` doesn't"; crafted stale files "gave a false trial" (T:387). A
  scratch harness regenerated at one path across revisions is the documented bad case.
- `.dev` "stands for `antt check --allow-holes`" (R:318).
Trial mode may *triage* (find failing goals fast). Every status that can lower the exit code to 0 must come from
a cold full build; B from a verdict (V3).

## 7. Stale information (kind 4) and enumeration

**M1. Enumeration from syntax.** "Per function present in base" must come from the compiler's item list
(`is_exported` covers pub items, trait and trait-impl methods, lang items, `main`:
`rattle/compiler/proving/statements/src/functions.rt:47-56`), not a source scan: macros write functions and
clauses, even from a dependency (T:97). An item the scan misses is silently "unchanged". `main` cannot be wrapped
(S:573); compare `main-guarantee` by `refl` as `rattle/tests/programs/separate/c/proofs/Guarantee.antt` does.
Explicitly `unsupported`, never omitted: trait/impl methods, derives, `async fn`, `unsafe fn` with starred
clauses, `const fn`, `asm fn`, foreign/`extern`, closures, `#[track_caller]`, level-polymorphic items, ghost
parameters without a supplied `pick`, IO clauses, account-binding triples.

**M2. Live candidate directory.** Bazel steps take no checksums, "so a source that is saved during such a build may
get a verdict for its earlier text" (T:99); `--untracked` checks nothing (T:279). B allows "worktree … or
directory". → Snapshot A and I into immutable content-addressed trees, record every input hash in the report,
re-hash after the build, bind the result to the hashes.

**M3. Warm state.** Fresh output base/cache per (A, I, tool, compiler) tuple; refuse `--define checked=take`
("whatever produced them … nothing checks them again", T:219); never reuse a harness path.

**M4. `CONTRACTS.lock`.** Hashing "each pub header and each spec file" pins text, not meaning (S1): not pinned are
crate marks, `ghost` imports, types/constants/models, traits and impl ghost members, `lemmas/` definitions a spec
imports (T:93), BUILD attributes, dependency revisions, compiler/logic hash. → The lock is only the git revision
plus a Merkle root over that whole closure; the per-header hashes must never be used as an "unchanged" shortcut.

**M5. Forward and reverse harnesses** must be built from the same two snapshots and the same toolchain; state both
snapshot hashes in each result, and never combine a cached direction with a fresh one.

## 8. Required changes, ranked

1. **Fix the claim (S3, §0.2).** State what a green result means: "`w` meets A in environment X". For B either
   require authority headers + context identical in the candidate, or ship `w`, or rebuild all dependents to a
   verdict. Exit 0 must not mean "callers unaffected" on the strength of a harness alone.
2. **Compile wrappers in A's environment, not I's (E2, E3, E4, E9, R1, V1).** Preferred: separate wrapper crate
   above an unmodified I (E-fix). Minimum: A's crate attributes, A's allowance re-keyed per wrapper, A's
   `logic`, `axioms = []`.
3. **Shared-vocabulary gate on both steps (E1, E6, E7, S4).** Any difference in the closure of types, constants,
   models, invariants, traits, impl ghost members, `Impls.antt`, hidden types ⇒ `unsupported`, never a harness
   verdict. Add scalar-constant materialisation as the one cheap exact case.
4. **Dependency-closure identity in B's accept list, transitively, incl. std/logic/compiler (E8).**
5. **No `proved` from trial/`--only`/`.dev`; cold full build; B needs a real verdict via a generated program
   (§6, V3, M3).**
6. **Positive evidence only (V5, M1).** Whole-harness exit status; "no obligation" ≠ "proved"; enumeration from the
   compiler; every unsupported kind listed by name.
7. **Vacuity canaries per function, and execution evidence for B (V4).**
8. **Absolute trust rules (V2):** `f` and its reach in proved modules with proved bodies; no extern/`unproved`
   regardless of what the authority had. Diff axiom statements.
9. **Two refinement tiers (Q1-a):** `typed call` (wrapper) vs `Follows` (generated AnTT lemma on the two
   `…-contract` terms); only the latter supports claims about `f` as a value (by-name closures, pointers, `dyn`).
10. **Thread-locals probe (E5); resolved-signature comparison (S5); byte-exact text (S2); confirmed witnesses
    only (S6).**
11. **If relocation stays:** closure check against I's spec modules (R2), parse-based rewriting (R3), no sharing by
    file text (R5), fresh-module placement (R6), `unknown` for tactic/instance-bearing definitions (R4).
12. **Snapshots and hash binding (M2, M4, M5).**

## 9. Answers to the draft's open questions

1. Wrapper vs `Restating`/`Follows`: strictly weaker (typed arguments/results); stricter only for last values in
   `requires` and for starred clauses. Sound for direct calls, not for `f` used as a value (§1).
2. Vacuity: yes, in four ways (V4); check with canaries, and report zero-goal cases (V5).
3. Body-dependent parts: the wrapper hides all of them — it inherits I's through the delegating body (E5, E6) or
   through shared `types` (E1). They need separate probes or `unsupported`.
4. Trial/`--only`: no (§6).
5. Copying I's proofs: lemmas cannot make goals vacuous (they are checked); BUILD `axioms`/`logic`, `unproved`,
   `extern` and I's type invariants can (V1, V2, V4b). Not copying I at all (E-fix) removes the question.
