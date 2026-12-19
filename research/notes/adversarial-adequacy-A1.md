# Adversarial review A1: `adequacy.sh` and `follows.sh --behavior`

Reviewer: AdversaryAdequacy. Reproducers are in `rattle/build/follows/advA/CASE/`. Each has a subject crate
(`crate:x`, or `old:x` and `new:x`) and, where needed, a requirements crate (`reqs:reqs`). Commands are run from
`rattle/`.

The tool changed while I worked. The outputs are labelled by the version that produced them:

- `report`: 08:19, the version this review started from.
- `report.v2`: 08:28, after the change that moves failed tables to `*.unknown`.
- `report.v3` / `report.v4`: 08:44–09:04, after `requirements_rounds`, per-case runs, `admits`/`nocall` claims,
  `only_call` and the `#[total]` `never` claim.

Each finding gives its status against the latest tree (09:04). After 08:28 the runs used `FOLLOWS_RUN=advA_run`,
`advA_work` or `advA_fresh_*`. Don't use `FOLLOWS_RUN=advA`: `rm -rf "$run"` would delete the reproducers.

## Summary

| # | Severity | Status (09:04) | Claim that is false |
|---|---|---|---|
| 1 | critical | fixed 08:28 | PROHIBITED (proved) for every not-shown requirement when the claims build fails |
| 2 | critical | fixed 08:28 | "OPEN: … N of N tried were proved" when the others build failed |
| 3 | critical | fixed 08:44 | REQUIRED / "implied by both" for a requirement in a module whose proof fails |
| 4 | critical | fixed 08:44 | REQUIRED when the requirements crate fails in a helper, not in a requirement |
| 5 | critical | fixed 08:44 | REQUIRED when the requirements crate fails at analysis (Bazel `ERROR:` lines only) |
| 6a | critical | **open** | REQUIRED for a requirement in an `unproved` module. The theorem check matches the `-contract` definitions |
| 6b | critical | **open** | REQUIRED from a stale theorem, left in `bazel-bin` by an earlier run in the same folder |
| 7 | critical | partly fixed | NOT REQUIRED (proved) for a requirement that every implementation meets. Open: a local wrapper with the API function's name gets "tells apart two verified implementations" |
| 8 | critical | fixed 08:49 | PROHIBITED (proved) for an implied requirement whose body is `unimplemented!()` |
| 9 | critical | fixed 08:44 | `--behavior`: a panic hides every later difference ("the same on all 5 inputs run", exit 0) |
| 10 | major | fixed 08:44 | adequacy: "Ran at 0 of 5 … proved to admit" for inputs that a panic elsewhere kept from running |
| 11 | major | **open** | "Observed: this implementation never returned" for a `#[total]` function that is slow (10 s timeout) |
| 12 | minor | fixed 08:49 | "Result: fixed (proved)" next to "Result: OPEN", where only panicking or looping alternatives proved |
| 13 | regression | **open** | NOT REQUIRED can't be reported any more: an awk reads one file twice with `FILENAME == ARGV[1]` |
| 14 | robustness | partly open | crashes (exit 2), and one function losing every function's results; see list |

---

## 1. A failed claims build left its table in place: PROHIBITED for everything (critical; fixed 08:28)

Reproducers: `advA/reqF` has a requirement over `i32`, so the generator refuses with "this version can't state a value
of `x` in a clause". `advA/reqA` has a module requirement and a helper whose proofs fail.

```
tools/follows/adequacy.sh --keep --requirements //build/follows/advA/reqF/reqs:reqs //build/follows/advA/reqF/crate:x
```

`reqF/report` (08:19):

```
Accounted for:
  no requirement's claims were asked: the generator failed
...
Requirements:
  clamp_small: PROHIBITED: the contracts that it calls imply that it never holds (proved)
  even_zero: PROHIBITED: the contracts that it calls imply that it never holds (proved)
```

No claim was built. `prune` returned 1 and left every row in `claims.table`, so `claim_row KEY n` found an `n` row.
Fixed by moving the table to `claims.unknown`: `reqF/report.v2` now says NOT SHOWN.

