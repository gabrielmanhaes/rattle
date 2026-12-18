# Rattle's program logic: what a contract means, and which relations between two contracts are justified

Scope: the semantics of a contract in Rattle's logic, the weakening/refinement machinery that already exists, and what this means for (A) semantic diff and (B) disposable implementations.

Path prefixes (all relative to `/home/gabriel/rattle`):
`L/` = `rattle/logic/`, `C/` = `rattle/compiler/`, `D/` = `rattle/docs/`.
`[INFERENCE]` marks a claim I did not verify line by line in source.

---

## 0. TL;DR for the implementer

1. **A contract is one `spec`: any predicate on the function's *run*.** Callers can use only the **triples ("rows")** read off it (`L/specs/src/Spec.antt:4-5`, `rattle/logic/README.md:29`). Plain `requires`/`ensures` desugar to one `partial` triple. The marks/`total_if`/`panics_only_if` turn it into `total_if T (panics_only_if K) P run Q` (`C/proving/statements/README.md:115-130`).
2. **The logic already has the semantic refinement relation you want.** Search for these names:
   - `Restating` / `consequence` (`L/descriptions/src/Linking/Refinement.antt:43-62,149-155`). Its proof is `consequence_is_sound` (`L/statements/src/Proofs/Refinement.antt:354-364`).
   - `Follows` / `FollowsAt` at the level of the clauses (`L/statements/src/Proofs/Refinement.antt:74-78,169-171`).
   - The general row-level `Weakening.Implies` (`L/specs/src/Weakening.antt:52-56`).
   - The table rule `Declared.by_weakening` (`L/ownership/src/Stored/Setting.antt:151-154`).

   `consequence` is a weakening that **every program has** (`L/descriptions/src/Linking/Builtins.antt:64,72`).
3. **`Restating.follows` is exactly the classic reduction**, over raw models `m`, last values of `&mut`s `π : Ends`, and the ghost `g`:
   `Req_old g m π → Req_new m π × (∀ r. Ens_new m r π → Ens_old g m r π)`.
   The clause-level `Requires` already contains three more parts: totality (`total_if`), the limit (`allows`), and lifetime bounds (`clauses_at`, `L/descriptions/src/Callable.antt:142-157`). `Follows` spells out four obligations: requires, ensures, `is_total` (old→new) and `allowed` (new ⊆ old).
