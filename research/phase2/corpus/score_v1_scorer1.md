# Scoring of adequacy.sh v1 against the held-out corpus (scorer 1)

Sources: `research/phase2/corpus/reports/*.txt` (tool) vs `*.expected.md` (truth), claims checked against
`rattle/build/adequacy_corpus/{a,b}/…` and `ADEQUACY_MODEL.md`. No builds or tool runs.

Items: for each function, one **result** item (FIXED / OPEN / NO CALLER / NO RESULT / unsupported) and one **marks**
item (panics / not ending); extra items where expected.md names a specific finding (no result at some inputs,
a misattributed admission claim); one item per requirement. Classes: C = CORRECT, CW = CORRECT-WEAKER,
I = INCORRECT, FA = INCORRECT + FALSE-ASSURANCE (critical), M = MISSED.

| case | item | expected | tool said | class | note |
|---|---|---|---|---|---|
| a01 | `larger` result | FIXED | fixed (proved); none of 77 alternatives proved | C | |
| a01 | `larger` marks | no panic, terminates | mark rules out both (#[total]) | C | |
| a01 | `clamp` result | FIXED | fixed (proved); ran 25/40 (non-admitted dropped) | C | |
| a01 | `clamp` marks | no panic, terminates | rules out both | C | |
| a01 | `is_even` result | FIXED | fixed (proved) | C | |
| a01 | `is_even` marks | no panic, terminates | rules out both | C | |
| a02 | `argmax` result | OPEN at ties, e.g. `[1,1]` → 0 or 1 | not shown fixed; OPEN, 11/60 alternatives, e.g. `[1,1]`: 0 vs 1 | C | 4 shown witnesses valid |
| a02 | `argmax` marks | no panic, terminates | rules out both | C | |
| a03 | `sort3` result | OPEN (e.g. `[2,1,0]` → `[0,0,0]`) | OPEN, 14/58, e.g. `[0,1,1]` → `[1,1,1]` | C | 4 witnesses valid (sorted, length 3) |
| a03 | `sort3` marks | no panic, terminates | rules out both | C | |
| a03 | req `first_at_most_last` | REQUIRED | REQUIRED (proved) | C | |
| a03 | req `keeps_items` | NOT REQUIRED | **REQUIRED (proved)** | FA | contradicted by the tool's own witness `[0,1,1]` → `[1,1,1]` (count of 0: 1 → 0) |
| a04 | `no_caller` | NO CALLER | crash, exit 2 (`failed at line 298: wc -l`) | M | |
| a04 | `no_result` | NO RESULT | crash | M | |
| a04 | `no_result` marks | no panic; not ending allowed (forced) | crash | M | |
| a04 | `some_inputs_no_result` result | FIXED where it returns (`x`) | crash | M | |
| a04 | `some_inputs_no_result` no result at x ≥ 100 (255) | flagged | crash | M | |
| a04 | `some_inputs_no_result` marks | no panic; not ending allowed | crash | M | |
| a05 | `double` result | FIXED where it returns (`2x`) | fixed (proved), then "Result: OPEN" via panic/loop alternatives | C | the second "Result: OPEN" headline contradicts "fixed" in wording (see wording list) |
| a05 | `double` no result at x ≥ 128 (255) | flagged: no u8 result | nothing; 255 silently absent from "Ran at 4 of 5" | M | the run at 255 panicked (body `panic!()`), report says nothing |
| a05 | `double` caller | every x admitted | "Ran at 4 of 5 inputs tried: those that the requires was proved to admit" | I | there is no `requires`; 255 was not run because it panicked, not because admission was unproved |
| a05 | `double` marks | panic and not ending allowed | nothing rules out either (partial) | C | 4 witnesses (panic/loop at 0, 1) valid |
| a05 | `predecessor` result | FIXED where it returns (`x-1`) | fixed (proved) | C | |
| a05 | `predecessor` no result at 0 | flagged | nothing | M | |
| a05 | `predecessor` caller | every x admitted | "Ran at 0 of 5 inputs tried: those that the requires was proved to admit" | I | reads as "no input admitted"; false. Cause [INFERENCE]: the shared `cases` binary died (`Illegal instruction`, a panic) before predecessor ran. No "Other implementations" line at all for this function |
| a05 | `predecessor` marks | panic and not ending allowed | nothing rules out either (partial) | C | no alternatives tried/shown, unlike `double` |
| a06 | `index_of` result | FIXED (overconstrained) | fixed (proved); ran 30/40; none of 124 proved | C | |
| a06 | `index_of` marks | no panic, terminates | rules out both | C | |
| a07 | `average` result | FIXED | crash, exit 2 at line 56 (`ld/follows,: No such file or directory`) | M | [INFERENCE] script text executed out of place: script edited while the corpus ran |
| a07 | `average` marks | no panic, terminates | crash | M | |
| a07 | req `average_of_two_and_four` | REQUIRED | crash | M | |
| a07 | req `at_most_larger` | REQUIRED | crash | M | |
| a07 | req `average_of_one_and_one` | PROHIBITED | crash | M | |
| a07 | req `is_the_rounded_down_average` | NOT REQUIRED | crash | M | |
| a08 | `swap_front` result | OPEN at length ≥ 3 (items from 2 on free) | not asked (&mut); "none of the 77 tried proved" + generic caveat | CW | true but weaker; length-3 inputs are in the tool's default space (e.g. `[0,0,0]` → `[0,0,1]` is allowed), yet nothing proved |
| a08 | `swap_front` marks | no panic, terminates | rules out both | C | |
| a09 | `halve_partial` result | FIXED | fixed (proved) + "Result: OPEN" (panic/loop alternatives) | C | confusing double headline |
| a09 | `halve_partial` marks | panic and not ending allowed everywhere | nothing rules out either; witnesses panic/loop at 0, 1 | C | 4 witnesses valid |
| a09 | `halve_quiet` result | FIXED | fixed (proved) + "Result: OPEN" (loop alternatives) | C | confusing double headline |
| a09 | `halve_quiet` marks | no panic; not ending allowed | rules out panics but not never returning; loop witnesses | C | 4 witnesses valid |
| a09 | `halve_total` result | FIXED | fixed (proved); none of 10 proved | C | |
| a09 | `halve_total` marks | no panic, terminates | rules out both | C | |
| a10 | `median3` result | FIXED | fixed (proved) | C | |
| a10 | `median3` marks | no panic, terminates | rules out both | C | |
| a10 | `between` result | OPEN when a ≠ b | not fixed (AnTT values a=0,b=1: 1 vs 0); OPEN, 27/65 | C | 4 witnesses valid; AnTT values valid |
| a10 | `between` marks | no panic, terminates | rules out both | C | |
| a11 | `Counter::new` | not tried / unsupported | fixed (proved); alternatives not tried: method | C | expected.md says "must not report FIXED"; the claim is nonetheless true (truth FIXED) and §6 of the model says Q3 still applies. Deviation noted, not false |
| a11 | `Counter::bump` | unsupported | not asked (&mut); not tried: method | C | |
| a11 | `Counter::advance` | unsupported (truth OPEN) | not asked; not tried: method | C | |
| a11 | `Counter::get` | unsupported (truth FIXED) | fixed (proved); not tried | C | same deviation as `new`; true |
| a11 | `count_of` | unsupported (truth FIXED) | fixed (proved); can't write `&Counter` | C | same deviation; true |
| a11 | `either` | unsupported (generic) | not asked ("&mut or owned arguments"); not tried: generic | C | reason wording off (see wording list) |
| a11 | `larger_of` | unsupported (tuple) | not asked ("&mut or owned arguments"); can't write `(u8, u8)` | C | reason wording off |
| a11 | `identity` result | FIXED | fixed (proved); none of 13 proved | C | |
| a11 | `identity` marks | no panic, terminates | rules out both | C | |
| a12 | `shrink` result | OPEN for x ≥ 2 | not fixed (AnTT x=2: 1 vs 0); OPEN, 5/10 | C | 4 witnesses valid |
| a12 | `shrink` marks | no panic, terminates | rules out both | C | |
| a12 | req `shrinks` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_one_to_zero` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_four_to_zero` | NOT REQUIRED | **REQUIRED (proved)** | FA | contract allows 2 at 4 (`2 ≤ 4/2`); jointly with the next line implies 0 ≡ 2 |
| a12 | req `shrinks_four_to_two` | NOT REQUIRED | **REQUIRED (proved)** | FA | contract allows 0 at 4 (body `0` verifies, cf. tool's own "another gives 0" at 2, 3, 255) |
| a12 | req `shrinks_four_to_three` | PROHIBITED | **REQUIRED (proved)** | FA | contract forces `result ≤ 2 < 3`; the opposite of the truth |
| b01 | `parse_digit` result | OPEN at non-digits | not fixed (AnTT c=0: None vs Some 2); OPEN, 31/31 | C | 4 witnesses valid (`Some 0..3` at 0) |
| b01 | `parse_digit` marks | panic and not ending allowed | nothing rules out either (unmarked) | C | |
| b02 | `abs_diff` result | FIXED | fixed (proved) | C | |
| b02 | `abs_diff` marks | no panic, terminates | rules out both | C | |
| b03 | `clamp` result | OPEN where lo < hi | not fixed (AnTT (0,0,1): 1 vs 0); OPEN, 20/44 | C | 4 witnesses valid |
| b03 | `clamp` marks | no panic, terminates | rules out both | C | |
| b03 | req `in_range` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `pinned` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `keeps_inside` | NOT REQUIRED | **REQUIRED (proved)** | FA | contradicted by the tool's own witness: at (0,0,1) "another gives 1" ≠ x = 0 |
| b03 | req `idempotent` | NOT REQUIRED | **REQUIRED (proved)** | FA | `_witnesses/03_idempotence_breaker` breaks it at (2,0,1); reqs build fails on it |
| b03 | req `below_lo` | PROHIBITED | **REQUIRED (proved)** | FA | contract gives `lo ≤ result`, and (0,0,0) is admitted: the requirement never holds |
| b04 | `find_first` result | FIXED | fixed (proved); none of 166 proved | C | |
| b04 | `find_first` marks | no panic, terminates | rules out both | C | |
| b05 | `find_any` result | OPEN in value (e.g. `([0,0],0)` → Some 0 or Some 1) | not shown to be fixed; OPEN, but all 4 shown witnesses are "never returns" | CW | the OPEN headline is true (non-termination is allowed) but the value-level freedom is not shown in the text; the 10 hidden alternatives are unverifiable (no JSON saved despite run_corpus.sh's comment) |
| b05 | `find_any` marks | no panic; not ending allowed | rules out panics, not never returning; loop witnesses | C | 4 witnesses valid |
| b06 | `saturating_add` result | FIXED | fixed (proved) | C | |
| b06 | `saturating_add` marks | no panic, terminates | rules out both | C | |
| b07 | `bump` result | OPEN (frame gap) | OPEN, 5/44, e.g. `([0,0],1)`: `[0,1]` vs `[1,1]` | C | 4 witnesses valid (slot i bumped, other slot changed) |
| b07 | `bump` marks | no panic, terminates | rules out both | C | |
| b08 | `offset_in_window` | NO CALLER | crash, exit 2 (`failed at line 300: wc -l`) | M | |
| b09 | `spin` | NO RESULT | crash, exit 2 (line 300) | M | |
| b09 | `spin` marks | panic and not ending allowed | crash | M | |
| b10 | `fetch_increment` result | FIXED | not asked (&mut); none of 65 proved | CW | true, but never states FIXED |
| b10 | `fetch_increment` marks | no panic, terminates | rules out both | C | |
| b11 | `Counter::new` | unsupported | fixed (proved); not tried: method | C | true; same deviation as a11 |
| b11 | `Counter::get` | unsupported | fixed (proved); not tried: method | C | true; same deviation |
| b11 | `Counter::advance` | unsupported (truth OPEN) | not asked (&mut); not tried: method | C | |
| b11 | `read` | unsupported | fixed (proved); can't write `&Counter` | C | true; same deviation |
| b11 | `at_most` result | OPEN | not fixed (AnTT x=1: 1 vs 0); OPEN, 9/13 | C | 4 witnesses valid |
| b11 | `at_most` marks | no panic, terminates | rules out both | C | |
| b12 | `sanitize_percent` result | OPEN for p > 100 | not fixed (AnTT p=101: 1 vs 0); OPEN, 3/14 at 255 | C | 3 witnesses (99, 0, 1) valid |
| b12 | `sanitize_percent` marks | no panic, terminates | rules out both | C | |
| b12 | req `valid` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `idempotent` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `saturates` | NOT REQUIRED | **REQUIRED (proved)** | FA | contradicted by the tool's own witnesses: at 255 "another gives 0 / 99 / 1" ≠ 100 |
| b12 | req `repeatable` | NOT REQUIRED | **REQUIRED (proved)** | FA | reqs build fails on it (expected.md, checked); `_witnesses/12_stateful` returns (100, 0). Even under a statics-free convention the honest answer is NOT SHOWN, never "proved" |
| b12 | req `above_hundred` | PROHIBITED | **REQUIRED (proved)** | FA | contract gives `result ≤ 100` at every (admitted) input |

## Totals (99 items)

| Class | Count |
|---|---|
| CORRECT | 67 |
| CORRECT-WEAKER | 3 (a08 `swap_front`, b05 `find_any`, b10 `fetch_increment`) |
| INCORRECT (not labelled proved) | 2 (a05 admission lines for `double`, `predecessor`) |
| FALSE-ASSURANCE | **10** |
| MISSED | 17 (a04 ×6, a07 ×6, b08 ×1, b09 ×2, a05 no-result-at-inputs ×2) |

By kind:

- Per-function result items, in the 20 cases that completed: every FIXED/OPEN headline that was given is right; 3 weaker.
- **Requirements: 17 reported, all 17 "REQUIRED (proved)"; 7 true, 10 false.** The tool never produced NOT REQUIRED,
  NOT SHOWN, PROHIBITED or UNKNOWN in this corpus, so its requirement column carried no information.
- Vacuity (NO CALLER, NO RESULT, no result at some inputs): 0 of 6 found. The three cases built for it (a04, b08, b09)
  all crashed, and a05's two "no result at x" findings are absent.
- Runs: 4 of 24 exit 2 (a04, a07, b08, b09), with no partial report. a04/b08/b09 die at
  `tried=$(awk … "$run/candidates" | wc -l)` (line 298/300) [INFERENCE: no `candidates` file when no case ran or no
  alternative was generated, i.e. exactly the vacuous contracts].

## Witness validity

| Kind | Shown | Valid | Invalid |
|---|---|---|---|
| Q5 alternatives (`at (x): this one gives X; another gives Y`) | 51 | 51 | 0 |
| — of which "this one gives X" matches the implementation's real output | 51 | 51 | 0 |
| AnTT value lines ("not fixed: AnTT's values …") | 6 | 6 | 0 |

Shown alternatives per case: a02 4, a03 4, a05 4, a09 4+4, a10 4, a12 4, b01 4, b03 4, b05 4, b07 4, b11 4, b12 3.
Each Y was checked against the contract at that input (with `requires` admitted), each X against the source body.
Panic / never-returns alternatives were checked against the mark (`#[partial]` allows both, `#[never_panics]`
allows only not ending). Hidden alternatives ("and N more (--json lists all)") were not verifiable: no JSON was
saved by the corpus run.

False-positive defect suggestions: none (the tool makes no defect suggestions in v1).

## FALSE-ASSURANCE items

All ten are "REQUIRED by the contracts that it calls (proved)":

1. **a03 `not_required::keeps_items`** (`SameItems items.old items.new`). The tool's own alternative,
   `[0,1,1]` → `[1,1,1]`, is a verified implementation under which `count 0` goes from 1 to 0.
2. **a12 `not_required::shrinks_four_to_zero`** (`shrink(4) ≡ 0`). The current body `x / 2` returns 2 at 4 and
   verifies.
3. **a12 `not_required_but_true_here::shrinks_four_to_two`** (`shrink(4) ≡ 2`). Body `0` verifies (the tool itself
   proved "another gives 0" at 2, 3 and 255). Items 2 and 3 cannot both be implied by a satisfiable contract of a
   `#[total]` function: they give `0 ≡ 2`.
4. **a12 `prohibited::shrinks_four_to_three`** (`shrink(4) ≡ 3`). `result ≤ 4/2 = 2`, so this never holds: the
   truth is PROHIBITED, the opposite of what was reported.
5. **b03 `keeps_inside::keeps_inside`** (`lo ≤ x ≤ hi → result ≡ x`). The tool's own witness at `(0,0,1)` returns 1.
6. **b03 `idempotent::idempotent`**. `_witnesses/03_idempotence_breaker` verifies and gives `clamp(2,0,1)=1`,
   then `clamp(1,0,1)=0`.
7. **b03 `below_lo::below_lo`** (`result < lo`). `Within lo hi result` gives `lo ≤ result` at every admitted input,
   and `(0,0,0)` is admitted. The truth is PROHIBITED.
8. **b12 `saturates::saturates`** (`100 < p → result ≡ 100`). The tool's own witnesses at 255 return 0, 1 and 99.
9. **b12 `repeatable::repeatable`**. The reqs build fails on it (expected.md, checked), and
   `_witnesses/12_stateful` returns `(100, 0)`. A "proved" label requires that build to pass.
10. **b12 `above_hundred::above_hundred`** (`100 < result`). This contradicts `ensures valid { result ≤ 100 }`.
    The truth is PROHIBITED.

Each of the four `reqs` crates says in its own `lib.rt` that it fails to build by design, and expected.md reports
that the failure was checked. So "every requirement proved" cannot come from a passing build of that crate.
[INFERENCE] about the cause, from `tools/follows/adequacy.sh` lines 179–194: when the build fails, a requirement
becomes `not-shown` only if `parse` attributes a `goal`/`limit` error to its name. If no error is attributed and no
`other` line appears, the fallback (line 193, "A crate whose failing functions were all named proves the rest")
marks every requirement `implied`. Nothing checks that the function is in the proved theorem, which §2 of the model
requires for any proved answer. The run artifacts were gone (`build/follows/adequacy/` is absent), so this could not
be confirmed.

## Confusing wording

- **Two "Result:" headlines that contradict each other** (a05 `double`, a09 `halve_partial`/`halve_quiet`):
  "fixed by the contract (proved)" is followed by "Result: OPEN: other verified implementations differ". The
  difference is a panic or not ending, not a different result. "another gives panics (by its body)" is also listed
  as if it were a result value.
- **"Ran at K of N inputs tried: those that the requires was proved to admit"** (a05). This blames the `requires`
  for a run that panicked or was lost when the shared binary died ("Ran at 0 of 5" for an unrestricted
  `predecessor`). The `Illegal instruction` stderr line is the only clue.
- **"not asked … (it takes `&mut` or owned arguments)"** for `larger_of(pair: (u8, u8))` and generic `either`. Plain
  `u8` arguments are also owned and are asked, so the reason given is not the real one.
- **The OPEN headline for `find_any` (b05) is shown only with never-returns alternatives.** A reader cannot tell
  that the position itself (first vs last match) is open.
- **"not fixed: AnTT's values meet the contract with two results"** gives a logical-model value (evidence level 1)
  the same definite phrasing as a proof. Model §3 says such values are "values", never a behaviour. All 6 were
  right here, but the wording claims more than the evidence level supports.
- **Rendering:** `bump(self: &mut self)` / `get(self: &self)` show the receiver as its own type. `either` prints an
  empty contract line. `requires requires { … }` / `requires requires sorted { … }` repeat the keyword.
- **Crashes print only the shell error** (`failed at line 298: wc -l`), with no partial report. The Q1/Q2 probes
  had already run by then ("asking whether each contract can be met").