## 2. A failed others build: unproved alternatives reported as verified (critical; fixed 08:28)

Reproducers:

- `advA/numB`: `low(x: i8) -> i8 { -128 }`. The candidate `-129` doesn't compile.
- `advA/numD`: `id(id: u32) -> u32 ensures { result ≡ id }`. In the alternative, `id(id)` calls the `u32`.

`numD/report` (08:19):

```
Accounted for:
  no other implementation was tried: `u32` can't be called	build/follows/advA/run/others/src/lib.rt:19:5
id(id: u32) -> u32  (src/lib.rt:5)
    ensures result ≡ id
  Result: OPEN: other verified implementations differ from this one; 13 of 13 tried were proved against this contract:
    at (0): this one gives 0; another gives 1 (not run)
next(x: u32) -> u32  (src/lib.rt:12)
    ensures result ≡ x + 1
  Result: OPEN: other verified implementations differ from this one; 13 of 13 tried were proved against this contract:
```

Both contracts fix the result. `numB/report` also says "another gives -129 (not run)" for an `i8`. Fixed: `report.v2`
keeps only the "Accounted for" line. What remains is listed under 14.

## 3. A failing requirement in a module was REQUIRED (critical; fixed 08:44)

Reproducers: `advA/reqA` (`m::even_true`) and `advA/behB` (`m::zero`).

`reqA/report.v2`: `m::even_true: REQUIRED by the contracts that it calls (proved)`. The compiler names it
`m-even_true`, and the status test searched for `even_true`.

`behB/report.v2`, from `follows.sh --behavior --requirements`:

```
  requirement m::zero: implied by both crates' contracts (proved)
  requirement zero_root: LOST: implied by the old crate's contracts, not shown of the new (not-shown)
```

The two requirements are identical. Since `requirements_rounds` (08:44), `reqA/report.v3` says NOT SHOWN.

## 4. A failing helper made the requirement that uses it REQUIRED (critical; fixed 08:44)

Reproducer: `advA/reqA`. `r_helper` calls a private `fn zero(y: u32) ensures { y ≡ 0 } {}`, whose proof fails.

`reqA/report.v2`: `r_helper: REQUIRED by the contracts that it calls (proved)`. `reqA/report.v3`: `r_helper:
UNKNOWN: the requirements crate didn't build`. Fixed.

## 5. A Bazel analysis failure in the requirements crate gave REQUIRED (critical; fixed 08:44)

Reproducer: `advA/reqC`. The requirements crate depends on a `filegroup`, so only `ERROR:` lines are printed.

`reqC/report.v2`: `even_true: REQUIRED …`. `reqC/report.v3`: `UNKNOWN`. Fixed.

## 6. The requirements crate isn't checked to be proved (critical; partly open)

The requirements crate gets no `check_side`. A requirement is implied when a build passes and
`grep -qaF -- "${antt_of[$key]}"` finds the requirement's name in `bazel-bin/$copy/reqs.theorem`.

### 6a. `unproved` modules (open)

Reproducer: `advA/reqH`. The rule has `unproved = ["m"]`, and the requirement is
`pub mod m { pub fn even_true(x: u32) -> bool requires { x ≡ 0 } ensures { result ≡ true } { x::even(x) } }`, where
`even` has no contract.

```
FOLLOWS_RUN=advA_fresh_reqH tools/follows/adequacy.sh --keep --requirements //build/follows/advA/reqH/reqs:reqs //build/follows/advA/reqH/crate:x
```

`reqH/report.v3fresh`:

```
Requirements:
  m::even_true: REQUIRED by the contracts that it calls (proved)
```

The module is left out of the proof, but its contract is still in the theorem, 20 times:
`"Rattle-reqs-contracts.m-even_true-contract"`, `m-even_true-Generics`, and so on. A fixed-string search for
`m-even_true` finds these. `prune`'s check `_${id}([^0-9_]|$)` would accept a claim's contract in the same way.
Phase I's `built` uses the same kind of search. The subject crate is safe from this only because `check_side` refuses
`unproved` there.