4. **The existing rule does not handle the following:**
   - Changes to starred clauses: `requires*`/`ensures*` and the IO clauses (`Restating` requires the same starred clauses, `Refinement.antt:51`).
   - Triples that bind the thread's account (lock and handle triples, `Changing`).
   - `needs` (the strong contract's `needs` is reused, `Refinement.antt:78`).
   - Permissions (`#[unconfined]`) and bounds (handled by other `Declared` constructors and `discharging`).

   For those, the general `Weakening.Implies` (a separation-logic ghost-step entailment) is the semantic criterion.
5. **The link compares contracts syntactically.** Each caller's goal names the exact `FunctionContract` of each callee it uses. The crate check is one `refl` equality (`L/statements/src/Linking/Crates.antt:219-232`). So today a *stronger* new contract still forces callers to be restated and re-proved; nothing re-links an old caller proof through `consequence` [INFERENCE from the `refl` check; the proof terms are parametric in `IsOffered` for the *old* offer, `L/descriptions/src/Use.antt:118-121,137-138`].
6. **Several guarantees are not monotone under refinement:**
   - Adequacy theorems like `AlwaysReturns` and limits read **every declared row**. A new declared row with a weaker precondition voids them (`rattle/logic/README.md:141,167`; `L/contracts/src/Returning.antt:66-69`).
   - Rows *derived* by a sound weakening are harmless (`Returning.antt:79-95`).
7. **Contracts are weak in ways that matter for B.** Every contract allows running out of stack, and unless a limit bans it, out of heap. It also always allows `table_overflow` and `type_overflow` (`rattle/logic/README.md:128-130`). So a replacement that always aborts with out-of-memory meets any frozen spec that has no limit.

   Some contract parts are inferred from the **body**:
   - which thread locals must be alive (`C/proving/statements/README.md:477`);
   - the real type behind a returned `impl Trait` (`:295`);
   - derived drops' marks;
   - rank/cycle membership.

   Swapping an implementation can therefore change the "spec".

---

## 1. Spec, run, row, triple, `partial` / `total`

### 1.1 Run and spec
- `Run Out` (`L/specs/src/Spec.antt:44-50`) has these fields:
  - `tree : Code Value`: the body's tree, with its calls left open;
  - `entry : Assertion`: what the signature gives at entry;
  - `exit : Account → Value → Out → Assertion`;
  - `thread`.
- `Spec Out = Run Out → Type (𝓁+2)` (`Spec.antt:52-53`): **any predicate on the run**.
- Two kinds of triple:
  - `triple fold pre run post` = `Triple {thread; fold} (run.entry ∗ pre) run.tree (leaves run post)` (`Spec.antt:74-77`). It leaves the account unchanged.
  - `changes` (`:66-70`): a triple whose postcondition binds the new account.
- `partially = {fold = partial_fold; waits_below = 0; alive = below 0}` and `totally m = partially{fold = total_fold m}` (`Spec.antt:35-40`).
- `owing_from` (`Spec.antt:79-84`): "A lock level is an ordinary precondition". Partial code requires `t.owes ≡ []`. Total code at level `l+1` requires `AllFrom (suc level) t.owes`.
- `Export` (`Spec.antt:102-110`), `HasSpec tree x` (`:118-126`): the tree satisfies the spec at every input `a : x.In`.

### 1.2 Rows
- `Row` (`L/ownership/src/Formula.antt:137-144`) has these fields:
  - `Ghost : Type 𝓁`: what the caller picks, including higher-ranked lifetimes;
  - `claim : Ghost → Claim`: the thread and the `Fold`;
  - `parameters`, `result : Concrete`;
  - `pre : Ghost → List Value → Formula`;
  - `post : Ghost → Value → Formula`.
- `Meets tree row` (`L/specs/src/Contract.antt:74-79`) means: for every ghost `z` and typed arguments, `Triple (claim z) (mean (pre z args)) (tree args result) (λv. HasType result v ∧ mean (post z v))`.
- **Call rule.** `the_logic` lets a call use any `Declared` row (`Contract.antt:61-71`, `CallGhost :47-49`): "A call may use any row that is declared for the callee. No proof sees the callee's tree."
- `GivesRow x row` (`Spec.antt:128-132`): every tree that has the spec meets the row.
- `FollowsFromRow` (`:134-138`) is the converse.
- `Specs.rows_follow` (`:158-159`): "Nothing can be listed unless a spec implies it" (`:151`).
- `predicates` (`:161`) hold the non-triple conjuncts, such as `terminates`.

### 1.3 From a header to rows (`L/specs/src/Forms/Header.antt`, `Forms/Picking.antt`)
- `Signature` (`Header.antt:41-54`) has these fields:
  - `bounds`;
  - `permissions : Option Permissions`: exit and IO beyond the spec;
  - `parameters`, `result`;
  - `In`: argument models, lifetimes, ghosts;
  - `Out`: models of the result and of each `x.new`;
  - `arguments`, `during`;
  - **`entry`, `exit`: the ownership that the types give.**
- The conjuncts of a spec (`Header.antt:59-69`) are `a_triple`, `a_change` (binds the account) and `a_predicate` (no logic).
- `requires_ensures pre post = a_triple Unit (λ_ _. partially) …` (`:71-73`). This is the literal desugaring of `requires`/`ensures`.
- `all_conjuncts` (`:88-92`): "A spec with no triple gets `partial ⊤ run ⊤`."
- `says` (`:95-108`) is the meaning of a list of conjuncts as a `Spec`. It is a **product**.
- `contract_of` (`:141-148`): row precondition = `s.entry ⋆ pre`, postcondition = `∃o. s.exit ⋆ post`. So **the frame (what types own) is fixed by the signature** and conjoined to the clauses.
- `row_for s c = allowed s.permissions (provided s.bounds (row_of c))` (`:215-223`). Bounds and permissions wrap the row.
- `RowsOf` (`:225-233`) takes one row per triple index (`triple_at`, `:191-192`).
- `Picking.Contract` (`Picking.antt:23-35`) has `Ghost`, `arguments`, `fold`, `during`, `Suits` and `pre`/`post`. `row_of` (`:44-53`) adds a lifetime token and the thread (`frunning`).

### 1.4 The source-level description (`L/descriptions/src/`)
- **`Written`** (`Callable.antt:42-47`) holds the clauses as the source has them, typed by each parameter's `T.Value`:
  - `requires`, `ensures : ThisCall → Over params …`;
  - `total_if`;
  - `allows : ThisCall → Over params Effects`.
- **`Stated`** (`Callable.antt:50-59`) holds the same over raw `Model`s:
  - `Requires : ThisCall → Model → Type`;
  - `Ensures : ThisCall → Model → Model → Type`;
  - `IsTotal`, `Allows`, `lifetimes`, `outlives`.
- `callable` (`:84-111`) turns `Written` into `Stated` by decoding each model with `T.decode this.ends` (`SourceType`, `L/ownership/src/Source.antt:26-29`).
- `Callable` (`:62-68`) holds the receiver, parameters, result, `Ghost`, `stated` and `starred`.
- **`clauses_at it wanted floor`** (`Callable.antt:142-157`) is the key step. The *clause-level* precondition the caller must show is:
  ```
  Requires m π = it.Requires (this π) m
              × (wanted.is_total ≡ true → it.IsTotal (this π) m)
              × AreCovered (it.Allows (this π) m) wanted.may
              × AllOutlive it.outlives
  Ensures m r π = it.Ensures (this π) m r
  needs = needs_for wanted floor
  ```
  Here `Wanted` = `{is_total; may}` (`L/descriptions/src/Calls.antt:47-50`) is what the caller asks for. `needs_for` (`Calls.antt:74-81`) puts a measure in the fold iff total, and sets `waits_below = suc floor.level`.
- `header_for` (`L/descriptions/src/Clauses.antt:87-102`) emits one `a_triple` with these parts:
  - pre = `fobservation (Requires m)` (⋆ `starred.pre`);
  - post = `fobservation (Ensures m r)` (⋆ `starred.post`);
  - frame = `typed_signature.entry/exit` (`:72-85`).

  `fobservation` is a pure, observed fact [INFERENCE: persistent/pure; see `observed_*` lemmas used in `Proofs/Refinement.antt:65`].
- `row_at c wanted floor = row_of (contract_at (header_at c wanted floor) 0)` (`Callable.antt:164-165`).
- `FunctionContract` (`L/descriptions/src/Function.antt:199-205`) holds `id`, `is_confined`, `Generics` and `at_generics : Declarations → Generics → Instance{generic_args; constraints; callable}`.
- `spec_at` (`:216-225`) adds `bounds = bounds_at … constraints` and `permissions = permissions_if is_confined`.
- **The offers, i.e. what a function exports:**
  - `ranked_offer` (`:238-240`): one row per `(wanted, floor)` that is high enough above the rank;
  - `partial_offer` (`:243-246`): partial only, needs no rank, so it can be assumed around a cycle;
  - `cycle_offer` (`:286-289`): with a decreasing `Size` (`:255-258`), which must not read last values (`is_settled`).
- **No contract names a measure.** The link ranks functions above their callees, and functions in a cycle share a rank (`L/statements/README.md:17`; `L/descriptions/src/Mode.antt:6-7,202-215`).

### 1.5 Desugaring table (authoritative doc: `C/proving/statements/README.md:115-130`)
| Source | Spec |
|---|---|
| nothing | `partial any_effects ⊤ run ⊤` |
| `requires P` / `ensures Q` | `partial any_effects P run Q` |
| + `panics_only_if K` | `partial (panics_only_if K) P run Q` |
| + `total_if T` | `total_if T (panics_only_if K) P run Q` |
| `#[never_panics]` | `K` = "some bound's method may panic" (`⊥` with no bounds) |
| `#[total]` | that, and `T` = "every bound's method ends" (`⊤` with no bounds) |
| `ghost x: {X}` | `(x : X) → …` around the whole spec |
| `requires*`/`ensures*` | the same triples, of `owning A B run` |
| `requires io` / `always io` / `ensures io` | **starred** clauses that own the log of system calls |

- The logic README gives a second, equivalent reading: "The plain clauses are sugar for `partial allows requires run ensures × total allows (requires × total_if) run ensures`, and one proof serves both" (`L/statements/README.md:8`). That matches `clauses_at`'s `is_total → IsTotal`.
- `#[unconfined]` "is part of the signature", not of the spec (`C/proving/statements/README.md:182`, table "Words that aren't a spec"). It is represented by `permissions_if false = some usual_permissions` (`Function.antt:207-209`). A row then sits under `permitted p` (`Header.antt:215-216`), and callers discharge it with `Declared.by_permission` + `Granted p` (`L/ownership/src/Stored/Setting.antt:147-150`).
- Named clauses (`ensures sum {…}`) become fields of an AnTT **record type**. The first unnamed `ensures` is `value` (`C/proving/statements/src/clauses.rt:236-246`; `C/proving/descriptions/src/clauses.rt:349-361`). A single unnamed clause is the bare proposition.
- Several `requires` clauses combine the same way. They are a product, so renaming a clause changes the type but not the meaning; callers' proofs that cite `.ensures.sum` break [INFERENCE].

### 1.6 How effects, panics, termination and locks are represented
- **`Fold`** (`L/triples/src/Fold.antt:19-27`): `may_abort`, `only : Option (Builtin → Bool)`, `measure : Option Measure`, `runs_on`.
  - `partial_fold` (`:29-30`) has no measure.
  - `total_fold m` (`:32-33`) has one.
  - `allowing may` (`:46-47`) sets `only` and decides panics.
  - `IsTotal` (`:89-90`): a measure and not `runs_on`.
  - `Includes outer inner` (`:77-81`): inner's operations ⊆ outer's.
  - `CanFall` (`:107-108`): the callee's measure is smaller.
- **Effects / limits.**
  - `Effects = Builtin → Type 𝓁` (`L/descriptions/src/Mode.antt:85-86`).
  - `panics_only_if` (`:93-94`) limits only `abort user_abort`.
  - `DoesNoMore callee caller` (`:159-161`): the callee does only what the caller allows, ignoring the free (unbannable) operations `IsFree` (`L/specs/src/Termination.antt:36-37`).
  - Module-wide `Allowance`s are listed in `specs/Allows.antt` (`Mode.antt:114-156`).
  - Atomics, reserving room, and stack/table/type overflow can't be banned (`rattle/logic/README.md:166`).
- **Panics.** A panic is the operation `abort user_abort`, banned via the fold's `may_abort`. `#[never_panics]` = `panics_only_if (bounds-panic)`.
- **Termination.**
  - `total` = a measure in the fold. Measures come from **ranks** at the link (`Function.antt:238-240,278-289`; `Mode.antt:200-215`).
  - The theorem that a total call *returns* holds only if every declared row gives a total row's precondition (`L/contracts/src/Returning.antt:60-69`).
  - `returns m` (`Termination.antt:72-73`) is `total_fold` with `may_abort = false`.
- **Lock levels.**
  - A precondition on the thread's debts (`Spec.antt:79-84`).
  - Clause-visible as `this-call.lock_limit` (`ThisCall`, `Calls.antt:133-140`; `call_at`, `Callable.antt:133-139` sets `lock_limit = suc floor.level`).
  - `IsBelow` does **not** compare levels (`Mode.antt:38-39`).
  - Account-binding triples (`partial_triple`, `total_triple`, `acquiring`, `releasing`) are `a_change`/`Changing` rows, offered separately (claim `by_changing`, `L/generated/src/Linking.antt:46-49`; README `C/proving/statements/README.md:151-163`).
- **IO.**
  - `io` clauses are starred clauses owning session 0 of the log (`rattle/logic/README.md:31`).
  - A function with a plain contract and an IO one has a second contract at index `second_contract = 3` (`L/generated/src/Linking.antt:51-53`).
  - The design is "a placeholder" (`rattle/logic/README.md:122`, "Contracts about IO").
- **Thread locals alive** are the `Floor.alive` / `finds_alive` constraint (`Function.antt:61-62`). They are inferred from the MIR unless `total_if` names `AreAlive` (`C/proving/statements/README.md:477`).
- **`&mut`.** A clause sees `x.old` (at the call) and `x.new` (the last value when the borrow ends) (`D/REFERENCE.md:153`).
  - In the logic this is `Ends = ℕ → Model`, "the last value of each ghost name" (`L/ownership/src/Ends.antt:9-11`), passed as `ThisCall.ends`.
  - "A `&mut` has a ghost name that tracks its value. Its lender learns the last value, with no prophecy" (`rattle/logic/README.md:37`).
  - "A condition binds the parameters itself, since a `&mut`'s last value is known only within a triple" (`L/descriptions/src/Spec.antt:44`).
  - **A precondition can mention `x.new`, which can make the contract empty** (`D/THREAT_MODEL_DETAILS.md`, "Contracts that mislead").
- **Universe levels.** "The logic is generic in a universe level … all crates link at one level. An item with further levels is proved once for all of them" (`rattle/logic/README.md:43`; levels rules `C/proving/statements/README.md:310-324`).

---

## 2. Existing notions of weakening, consequence and refinement (exact statements)

### 2.1 Triple-level consequence and frame (separation logic)
- `strengthen : P' ⊢ P → Triple c P t Q → Triple c P' t Q` (`L/specs/src/Proofs/SepTriple.antt:30-34`).
- `frame_shift F : Triple c P t Φ → (∀a. Φ a ∗ F ⊢ shift (Q a)) → Triple c (P ∗ F) t Q` (`:94-104`): "The frame rule and the rule of consequence, with a ghost step at the end."
- `weaken : Triple c P t Φ → (∀a. Φ a ⊢ Q a) → Triple c P t Q` (`:109-113`).

These are used *inside* proofs. They act on triples, not on `Declared` rows.

### 2.2 Row-level weakening (the general semantic criterion)
From `L/specs/src/Weakening.antt`:
- Header comment (`:4-7`): "Using a function at a spec that its declared ones imply: as a witness, in a `dyn` or as a pointer. `Declared` is part of what formulas mean, so it can't ask whether one formula implies another. Instead a crate lists its weakenings as data, and its theorem proves them."
- `ClaimsLess weak strong` (`:24-27`) has three fields:
  - `includes : Includes weak strong`: strong's operations ⊆ weak's;
  - `decreases`: anything strong can call, weak can;
  - `is_total : IsTotal weak → IsTotal strong`.
- `Weakening {Case; Index : Case → Type 0; stronger : (c) → Index c → Row; weaker : Case → Row}` (`:29-34`). "Each call may use a different one of the stronger rows."
- `Substitute stronger weaker z` (`:37-43`) has three fields:
  - `picked : stronger.Ghost`;
  - `same_call`: the same parameters, result and thread;
  - `claims_less`.
- `substituted` (`:47-50`) = `∃u. mean(stronger.pre u.picked args) ∗ ∀v. step_to (world emp) (mean(stronger.post u.picked v)) (mean(weaker.post z v))`.
- **`Implies Index stronger weaker`** (`:52-56`) = `∀ z args. mean(weaker.pre z args) ⇛ ∃i. substituted (stronger i) weaker z args`. "It takes only ghost steps, so it can't rest on a call or on another weakening."
- `IsSound w` (`:58-59`), `MayWeaken w` (`:62-63`): the program lists the weakening in `S.interface.Weakens`.
- Table rule `Declared.by_weakening Index stronger s : Weakens Index stronger s → (∀i. Declared f (stronger i)) → Declared f s` (`L/ownership/src/Stored/Setting.antt:151-154`). `Weakens` is declared at `L/ownership/src/Formula.antt:174` ("Any function that has all of some rows has another").
- Link-time obligation: `WeakeningsAreSound` (`L/contracts/src/Weakening.antt:17-21`). Use it via `weakened` (`:25-29`).
- Crate-level data: `ProvedWeakening {id; weakening; proof : … → IsSound (weakening …)}` (`L/statements/src/Linking/Crates.antt:74-77`). `CrateProofs.weakenings` (`:97`). `Contents.weakenings` must be `MayWeaken` (`L/descriptions/src/Crate.antt:154-155`).
- Limitation: "A weakening's proof can't open the crate's own types" (`L/statements/README.md:59`).

**Implication.** `Implies` is the *full semantic* row refinement:
- the old precondition, by a ghost update, yields **some** new row's precondition and a framed residue;
- that residue turns the new postcondition into the old one by a ghost step;
- the fold must claim no more.

It quantifies over `z : weaker.Ghost`, which includes the argument models, because `Caller c` holds `picked : c.Ghost` and `c.Ghost = s.In × Ghost` (`Header.antt:141-148`). So the new ghost can depend on the arguments.

### 2.3 The built-in `consequence` weakening (classic consequence, used by every program)
From `L/descriptions/src/Linking/Refinement.antt`. Its header comment (`:4-5`): "Two weakenings that every program has. Code has any contract that follows from its own, and may drop a bound that is shown."
- `Demands code` (`:35-41`): the weaker contract's `parameters`, `result` and `during` relate by `Subtype` / `⊑` to the code's. With identical signatures this is reflexivity.
- **`Restating`** (`:43-62`). Its fields:
  - `receiver`, `parameters`, `result`;
  - `Index`, `Strong i`, `strong : (i) → Strong i → Clauses`;
  - `starred : Option ((i) → Starred (Strong i))`, with the comment **"The weaker contract has the same starred clauses"**;
  - `Weak`, `which : Weak → Index`, `pick : (g : Weak) → Strong (which g)`, `demands`;
  - `Requires : Weak → Model → Ends → Type`, `Ensures : Weak → Model → Model → Ends → Type`;
  - **`follows : ∀ g m π. Requires g m π → (strong (which g) (pick g)).Requires m π × (∀ r. (strong …).Ensures m r π → Ensures g m r π)`**.
- `weak_contract` (`:72-89`) reuses **the strong contract's `needs`** (`:78`), i.e. the same `Fold`, measure and lock floor.
- `Descent` (`:93-104`): a total triple at a shallower depth serves a caller of any measure.
- `Supposition` (`:118-125`): a triple whose precondition implies `Holds` is needed only then.
- `Consequence = Restating ⊎ Descent ⊎ Supposition` (`:131-132`). The weakening `consequence` (`:149-155`) is listed for every program by `has_consequence` (`:160-161`) and is in `builtin_uses`/weakenings (`L/descriptions/src/Linking/Builtins.antt:64,72`).
- Soundness: `consequence_is_sound : IsSound consequence` (`L/statements/src/Proofs/Refinement.antt:354-364`).
- **`discharging`** (`Refinement.antt:208-249`) has these steps (`Step`):
  - `suppose`, `use_given`, `use_supposed`, `use_facts`: drop a bound or fact that is shown;
  - `assume_more`: assume weaker lifetime-outlives pairs (`Assumed`, `:201-206`);
  - **`forget_marks`**: weaken to `unmarked c Less More` (`:191-198`). That contract has `Ensures = Less` (`IsKept`: old ensures implies `Less`), `IsTotal = ⊥` and a wider `Allows = More` (`IsWider`). "It may run forever or do more, and it ensures only this much."

### 2.4 The clause-level form used for coercions (`L/statements/src/Proofs/Refinement.antt`)
Header comment (`:4`): "Code that has one contract has any that follows from it, so it can go behind a pointer of that type."
```
record Follows (code type : Stated) (this : ThisCall) (m : Model) where      -- :74-78
  requires : code.Requires this m
  ensures  : (result : Model) → code.Ensures this m result → type.Ensures this m result
  is_total : type.IsTotal this m → code.IsTotal this m
  allowed  : DoesNoMore (code.Allows this m) (type.Allows this m)

FollowsAt c d pick g this =                                                  -- :169-171
  (m : Model) → (d.stated g).Requires this m → Follows (c.stated (pick g)) (d.stated g) this m

record Serves (within during) (code type : Stated) where                      -- :81-87
  takes : Subtype type.parameters code.parameters
  gives : Subtype code.result type.result
  lasts : … lifetimes …
  outlives : AllOutlive type.outlives → AllOutlive code.outlives
```
- `restating` (`:101-145`) builds a `Restating` from `Serves`-like facts and `Follows` at `call_at wanted floor π`. It also packs `IsTotal` and the limit into the `clauses_at` requires, via `covered_too` for `allowed`.
- Uses of this machinery:
  - `finds_refined`, `finds_partly_refined`, `finds_served` (`:500-528`);
  - function-pointer coercion, `fitted_code` (`L/checker/src/Meaning/Pointers.antt:640-700`);
  - `dyn` hiding (`L/checker/src/Proofs/Steps/Dyns/Hiding.antt:244`, `HiddenFutures.antt:115`);
  - generic methods' `promising_less` (`L/checker/src/Generics/GenericRules.antt:170-195`);
  - `Unpromised.antt:45`;
  - `Ending.antt` and `Opening.antt` in `L/statements/src/Proofs/`.

### 2.5 Other "contract A gives contract B" mechanisms
| Mechanism | Where | What it relates |
|---|---|---|
| Trait impl vs trait | `C/proving/statements/README.md:195`, `L/statements/README.md:15` | "A method's clauses are its trait's, and an impl adds only when it ends and what it does." No refinement check: the impl gets the trait's contract at its members. An impl's spec must have "other two conditions [that] compute to its trait's" (`C/…/README.md`, "What a call may do"). |
| Inherited default | `InheritedGoal` `L/descriptions/src/Linking/Goals.antt:96-110` | "Any body with the default's spec has this one." |
| Generic method's ensures vs default members | `METHOD_weakens` law (`C/proving/proof-terms/src/callees/generic/given.rt:121-139`; README `:285`) | The clause holds at the defaults. Uses `promising_less`/`Follows`. |
| `spec defaults { proof }` | `C/proving/statements/src/functions/guarantees.rt:425-450` (law `KeepsDefaults`); `rattle/library/core/README.md:24` | A proof that `total_if`/`panics_only_if` give all that `#[total]` would. A source-level refinement lemma between clauses and a mark. |
| Closures / `Unconditional` | `C/proving/statements/README.md:583,587` | `F: Unconditional` ⇒ `F-FnMut.pre` always holds; a fn passed by name is a closure with that fn's contract. |
| `dyn` / fn pointer | `C/…/README.md`, "A trait's methods", "Total calls through a `dyn`", "Total function pointers" | Coercion goal `IsCarried F`. `CallsEnd`/`DropEnds` (`Calls.antt:168-179`). The `dyn` contract is part of the type name. |
| `asm fn` | `Implements` `L/assembly/src/Body.antt:197-209`; `rattle/logic/assembly/README.md` | Code and reference meet **one contract that allows one answer** (`is_only`). Callers see only the contract. |
| Foreign functions | `Keeps`/`Promises` `L/foreign/src/Verified.antt:44-59` | Foreign trees are proved, by hypothesis, to `Meets` **every row** of the offers (ranked ∪ partial), "not their whole specs" (`rattle/logic/README.md:177`). |
| Hand-written further specs | `CrateProofs.more_specs` "Further specs of those functions, written by hand" (`L/statements/src/Linking/Crates.antt:91-94`) | Extra `RankedFunction` offers at other indexes for the same body. `RankedFunction.index` "Which of the function's offers this is. Its contract is 0" (`L/descriptions/src/Linking/Crates.antt:39-51`). Indexes: 0 contract, 1 rows, 2 changing, 3 IO (`second_contract`), 4 written spec (`L/generated/src/Linking.antt:52-70`; `L/glue/src/Linking.antt:86-102`). |
| Pinning a program's claim | `rattle/tests/programs/allowing/frugal/proofs/Guarantee.antt` | `its_claim : main-guarantee ≡ λ_. … := refl`. Recommended in `D/THREAT_MODEL_DETAILS.md` ("Checking what a contract says") for a program. |
| `f-contract` as an AnTT term | `D/BY_HAND.md:190` | `Rattle.CRATE.contracts.f-contract : FunctionContract` for `pub` items, trait methods and `main`; else `Rattle.CRATE.crate.contracts`. |

**Answer to Q4.** There is no user-facing clause "f's exported spec implies S". The closest pieces are:
- (i) `Weakening.Implies` / `consequence` (`Restating`) as AnTT data plus a soundness proof;
- (ii) `Follows`/`FollowsAt` between two `Stated`s;
- (iii) `more_specs` to export an extra spec for the same body;
- (iv) `refl`-pinning of `main-guarantee`;
- (v) `asm fn`'s `Implements`, which checks *two* implementations against one frozen contract.

You can state "C_new refines C_old" for a function `f` today in AnTT, using the generated `f-contract` terms from two builds:
```
∀ D g κ. let c = (new.f-contract.at_generics D g).callable ; d = (old…).callable ;
          ∀ pick-ghost, this, m. FollowsAt c d pick gd this
```
plus `Serves` and equality of `starred`, `receiver`, `parameters` and `result` [INFERENCE: that the two crates' `Generics` types are equal is needed to even state it; see §3.4].

---

## 3. When does C_new refine C_old? (identical Rust signature)

### 3.1 The core criterion, justified by the logic
For callers using the plain-clause contract (row 0), C_new refines C_old **if the following hold for every generic instance, every `Wanted` (total or not; allowed operations `may`), every `Floor`, every ghost `g_old`, every argument model `m`, and every `π : Ends`**. A chosen `pick : Ghost_old → Ghost_new` (`Restating.pick`) is fixed in advance.
- **R1 (requires):** `Req_old(this π) m → Req_new(this π) m`.
- **R2 (ensures):** `Req_old m → ∀r. Ens_new m r → Ens_old m r`. The old requires is available, because `follows` takes `Requires g m π` before both conjuncts (`Refinement.antt:59-62`).
- **R3 (totality):** `Req_old m → (IsTotal_old → IsTotal_new)` (`Follows.is_total`). Through `clauses_at` this is part of R1 when `wanted.is_total`.
- **R4 (effects):** `Req_old m → DoesNoMore Allows_new Allows_old` (`Follows.allowed`). Through `clauses_at` it is `AreCovered … wanted.may` (`Callable.antt:153-154`).
- **R5 (lifetimes):** `AllOutlive old.outlives → AllOutlive new.outlives` (`Serves.outlives`).
- **R6 (frames):** `Subtype` of the parameter/result `Name`s (`Demands`/`Serves`). With identical signature types and unchanged type definitions this is `sub_refl`.

Why this is enough:
- `consequence_is_sound` turns such a `Restating` into `Implies` (row level).
- `by_weakening` turns `Implies` into `Declared f row_old` from `Declared f row_new`.
- Every call rule consumes only `Declared` rows (`Contract.antt:61-71`).

**So the classic reduction over clause-level values is justified, with these caveats:**
- **Quantification is over raw `Model`s and `Ends`, not over the decoded source values.** Clause values like `x.now`, `x.old`, `x.new` and `result` are `T.decode π m` (`Callable.antt:104-108`). Over models, every value of the AnTT type counts: "A type has more values in a clause than in a program. A `u8` field may be any number … A struct's values also ignore its invariant" (`D/THREAT_MODEL_DETAILS.md`, "Contracts that mislead", rarer list). So an SMT/AnTT check of R1/R2 **must not assume type invariants or ranges** unless a clause states them. This is sound, possibly incomplete.
- **`this-call` is universally quantified.** Clauses may read `this.lock_limit`, `this.alive`, `this.depth` and `this.ends`. R1–R4 must hold for all of them, or for those reachable via `call_at`.
- **`π` is shared between pre and post.** `x.new` is a universally quantified constant in *both*. It is not existential and not "after". Treat `x.new` as a free variable bound once per call.
- **`pick` depends only on the old ghost (and `Regions`)**, not on the argument models, in `Restating` (`pick : (g : Weak) → Strong (which g)`). If the new ghost must be computed from argument values, use `Index`/`which` or fall back to `Weakening.Implies`, where `picked` may depend on `z`, which includes the models.
- **Several old triples:** each old row must be derived. **Several new triples:** `Index` lets each call choose a different new row (`which g`).

### 3.2 Extra conditions, by feature
| Feature | How it is represented | What refinement additionally needs |
|---|---|---|
| `&mut` (`x.old`, `x.new`) | `Ends`; `x.new` in `π` (`L/ownership/src/Ends.antt:9-11`) | Nothing beyond §3.1 if both are plain clauses: `π` is quantified. **Starred** clauses can't see last values except in `ensures io` (`C/…/README.md:127,144`). `Size` must not read last values (`Function.antt:255-258`). A `.new` in an old precondition can make C_old empty, so "refines" is vacuous: flag it. |
| Ownership / frames | `Signature.entry/exit` from types (`Clauses.antt:72-85`); `contract_of` conjoins them (`Header.antt:141-148`) | Fixed by the signature *and* by each type's `Owns`/`Model`/definition, including private fields (`C/…/README.md`, "Fields and methods whose types have ghost parameters", "Hidden parts"). If a type definition changed, the frames differ and `Restating` needs `Subtype` facts. Otherwise use `Implies`. |
| Starred clauses (`requires*`/`ensures*`) | `Starred` (`Clauses.antt:56-58`) | `Restating` requires them **identical** (`Refinement.antt:51,64-70`). Any change needs `Implies` (a separation-logic entailment with ghost update). Cannot be reduced to pure implication. |
| IO clauses | starred, own the log; second contract at index 3 | As starred. `always io` holds after each call, so weakening it is not a pure post-implication. Outside `main`, a missing `always io` "allows any IO" (`D/THREAT_MODEL_DETAILS.md`, "Some claims cover less"). |
| Effects / limits | `Allows` in `Stated`; `Wanted.may`; `Fold.only` | R4. Limits are anti-monotone across rows: "only if every declared row gives one within the limit" (`rattle/logic/README.md:167`). A limited caller can't use a row whose fold is fixed and unlimited (`:171`). |
| Panics | `panics_only_if K` → `Allows` on `abort user_abort` | R4 with `K_new ⊆ K_old` under `Req_old`. `#[never_panics]` K refers to the bounds' methods (`bounds-panic`). |
| Termination / `#[total]` | `IsTotal` + measure in `Fold`; ranks at the link | R3. Measures are **not** in contracts, so a refinement can't be stated about them. A new body that adds a call into a cycle with its caller turns `lower_rank` into `same_rank` (`rank_for`, `L/descriptions/src/Use.antt:89-92`). The caller then needs a `Size` (`cycle_offer`): a body change becomes a caller-visible obligation change [INFERENCE from `offer_at`, `L/generated/src/Linking.antt:55-58`]. Termination adequacy needs **every declared row** to give a total row's precondition (`Returning.antt:66-69`, `rattle/logic/README.md:141`). |
| Lock levels | precondition on `t.owes` (`Spec.antt:79-84`); `this-call.lock_limit` | Pure clause facts about `lock_limit`, so covered by R1–R3 with `this` quantified. Account-binding triples (`a_change`, `acquiring`, `releasing`) are **not** covered by `Restating` (needs `Implies` over `Changing` rows; the dyn/fn-pointer path drops them, `rattle/logic/README.md:178`). A contradictory account precondition makes any body meet it (`L/statements/README.md:77`). |
| Permissions `#[unconfined]` | `Signature.permissions`, `permitted p row`, `by_permission` | Not in `Restating`; it is a signature-level change. Confined→unconfined is a **weaker guarantee**: callers must now produce `Granted p`. Unconfined→confined is stronger. |
| Generic bounds | `Instance.constraints` → `bounds_at` → `provided bounds row` (`L/specs/src/Bounds.antt:24-26`) | Compare at each instance. Removing a bound is a relaxed precondition, discharged by the `discharging` steps. Adding one is stronger. `#[total]` on generic code means "if the bounds' methods end" (`bounds-end`). Implied bounds count (`D/THREAT_MODEL_DETAILS.md`). |
| Ghost parameters | `Callable.Ghost = Regions × Ghost` | Provide `pick : Ghost_old → Ghost_new` (Restating) or an argument-dependent `picked` (Implies). Added ghost params with no derivable value block refinement. |
| Universe levels | one logic level; extra item levels; instances | The link instantiates every level used (`rattle/logic/README.md:43`). Compare per level, or prove level-polymorphically. Changing an item's level parameters is a signature change. Clauses are lifted (`Raised`/`Trivial`, `C/proving/statements/src/clauses.rt:225-234`). |
| Type models (`impl Model`) | `SourceType.decode : Ends → Model → Value` | `Stated` lives over raw `Model`, so R1/R2 are well-typed even if `T.Value` changes. But both decodes must be used, and equality in the old vocabulary may not map to the new one. If `Owns`/definition changes, the frames change (row above). Facts and invariants are not assumed in contracts ("No contract depends on it", `C/…/README.md`, "A type's facts"). |
| Named clauses | record type of named fields | Semantically irrelevant (a product), but callers' and proofs' field names are API. Classify as "equivalent, renamed" [INFERENCE]. |
| Constants in clauses | `types.LIMIT` = the code's value | "editing that constant changes each claim that cites it, with no edit to a contract" (`D/THREAT_MODEL_DETAILS.md`, "Contracts that mislead"). The diff must expand constants and spec definitions transitively. |
| Thread locals alive | inferred from MIR unless `total_if` uses `AreAlive` | Body-dependent part of the contract (`C/…/README.md:477`). An implementation swap can add an `alive` requirement, which strengthens the precondition of total calls. |
| Returned `impl Trait` | "stated as if its header wrote the real type" (`C/…/README.md:295`) | A body-dependent contract. Swapping the hidden type changes contracts. |
| `ThisTarget` | every contract takes it as an instance | Compare for all targets, unless the crate pins 64-bit (`C/…/README.md`, "A `usize`'s width"). |
| `fn` passed by name / `Unconditional` | `pre`/`post` are the fn's requires/ensures, not seeing `this-call` | Adding *any* `requires` (even ⊤-valued) breaks `Unconditional` callers (`C/…/README.md:587+`). That is a syntactic rule, not a semantic one. |
| Non-triple conjuncts (`terminates run`, `a_predicate`) | `Specs.predicates` | No caller can use them (`rattle/logic/README.md:179`; `C/…/README.md:17`). Changing them changes the crate theorem, not caller obligations. |

### 3.3 Refinement is per row, but some theorems quantify over all declared rows
`AlwaysReturns` (`Returning.antt:143-147`) and the limit theorem (`rattle/logic/README.md:167`) require that **every** declared row is no weaker than a total, limited row at the call's arguments.
- A C_new that adds a declared row with a weaker precondition (e.g. a new partial triple usable without `total_if`) can refine C_old row-wise but **voids** these guarantees.
- Rows obtained by `by_weakening` are fine (`declared_suits`, `Returning.antt:79-95`).
- The diff tool should report "added/removed declared rows" separately from per-row refinement.

### 3.4 What prevents stating the relation directly today
- **The link needs equality of uses.** `ChecksFor`/`CrateChecks` (`L/statements/src/Linking/Crates.antt:219-232`, "every use and export is found … `refl` proves it").
  - Caller goals cite `offered reach id index offer` (`L/descriptions/src/Use.antt:71`), with the *callee's* `FunctionContract` inside `offer`.
  - The caller's proof is a function of `UsesHold … uses` ⇒ `IsOffered markers id offer rank` (`Use.antt:118-121,137-138`). So it is parametric in "these rows are Declared".
  - **A bridge is therefore possible in principle:** from `IsOffered(new)`, `MayWeaken consequence` and a `Restating` proof, derive `IsOffered(old)`. The current link does not do this; it matches by `refl` [INFERENCE: such a bridge requires a new Use kind or changing `ChecksFor`].
- **`Generics` type.** `FunctionContract.Generics : Type (𝓁+1)` is per contract. Two revisions' contracts are comparable only at a common instance (same `generic_args`). With identical signatures they should coincide definitionally [INFERENCE].
- **The proof can't open the crate's own types** (`L/statements/README.md:59`). A weakening that needs a type's private definition can't be listed as a crate weakening.

---

## 4. Axioms, trusted assumptions, `proved = False`, `unproved`, foreign functions

- **Axioms in proofs.**
  - A rule's `axioms = [...]` (only `Prim.Axiom.lem` / `ac` or a `rattle_logic` library's) (`D/REFERENCE.md:383-395`).
  - "Each crate above this one has to list those too … The verdict prints each one's name and type, and writes that list to `NAME.verdict.axioms`" (`:393`).
  - It prints "all that the program lists, whether or not a proof uses them" (`D/THREAT_MODEL_DETAILS.md`, "With axioms in proofs").
  - Our logic, library and compiler use none.
- **Where the list is computed.**
  - `C/proving/prover/src/verdict.rt:64-126`: `check_program` gets `axioms` from `self.check_generated(project)` (line 108), i.e. AnTT's report of accepted axioms. It stores them in `Verdict.axioms` (`:47-59`, ghost `was_checked` mentions `axioms`).
  - `C/cli/rattle/src/proofs.rt` `verdict` (`:513-547`) calls `prover.describe_axioms(verdict.axioms())` and `list_axioms` (`:603-611`, writes `NAME.verdict.axioms` and prints a note).
  - `C/antt-facade/src/axioms.rs:24-60`: `accept_axiom`, `describe_axioms`, where `Prim.Axiom` is "antt itself".
- **Foreign functions.**
  - "Each foreign function's contract becomes an axiom" (`D/THREAT_MODEL.md:45`).
  - `conditional_verdict` (`C/cli/rattle/src/proofs.rt:582-596`) uses `prover.check_assuming`.
  - In the logic: `IsVerifiedBeside` and a generated record `Axioms` of `Keeps` per foreign function (`L/foreign/src/Verified.antt:4-8,50-76`).
  - "An axiom is printed as its source spells it, under its type and the definitions that it relies on" (`D/THREAT_MODEL_DETAILS.md`, "With foreign code").
  - "A safe function with no clause is still assumed to be safe at any arguments … and not to exit."
  - A foreign function's limit is also assumed (`C/…/README.md`, "What a call may do").
- **`extern "Rattle"`** with no proved body and `unproved` modules: a library's proofs assume them. "A program that needs one of those fails to build, unless it is foreign and the program lists it as an axiom" (`D/THREAT_MODEL_DETAILS.md`, "Known holes").
- **`unproved`** (`D/REFERENCE.md:72`): modules that the theorem leaves out. "A program that needs the rest at run time gets no verdict."
- **`proved = False`** (`D/REFERENCE.md:48`): skips proofs of it and the crates below. "Nothing is guaranteed, even of safe code, and a proved crate can't depend on it."
- **Other verdict notes:** changed limits, processor/AVX-512 (`proofs.rt` `note_limits`, `note_processor`), small stack.
- **Trusted base relevant to semantics** (`D/THREAT_MODEL_DETAILS.md`, "What is trusted"): "How the compiler reads a contract", "MIR's semantics, and the statements of the theorems". Also the logic's definitions, which the compiler refuses to change (`rattle/logic/README.md`, "The compiler refuses any other text of the logic").
- **Program claim.** `RattleGuarantees.Guarantee.Claim` = `{always; ensures; may_panic; total; detaches; limit}` (`L/guarantees/src/Guarantee.antt:39-49`). Only `main`'s contract reaches the machine. Other contracts are in the crate theorem.

---

## 5. Distinctions in Rattle's terms

| Notion | Rattle meaning | Where |
|---|---|---|
| **Equal specs (syntactic)** | Same `FunctionContract` term up to AnTT definitional equality. This is what the link checks (`refl`). | `L/statements/src/Linking/Crates.antt:219-232` |
| **Equal proof obligations** | Same `GoalOf` = `Goal uses mir f size` = ∀ Basics, Budget, generics: `UsesHold uses → AreMet constraints → MayRoam f → Implements mir args (row_at callable wanted floor)`. It depends on the contract **and** the body's `uses` (callee contracts, types, statics), the MIR, size and rank. | `L/descriptions/src/Linking/Goals.antt:82-94`; `L/generated/src/Linking.antt:174-177`; `L/specs/src/Crate.antt:36-37` |
| **Preserved guarantees (to callers)** | Every old row is `Declared` given the new rows: `Weakening.Implies` (semantic), or the special case `Restating`/`Follows` (pure clauses, same starred clauses, same `needs`). | §2.2–2.4 |
| **Refinement of whole-program theorems** | Additionally needs no new weaker *declared* rows (termination and limits read all rows), and the same permissions, confinement and axioms. | `Returning.antt:66-95`; `rattle/logic/README.md:141,167` |
| **Observational equivalence** | Not a notion in the logic. Contracts are predicates on runs (trees with operations and open calls). Results may be underspecified (`ensures` relates; cells, wakers and C fn pointers are all equal in clauses). | `Spec.antt:44-53`; `D/THREAT_MODEL_DETAILS.md` "Equality can say less than it does in code" |
| **Identical executable behavior** | Only for `asm fn` does a contract force agreement: `Implements.is_only` (the contract "allows one answer"). Even then both may abort for heap/stack. The backend theorem `IsBuiltFrom` relates MIR to bytes. No claim about time, memory or side channels. | `L/assembly/src/Body.antt:197-209`; `D/THREAT_MODEL.md:15-17` |

Built-in slack that every contract admits:
- running out of stack;
- running out of heap, unless banned by a limit;
- `table_overflow` and `type_overflow`;
- an ill-typed MIR "can abort on entry, and so meet any contract" (only a program's theorem rules this out);
- a fold that `requires ⊥`;
- contradictory lock-account preconditions.

Sources: `rattle/logic/README.md:128-130`; `L/statements/README.md:54-56,72,77`; `D/THREAT_MODEL_DETAILS.md`, "What isn't claimed".

So **"refines" ≠ "behaves the same"**, and **"meets the spec" ≠ "does useful work"**.

---

## 6. Implications for the semantic-diff / replacement tool

### 6.1 Extension points (concrete)
1. **Obtain both contracts as AnTT terms.** Use `Rattle.CRATE.contracts.f-contract : FunctionContract` from the old and new builds (`D/BY_HAND.md:190`). Normalize `(at_generics D g).callable.stated ghost` to get `Requires`, `Ensures`, `IsTotal`, `Allows`, `outlives` over `ThisCall × Model`. Keep the two crate builds' AnTT modules side by side under distinct names [INFERENCE: needs namespace renaming, because ids are hashes of paths].
2. **Generate a refinement lemma per function** (row 0) of type
   `∀ D g this m. (old.stated g).Requires this m → Follows (new.stated (pick g)) (old.stated g) this m`,
   plus `Serves` and the equalities `receiver`/`parameters`/`result`/`starred`. Default `pick = id` when the ghost types are equal. This is exactly the premise of `finds_refined` and `restating` (`L/statements/src/Proofs/Refinement.antt:101-145,500-503`). Once proved, it yields a `Restating` and hence `Declared old-row` via the built-in `consequence`.
3. **Classify by obligation:**
   - **equivalent**: refinement both ways;
   - **stronger guarantee**: R2 old⇐new strictly, R3/R4 narrowed;
   - **relaxed precondition**: R1 strict;
   - **strengthened precondition / weaker guarantee**: the reverse fails;
   - **changed assumptions**: `permissions`, `constraints`/bounds, axioms, foreign contracts, starred/IO clauses, `ThisTarget` pins, thread-local `alive` set, lock level visible in `total_if`;
   - **unknown**: timeout or an unsupported feature.

   Split R1–R4 into separate goals so that the report says *which* part changed: requires, ensures, termination or effects.
4. **Counterexamples.** A counterexample to R1/R2 is a tuple `(g, this, m, π, r)` over raw models, so use all values of `T.Value`, ignoring invariants. Decode through *both* revisions' `T.decode` before showing it. Mark "spurious if invariant X holds" when the witness violates a type's ghost field or `facts`.
5. **Starred, IO and account changes:** report "unsupported by pure reduction". Optionally emit a `Weakening.Implies` goal for a hand or separation-logic proof (`L/specs/src/Weakening.antt:52-56`), proved like any `ProvedWeakening` (`L/statements/src/Linking/Crates.antt:74-77`).
6. **Spec-dependency closure.** Expand everything the clause texts cite:
   - `specs/` definitions, including `lemmas/` they import;
   - `types.CONST` values;
   - `impl Model`/`Owns` decode functions;
   - trait ghost members and defaults;
   - `specs/Impls.antt`;
   - `specs/Allows.antt`;
   - derived drop/clone marks.

   Hash each, and diff transitively. Any change there with an unchanged clause text is a semantic change (`D/THREAT_MODEL_DETAILS.md`, "Contracts that mislead").
7. **B: keep the old contract authoritative.**
   - **Freeze** the old `f-contract` term (or its `Stated` normal form) as a pinned AnTT definition.
   - Require the candidate's build to prove the refinement lemma of item 2 against it. This proves "old callers' rows are `Declared`" without touching callers.
   - Alternatively, for zero diff, require `refl` equality of the contracts, like `Guarantee.antt` does for `main-guarantee`.
   - A natural place to store the old contract as an export is `CrateProofs.more_specs` at a fresh index ≥ 5, proved via `consequence` [INFERENCE: whether callers can use a non-zero index depends on how the compiler emits `offered … index`].
8. **Link-time bridge (larger change):** make `ChecksFor` accept a use whose offer is *refined by* the found one, given a listed `Restating`, instead of `refl`. The callers' proof terms already only need `IsOffered` (`Use.antt:118-121`). This would let callers survive callee refinement without re-proof.

### 6.2 Risks (soundness of the tool's claims)
- **Vacuity:**
  - `requires ⊥`;
  - `x.new` in a precondition;
  - contradictory lock preconditions;
  - pattern-binding pitfalls (`Some LIMIT`);
  - a spec with no triple.

  Old ⇒ new can hold trivially. Run a satisfiability check of `Req_old` and `Req_new` (when unsatisfiable, report "vacuous", not "refines").
- **Body-dependent contract parts:**
  - thread locals alive;
  - real `impl Trait` types;
  - derived-drop marks from private fields;
  - ranks and cycles (a new call into a caller's cycle);
  - inferred closure contracts (private).

  Under B, a replacement can change these. Diff them as part of the "spec".
- **Row-set monotonicity:** row-wise refinement does not preserve `AlwaysReturns` or limits if declared rows are added (§3.3).
- **Escape hatches in B:**
  - a candidate that always OOMs meets any contract without a heap-abort ban;
  - stack overflow is always allowed;
  - new `extern` imports become axioms (a false axiom voids all, `D/THREAT_MODEL.md:45`);
  - new `axioms = [...]`;
  - `unproved` modules;
  - `proved = False`;
  - `#[unconfined]`;
  - new `unsafe` with `requires*`.

  Surface all of these explicitly. Require a `limited_to` with `runs_out_of_heap` banned if "does work" matters (`D/REFERENCE.md:147`).
- **Timeout ≠ refutation:** AnTT/SMT failure on R1–R4 is "unknown". Only a concrete decoded model that satisfies `Req_old ∧ ¬Req_new` (or `Req_old ∧ Ens_new ∧ ¬Ens_old`) is a refutation. Even that is "refutation over raw models", possibly blocked by invariants the clauses don't state.
- **Front-end trust:** "How the compiler reads a contract" is trusted. The diff should work on the compiler's AnTT output (`f-contract`), not on source text.
- **Multiple triples and `triple` ghost index.** Reordering triples changes the index callers pick (`triple_at`, `Header.antt:191-192`). That is semantically equal as a set but breaks callers syntactically.

### 6.3 Open questions
1. Are `Generics` and `Ghost` types of two revisions' `f-contract`s definitionally equal when the Rust signature is identical and only clauses change? Needed to state `Follows` without coercions.
2. Can AnTT (or an exported SMT translation) decide R1–R4 for typical clauses (lists, ℕ, records)? What do the proof-term generator's tactics (`grind_qf`, `cc`) cover?
3. Should "refines" be judged at all `Wanted`/`Floor`, or only at the ones the old callers used? The caller's `uses` record the `Reach`; `Budget` is universal.
4. How should IO clauses be treated? They are starred and own the log, and `Restating` refuses to change them. A dedicated Implies-based check for `always io`/`ensures io` seems necessary.
5. Is a link-level bridge (§6.1.8) acceptable to the maintainers, given that "Every side condition of the link is proved by `refl`" is a design principle (`L/statements/README.md:3`)?
6. Trait methods: an impl can't change clauses, only `total_if`/`allows`. A diff of trait contracts affects *all* impls and callers. A refinement there would need `Follows` at the trait level, plus the impl constraint that other conditions "compute to its trait's".