### 6b. A stale theorem (open)

Reproducers: `advA/reqI`, then `advA/reqD` (the same requirement, `proved = False`), in one folder. `reqI`'s subject
promises `x ≡ 0 → even(x) ≡ true`, so `reqI` proves `even_true`.

```
FOLLOWS_RUN=advA_run tools/follows/adequacy.sh --requirements //build/follows/advA/reqI/reqs:reqs //build/follows/advA/reqI/crate:x
FOLLOWS_RUN=advA_run tools/follows/adequacy.sh --requirements //build/follows/advA/reqD/reqs:reqs //build/follows/advA/reqD/crate:x
```

`reqD/report.v3`: `even_true: REQUIRED by the contracts that it calls (proved)`. In a fresh folder the same run says
UNKNOWN (`reqD/report.v3fresh`). With `proved = False` the build passes and writes no theorem
(`bazel-bin/…/req.round/` has only `reqs.rt*`), so the grep reads `reqs.theorem` from the earlier run. The default
folder, `adequacy`, is reused by every run. `prune`'s `[ -f "$theorem" ] && grep` has the same weakness for claims.

Fix for 6a and 6b:

- Run `check_side`'s rule and flag checks on the requirements crate: no `proved = False`, `unproved`, `axioms` or
  `shims`, and nothing below it that is unproved.
- Delete the theorem before each build, or compare its mtime with the build's start.
- Match the name of a proof, not a substring of anything in the theorem: the record that answers the function's
  `-needs`, or the `-contract` only if the module is proved.

## 7. NOT REQUIRED (proved) for requirements that every implementation meets (critical; partly open)

Reproducer: `advA/reqB`. The subject is `f(x: u32) -> u32 requires { x ≤ 3 } ensures { 2 ≤ x → result ≡ 0 } ensures
{ result ≤ 1 }`, and `even(x: u32) -> bool` with no contract. Each requirement fails to prove for a reason of its own:

- `r_strong` requires `2 ≤ x` and ensures `result ≡ 0`, which f's contract implies.
- `r_wrap` counts f's result down to 0, so it returns 0 whatever f returns.
- `even_stable` is `x::even(x) == x::even(x)`.

`reqB/report.v2` (08:28):

```
  even_stable: NOT REQUIRED: a verified implementation breaks it: at (0) it returns false (proved)
  r_strong: NOT REQUIRED: a verified implementation breaks it: at (0) it returns 1 (proved)
  r_wrap: NOT REQUIRED: a verified implementation breaks it: at (0) it returns 1 (proved)
```

There were two causes:

- (a) The claim added `x ≡ 0` to `r_strong`'s own `requires { 2 ≤ x }` and proved vacuously. The `holds` claim for
  the same value proved too.
- (b) The claim put the API function's result in place of the requirement's result.

Since 08:49, `admits` checks the requirement's own requires at the input, and `only_call` keeps only requirements whose
body is a single call. `reqB/report.v4` says NOT SHOWN for all three. Fixed for these.

Still open: a local wrapper with the API function's name. `only_call` keeps only the last segment of the path, and
then matches on name and signature. Reproducer `advA/reqJ`:

```rattle
fn f(x: u32) -> u32            // local, private: calls x::f and returns 0 whatever it gives; no contract
    requires { x ≤ 3 }
{ let _y = x::f(x); 0 }

pub fn zero(x: u32) -> u32
    requires { x ≤ 3 }
    ensures { result ≡ 0 }
{ f(x) }
```

`reqJ/report.v3` (09:04):

```
Requirements:
  zero: NOT SHOWN: it tells apart two verified implementations at (0): it holds of this one's 0 (proved), and wasn't shown of another's 1 (the contract allows that result there: proved)
```

`zero` returns 0 with any implementation of `x::f`, so it tells nothing apart. Its claims table has `b1_0` (breaks with
1 at 0) and `a1_0` (admitted) proved. Without finding 13 this would read "NOT REQUIRED: a verified implementation
breaks it". `self::f(x)`, `helpers::f(x)` and `use x::g as f` lead to the same result.

Fix: `only_call` should keep the whole path. Accept it only if it names the subject crate (`x::…`, or a `use` of it
that resolves there), and match the full key.

## 8. PROHIBITED (proved) for an implied requirement whose body doesn't return (critical; fixed 08:49)

Reproducer: `advA/reqG`, a requirement not yet written. It requires `x ≤ 3` and `2 ≤ x`, ensures `result ≡ 0`, and
its body is `unimplemented!()`.

`reqG/report.v2`: `zero_from_two: PROHIBITED: the contracts that it calls imply that it never holds (proved)`, but the
contract implies the requirement. The `never` claim was `#[partial]`, so a body that panics proved anything. It is now
`#[total]`: `reqG/report.v4` says NOT SHOWN.

## 9. `--behavior`: a panic or timeout hid every later difference, exit 0 (critical; fixed 08:44)

Reproducer: `advA/behA`. The old crate is unmarked: `a(x) = min(x, 3)` and `b(x) = 0`, both `ensures { result ≤ 3 }`.
In the new crate, `a` panics at 2 and `b` returns 1.

`behA/report.real` (08:19, the real tool):

```
tools/follows/lib.sh: line 358: … Illegal instruction        timeout 60 "bazel-bin/$1/cases" > "$2" 2> "$2.err"
  a: the same on all 5 inputs run (of 5 tried)
  b: the same on all 5 inputs run (of 5 tried)
Every old contract follows from the new one, as far as the restated clauses say.
exit 0
```

Each case now runs in its own process. `behA/report.v3` says "at (2): old gives 2, new gives panics", lists all five
differences of `b`, and exits 1. With `loop {}` in place of the panic (`advA/behD/report.v3`), it says "new gives never
returned". Fixed.

## 10. adequacy: admitted inputs that never ran were reported as not admitted (major; fixed 08:44)

Reproducer: `advA/behA/new`. In `behA/adequacy.report.v2`, `b` gets "Ran at 0 of 5 inputs tried: those that the
requires was proved to admit": all five were admitted, but `a` panicked first. Per-case runs and the "Observed: …"
line fix this.

## 11. "never returned" is a 10-second timeout, also for `#[total]` functions (major; open)

Reproducer: `advA/numE`, `#![total]`:

```rattle
pub fn spin(x: u64) -> u64 { let mut s: u64 = 0; for i in 0..x { s = s.wrapping_mul(31).wrapping_add(i); } s }
```

`numE/report.v3`:

```
  Ran at 4 of 5 inputs tried: those that the requires was proved to admit
  ...
  Observed: this implementation never returned at (18446744073709551615)
  Panics and ending: the mark rules out panics, and not ending (#[total])
```

The function is proved to end; it just takes longer than `timeout 10`. "Ran at 4 of 5 … proved to admit" implies that
the fifth wasn't admitted, but it was. `--behavior` writes "new gives never returned" in the same case, so a new
implementation that is only slower shows up as a behaviour difference that reads like non-termination.

Fix: write "didn't return within 10 s". For a `#[total]` function, say "timed out" and never "never returned". Count a
timed-out case as admitted, but not run.

## 12. "fixed (proved)" and "OPEN" on the same function (minor; fixed 08:49)

Reproducer: `advA/numA`, an unmarked `ident(x: u32) -> u32 ensures { result ≡ x } { x }`. `numA/report.v2` printed
"Result: fixed by the contract … (proved)", then "Result: OPEN: other verified implementations differ … another gives
panics (by its body)". The 08:49 code counts only value alternatives for OPEN and lists failures separately
(read, not re-run).

## 13. Regression: NOT REQUIRED is unreachable (open)

In `requirement_words` (09:04):

```
row=$(awk -F'\t' -v k="$key" 'FILENAME == ARGV[1] { …; next } $2 == k && $1 ~ /^b/ && … { print $1; exit }' "$run/claims.table" "$run/claims.table")
```

Both arguments are the same path, so `FILENAME == ARGV[1]` holds in both passes and the second branch never runs.
`reqJ` shows the effect: `b1_0` and `a1_0` were proved, and the report falls through to "tells apart". Use
`NR == FNR`.

## 14. Robustness: crashes, and one function losing every function's results

- **`--behavior` crashes when the old-side prune fails** (still in `follows.sh:220`):
  `$(cat "$run/cases.table.why" "$run/cases.new.why" 2> /dev/null | head -1)`. `cases.new.why` doesn't exist, so with
  `pipefail` the line fails and the run ends with "follows: failed at line 228", exit 2. Seen in `advA/behC`
  (`report.v2`), where the API function is `#[unconfined]` and the cases program refuses to call it.
- **No input ran → adequacy crashed in the report** (`advA/privA/report.v2`, `advA/mutA`), with "failed at line 300:
  tried=$(awk … "$run/candidates" …)", exit 2. Fixed at 08:49 (`|| true`), not re-run.
- **A `pub fn` in a private module** (`advA/privA`, `mod util { pub fn twice … }`) is listed as public and supported.
  The cases program can't name it ("nothing named `util` is in scope"), so no input of any function runs. This is
  common in real crates. Skip functions that no public path reaches.
- **One function's alternatives that don't compile lose every function's alternatives.** Two causes:
  `other_results` has no lower bound for signed results (`i8::MIN - 1 = -129`), and the alternative calls the function
  by its bare name, which a parameter of the same name shadows (`advA/numB`, `advA/numD`, `report.v2`). Bound signed
  candidates below, and call by path (`self::NAME`).
- **"none of the 70 tried proved" / "3 of 166 tried"** (`advA/demo.report`, the demo crate with
  `build/spike2/reqs`). `tried` counts every candidate, but at most 60 per function are built. The report should give
  the number built.
- **Claim ids collide across requirements.** Every requirement about `f` at `o1_0` gets `b1_0`, `h1_0` and `a1_0`.
  `prune` drops by id, so one requirement's failing claim drops another's proved one. In `reqB` (08:28), `r_wrap`'s
  failing `h1_0` dropped `r_strong`'s. This only loses findings; add the requirement's number to the id.
- **Claims over slices for a requirement in a module.** The `follows_item` ghost import is appended at the end of
  the file, outside `mod m { … }`. [INFERENCE] Such claims don't compile. Now that module requirements reach the
  claims (3), they would hit this.

## Ideas tried that held

- **An `#[unconfined]` API function** that prints forged `ID\t(value,)` lines and exits, to make `old.out` and
  `new.out` agree (`advA/behC`). The cases program refuses to call it ("uses `x::f`, which may do any IO"). See 14 for
  the crash.
- **`Option` candidates that don't fit the inner type** (`Some(4294967295)` for `Option<u8>`, `advA/numC`): the 08:28
  generator filters them.
- **A crate-defined `Option` or `bool` as the result type.** The cases function's return type is written in the cases
  crate, where those names are std's, so the program wouldn't compile instead of misreporting. [INFERENCE] Reasoned,
  not run.
- **`&mut [u32]` functions** (`advA/mutA`): inputs are written as arrays, and final states are printed and compared
  correctly.
- **Inputs the `requires` rejects.** "Ran at 4 of 5" for `requires { x ≤ 3 }` is exact (`reqA`), and "35 of 40" for
  `IsSorted` (demo). The case functions prove the `requires` at the literals, and I found no way to run a rejected
  input.
- **Shown alternatives.** Each value alternative the report lists as run printed the value it shows (`others.out`
  against `others.table` in `numC` and `reqA`).
- **A real requirement.** The demo `first_match` (`build/spike2/reqs`) gets "tells apart … at ([0, 0, …], 0)", which
  is correct: `Some(1)` is a verified result there that breaks "first match".
- **A `nocall` claim with a satisfiable `requires`.** It fails as it should: `prove! { ⊥ }` isn't shown.
