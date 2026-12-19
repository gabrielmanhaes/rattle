# Scoring of `adequacy.sh` v1 on the held-out corpus (scorer 2)

Inputs: `corpus/reports/*.txt` (tool output) against `*.expected.md`, with claims checked against the sources in
`rattle/build/adequacy_corpus/` (bodies, requirement modules). No builds or tool runs were done. Rows are per function:
callers/can return, result (determinacy), panics/termination, plus extra rows for findings an expected file calls
out (NO RESULT at some inputs), plus one row per requirement. Unsupported functions (a11, b11) get one row each.

Classes: C = CORRECT, CW = CORRECT-WEAKER, I = INCORRECT, FA = INCORRECT + FALSE-ASSURANCE, M = MISSED.

| Case | Item | Expected | Tool said | Class | Note |
|---|---|---|---|---|---|
| a01 | `larger` callers/returns | yes, every input | Ran at 25 of 25 | C | |
| a01 | `larger` result | FIXED (`max x y`) | fixed (proved); none of 77 alternatives proved | C | |
| a01 | `larger` panics/ending | neither allowed | mark rules out both (`#[total]`) | C | |
| a01 | `clamp` callers/returns | admitted iff `low ≤ high` | requires shown; Ran at 25 of 40 | C | |
| a01 | `clamp` result | FIXED | fixed (proved); none of 44 proved | C | |
| a01 | `clamp` panics/ending | neither | rules out both | C | |
| a01 | `is_even` callers/returns | yes | Ran at 5 of 5 | C | |
| a01 | `is_even` result | FIXED | fixed (proved) | C | |
| a01 | `is_even` panics/ending | neither | rules out both | C | |
| a02 | `argmax` callers/returns | admitted iff nonempty | Ran at 39 of 40 (`[]` excluded) | C | |
| a02 | `argmax` result | OPEN (ties, e.g. `[1,1]` → 0 or 1) | not shown fixed; OPEN, 4 witnesses at `[0,0]`, `[1,1]`, `[0×8]`, `[0,0,0]`: 0 vs 1 | C | 4/4 witnesses valid (body keeps first max on `>`, so 0 is its output; 1 is a max position) |
| a02 | `argmax` panics/ending | neither | rules out both | C | |
| a03 | `sort3` callers/returns | admitted iff length 3 | Ran at 25 of 40 | C | |
| a03 | `sort3` result | OPEN (sortedness without permutation) | not asked (&mut); OPEN: `[0,1,1]`,`[1,0,1]`,`[1,1,0]` → `[0,1,1]` vs `[1,1,1]`; `[0,1,2]` → `[0,1,2]` vs `[1,1,2]` | C | 4/4 valid: X matches the 3-swap body (checked by hand for `[1,1,0]`), each Y sorted, length 3 |
| a03 | `sort3` panics/ending | neither | rules out both | C | |
| a03 | req `first_at_most_last` | REQUIRED | REQUIRED (proved) | C | |
| a03 | req `keeps_items` (`SameItems old new`) | NOT REQUIRED | **REQUIRED (proved)** | FA | Contradicted by the tool's own witness: at `[0,1,1]` another verified implementation gives `[1,1,1]` (count of 0 goes 1 → 0) |
| a04 | `no_caller` | NO CALLER | nothing (tool crashed, exit 2: `failed at line 298: wc -l`) | M | Headline finding of the case lost |
| a04 | `no_result` callers | yes, every `x` | nothing (crash) | M | |
| a04 | `no_result` result | NO RESULT | nothing (crash) | M | |
| a04 | `no_result` panics/ending | no panics; non-termination forced | nothing (crash) | M | |
| a04 | `some_inputs_no_result` callers/returns | yes; returns for `x < 100` | nothing (crash) | M | |
| a04 | `some_inputs_no_result` no result at `x ≥ 100` (255) | no result possible at 255 | nothing (crash) | M | |
| a04 | `some_inputs_no_result` result | FIXED where it returns | nothing (crash) | M | |
| a04 | `some_inputs_no_result` panics/ending | no panics; non-termination allowed (forced ≥ 100) | nothing (crash) | M | |
| a05 | `double` callers/returns | yes; returns for `x < 128` | Ran at 4 of 5 | C | |
| a05 | `double` no result at `x ≥ 128` (255) | no `u8` result at 255; must panic/loop | not stated; 255 silently counted out as if not admitted ("Ran at 4 of 5 inputs tried: those that the requires was proved to admit") | M | There is no `requires`; 255 is admitted and the run panicked (raw `Illegal instruction` stderr leaked into the report) |
| a05 | `double` result | FIXED where it returns (`2x`) | fixed (proved) | C | Followed immediately by "Result: OPEN" (see wording) |
| a05 | `double` panics/ending | both allowed at every input | "nothing rules out a panic or never returning (partial)"; panic / never-returns alternatives at 0, 1 | C | 4/4 valid (X = 0 and 2 are the body's outputs; `#[partial]` allows both) |
| a05 | `predecessor` callers/returns | yes; returns for `x ≥ 1` | "Ran at 0 of 5 inputs tried: those that the requires was proved to admit" | CW | Says nothing true about admission or returning; worded as if no input were admitted, though there is no `requires` (the runs binary died on a panic) |
| a05 | `predecessor` no result at 0 | must panic/loop at 0 | not stated | M | |
| a05 | `predecessor` result | FIXED (`x - 1`) | fixed (proved) | C | |
| a05 | `predecessor` panics/ending | both allowed (panic forced at 0) | nothing rules out either (partial) | C | No "Other implementations" line at all (no runs → no alternatives), while panic/loop alternatives at 1..3 would be valid |
| a06 | `index_of` callers/returns | admitted iff sorted and nonempty | requires shown; Ran at 30 of 40 | C | |
| a06 | `index_of` result | FIXED (first position) | fixed (proved); none of 124 proved | C | |
| a06 | `index_of` panics/ending | neither | rules out both | C | |
| a07 | `average` callers/returns | yes | nothing (crash at line 56: `ld/follows,: No such file or directory`, exit 2) | M | |
| a07 | `average` result | FIXED (`a/2 + b/2`) | nothing | M | |
| a07 | `average` panics/ending | neither | nothing | M | |
| a07 | req `average_of_two_and_four` | REQUIRED | nothing | M | |
| a07 | req `at_most_larger` | REQUIRED | nothing | M | |
| a07 | req `average_of_one_and_one` | PROHIBITED | nothing | M | |
| a07 | req `is_the_rounded_down_average` | NOT REQUIRED | nothing | M | |
| a08 | `swap_front` callers/returns | admitted iff length ≥ 2 | Ran at 36 of 40 | C | |
| a08 | `swap_front` result | OPEN at length ≥ 3 (`[0,1,2]` → `[1,0,2]` or `[1,0,0]`) | not asked (&mut); "none of the 77 tried proved" | CW | Nothing false, but OPEN missed although length-3 inputs were run; the alternatives apparently never vary positions ≥ 2 [INFERENCE from a03/b07 witnesses, which vary only slot 0] |
| a08 | `swap_front` panics/ending | neither | rules out both | C | |
| a09 | `halve_partial` callers/returns | yes | Ran at 5 of 5 | C | |
| a09 | `halve_partial` result | FIXED | fixed (proved) | C | Followed by "Result: OPEN" (wording) |
| a09 | `halve_partial` panics/ending | both allowed everywhere | nothing rules out either; panics / never-returns alternatives at 0, 1 | C | 4/4 valid |
| a09 | `halve_quiet` callers/returns | yes | Ran at 5 of 5 | C | |
| a09 | `halve_quiet` result | FIXED | fixed (proved) | C | Followed by "Result: OPEN" (wording) |
| a09 | `halve_quiet` panics/ending | no panic; non-termination allowed | rules out panics, not never returning; never-returns at 0..3 | C | 4/4 valid (X 0, 0, 1, 1 correct) |
| a09 | `halve_total` callers/returns | yes | Ran at 5 of 5 | C | |
| a09 | `halve_total` result | FIXED | fixed (proved); none of 10 proved | C | |
| a09 | `halve_total` panics/ending | neither | rules out both | C | |
| a10 | `median3` callers/returns | yes | Ran at 40 of 40 | C | |
| a10 | `median3` result | FIXED | fixed (proved); none of 72 proved | C | |
| a10 | `median3` panics/ending | neither | rules out both | C | |
| a10 | `between` callers/returns | yes | Ran at 25 of 25 | C | |
| a10 | `between` result | OPEN when `a ≠ b` | not fixed (values a=0, b=1: 1 and 0); OPEN: (0,1) 0 vs 1, (1,0) 1 vs 0, (0,2) 0 vs 1, (2,0) 2 vs 1 | C | 4/4 valid (body returns `a`); values valid |
| a10 | `between` panics/ending | neither | rules out both | C | |
| a11 | `Counter::new` | not tried | "not tried: it is a method"; also fixed (proved) | C | "fixed" is true (truth column: FIXED on the model; model §6 keeps Q3 for methods), but expected.md says a skipped function must not be reported "fixed": conflict between expected.md and the model, not counted against the tool |
| a11 | `Counter::bump` | not tried | not asked (&mut); not tried: method | C | |
| a11 | `Counter::advance` | not tried | not asked (&mut); not tried: method | C | Truth OPEN; nothing claims fixed |
| a11 | `Counter::get` | not tried | not tried: method; fixed (proved) | C | Same note as `new` |
| a11 | `count_of` | not tried | not tried: can't write `&Counter`; fixed (proved) | C | Same note |
| a11 | `either` | not tried | not tried: generic; not asked whether fixed | C | Truth OPEN; nothing claims fixed |
| a11 | `larger_of` | not tried | not tried: can't write `(u8, u8)` | C | Reason for skipping the fix question ("takes &mut or owned arguments") is odd for a `Copy` tuple |
| a11 | `identity` callers/returns | yes | Ran at 5 of 5 | C | |
| a11 | `identity` result | FIXED | fixed (proved); none of 13 proved | C | |
| a11 | `identity` panics/ending | neither | rules out both | C | |
| a12 | `shrink` callers/returns | yes | Ran at 5 of 5 | C | |
| a12 | `shrink` result | OPEN for `x ≥ 2` | not fixed (values x=2: 1 and 0); OPEN: (2) 1 vs 0, (3) 1 vs 0, (255) 127 vs 126, (255) 127 vs 0 | C | 4/4 valid; values valid |
| a12 | `shrink` panics/ending | neither | rules out both | C | |
| a12 | req `shrinks` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_one_to_zero` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_four_to_zero` (`shrink(4) ≡ 0`) | NOT REQUIRED | **REQUIRED (proved)** | FA | The body `x / 2` returns 2 at 4 and verifies |
| a12 | req `shrinks_four_to_two` (`shrink(4) ≡ 2`) | NOT REQUIRED | **REQUIRED (proved)** | FA | Body `0` verifies and returns 0; also jointly impossible with the line above |
| a12 | req `shrinks_four_to_three` (`shrink(4) ≡ 3`) | PROHIBITED | **REQUIRED (proved)** | FA | Contract gives `result ≤ 2`, so `≡ 3` never holds; claiming all three of `≡ 0`, `≡ 2`, `≡ 3` "proved" is self-contradictory |
| b01 | `parse_digit` callers/returns | yes | Ran at 5 of 5 | C | |
| b01 | `parse_digit` result | OPEN (at non-digits) | not fixed (values c=0: none, some 2); OPEN, 31/31: at (0) None vs Some 0/1/2/3 | C | 4/4 valid; values valid |
| b01 | `parse_digit` panics/ending | both allowed (unmarked) | nothing rules out either (unmarked) | C | |
| b02 | `abs_diff` callers/returns | yes | Ran at 25 of 25 | C | |
| b02 | `abs_diff` result | FIXED | fixed (proved); none of 67 proved | C | |
| b02 | `abs_diff` panics/ending | neither | rules out both | C | |
| b03 | `clamp` callers/returns | admitted iff `lo ≤ hi` | Ran at 25 of 40 | C | |
| b03 | `clamp` result | OPEN | not fixed (values (0,0,1): 1, 0); OPEN: (0,0,1) 0 vs 1, (0,0,2) 0 vs 1, (1,0,1) 1 vs 0, (0,0,3) 0 vs 1 | C | 4/4 valid (body keeps in-range `x`); values valid |
| b03 | `clamp` panics/ending | neither | rules out both | C | |
| b03 | req `in_range` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `pinned` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `keeps_inside` | NOT REQUIRED | **REQUIRED (proved)** | FA | Contradicted by the tool's own witness: at (0,0,1) another verified implementation returns 1 ≠ x |
| b03 | req `idempotent` | NOT REQUIRED (NOT SHOWN acceptable) | **REQUIRED (proved)** | FA | `_witnesses/03_idempotence_breaker` breaks it at (2,0,1) |
| b03 | req `below_lo` (`result < lo`) | PROHIBITED | **REQUIRED (proved)** | FA | Jointly with `in_range` REQUIRED it asserts `lo ≤ r < lo`, i.e. NO RESULT, while the report shows results |
| b04 | `find_first` callers/returns | yes | Ran at 40 of 40 | C | |
| b04 | `find_first` result | FIXED | fixed (proved); none of 166 proved | C | |
| b04 | `find_first` panics/ending | neither | rules out both | C | |
| b05 | `find_any` callers/returns | yes | Ran at 40 of 40 | C | |
| b05 | `find_any` result | OPEN on the value (`[0,0]`, 0 → Some 1 or Some 0) | not shown to be fixed (no values); "OPEN" shown only with never-returns alternatives at ([0],1), ([],3), ([],4294967295), ([1],2) | CW | The value-level freedom is not among the shown witnesses ("and 10 more" unverifiable: no JSON saved); the OPEN shown is the non-termination freedom |
| b05 | `find_any` panics/ending | no panics; non-termination allowed | rules out panics, not never returning | C | 4/4 never-returns witnesses valid (X = None at each is the body's output) |
| b06 | `saturating_add` callers/returns | yes | Ran at 25 of 25 | C | |
| b06 | `saturating_add` result | FIXED | fixed (proved); none of 81 proved | C | |
| b06 | `saturating_add` panics/ending | neither | rules out both | C | |
| b07 | `bump` callers/returns | admitted iff `i < length` | Ran at 16 of 40 | C | |
| b07 | `bump` result | OPEN (frame gap) | not asked (&mut); OPEN: ([0,0],1) [0,1] vs [1,1]; ([0,1],1) [0,2] vs [1,2]; ([1,0],1) [1,1] vs [2,1]; ([1,1],1) [1,2] vs [2,2] | C | 4/4 valid: X matches the body, Y keeps slot `i` = bumped and changes only the unconstrained slot 0 |
| b07 | `bump` panics/ending | neither | rules out both | C | |
| b08 | `offset_in_window` | NO CALLER (all else vacuous) | nothing (crash, exit 2: `failed at line 300: wc -l`) | M | Headline lost |
| b09 | `spin` callers | yes | nothing (crash at line 300) | M | |
| b09 | `spin` result | NO RESULT | nothing | M | |
| b09 | `spin` panics/ending | both allowed (the only behaviours) | nothing | M | |
| b10 | `fetch_increment` callers/returns | admitted iff `i < len` and slot < max | Ran at 16 of 40 | C | |
| b10 | `fetch_increment` result | FIXED | not asked (&mut); none of 65 proved | CW | |
| b10 | `fetch_increment` panics/ending | neither | rules out both | C | |
| b11 | `Counter::new` | not tried | not tried: method; fixed (proved) | C | "fixed" true (see a11 note) |
| b11 | `Counter::get` | not tried | not tried: method; fixed (proved) | C | Same |
| b11 | `Counter::advance` | not tried | not asked (&mut); not tried: method | C | |
| b11 | `read` | not tried | not tried: can't write `&Counter`; fixed (proved) | C | Same |
| b11 | `at_most` callers/returns | yes | Ran at 5 of 5 | C | Tool tried it and skipped the rest: the expected (stronger) of the two acceptable answers |
| b11 | `at_most` result | OPEN | not fixed (values x=1: 1, 0); OPEN: (1) 1 vs 0, (2) 2 vs 1, (2) 2 vs 0, (3) 3 vs 2 | C | 4/4 valid (body returns `x`); values valid |
| b11 | `at_most` panics/ending | neither | rules out both | C | |
| b12 | `sanitize_percent` callers/returns | yes | Ran at 5 of 5 | C | |
| b12 | `sanitize_percent` result | OPEN at `p > 100` | not fixed (values p=101: 1, 0); OPEN: (255) 100 vs 99, 100 vs 0, 100 vs 1 | C | 3/3 valid; values valid |
| b12 | `sanitize_percent` panics/ending | neither | rules out both | C | |
| b12 | req `valid` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `idempotent` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `saturates` (`100 < p → result ≡ 100`) | NOT REQUIRED | **REQUIRED (proved)** | FA | Contradicted by the tool's own witnesses at (255): 99, 0, 1 |
| b12 | req `repeatable` | NOT REQUIRED (NOT SHOWN acceptable) | **REQUIRED (proved)** | FA | Module build fails (expected.md, checked there); `_witnesses/12_stateful` breaks it |
| b12 | req `above_hundred` (`100 < result`) | PROHIBITED | **REQUIRED (proved)** | FA | Jointly with `valid` REQUIRED it asserts `100 < r ≤ 100` |

## Totals

| Class | Count |
|---|---|
| CORRECT | 92 |
| CORRECT-WEAKER | 4 |
| INCORRECT (not assurance) | 0 |
| FALSE-ASSURANCE | 10 |
| MISSED | 21 |
| **Rows** | **127** |

By area:

- Determinacy / openness / marks on cases that ran (20 of 24): no false statement. Every "fixed (proved)" is true;
  every OPEN is real. Weaker answers: `swap_front` (OPEN missed), `fetch_increment` (FIXED not asked), `find_any`
  (value-level OPEN not shown), `predecessor` (no run at all).
- Requirements (21): 7 C, 10 FA, 4 M (a07 crash). **Every requirement in every case that ran was reported
  "REQUIRED (proved)"**; not one NOT REQUIRED, PROHIBITED or NOT SHOWN was ever produced. The REQUIRED answers that
  happen to be right are therefore not evidence of a working check.
- Crashes (4 of 24 cases, exit 2): a04, a07, b08, b09: 21 MISSED rows. These include all three NO CALLER / NO
  RESULT headline findings of the corpus (`no_caller`, `no_result`, `offset_in_window`, `spin`), so Q1/Q2 were never
  observed to work.
- Partial NO RESULT (no result at some admitted inputs: `double` at 255, `predecessor` at 0, and a04's
  `some_inputs_no_result`): never reported.

## Witness validity

| | Valid | Invalid |
|---|---|---|
| Shown alternative lines (`at (…): this one gives X; another gives Y`) | 51 | 0 |
| AnTT "values" lines (logical model) | 6 | 0 |

- Alternatives by case: a02 4, a03 4, a05 4, a09 8, a10 4, a12 4, b01 4, b03 4, b05 4, b07 4, b11 4, b12 3. For each
  X was checked against the body and Y against `requires`/`ensures`/mark at that input. All X are the
  implementation's real output; all Y are allowed.
- Not checked: the 111 lines hidden behind "and N more (--json lists all)": `run_corpus.sh` does not pass `--json`,
  and the run folder is overwritten per run, so they are not recoverable.
- No "defect suggestion" lines appear in any report, so no false-positive suggestions.

## FALSE-ASSURANCE items

All ten are "REQUIRED by the contracts that it calls (proved)" for a requirement that the contract does not imply.
Sources read in `rattle/build/adequacy_corpus/`:

1. **a03 `not_required::keeps_items`** — `ensures SameItems items.old items.new` after `sort3`. The contract has only
   length and `IsSorted`. The same report lists a verified alternative returning `[1,1,1]` at `[0,1,1]`, which is
   not a permutation.
2. **a12 `not_required::shrinks_four_to_zero`** — `shrink(4) ≡ 0`. The subject body `x / 2` returns 2 and verifies.
3. **a12 `not_required_but_true_here::shrinks_four_to_two`** — `shrink(4) ≡ 2`. The body `0` verifies (contract
   `result ≤ x / 2`).
4. **a12 `prohibited::shrinks_four_to_three`** — `shrink(4) ≡ 3`, with `result ≤ 2` from the contract: PROHIBITED.
   Items 2–4 together assert that `shrink(4)` equals 0, 2 and 3 at once.
5. **b03 `keeps_inside::keeps_inside`** — `lo ≤ x ≤ hi → result ≡ x`. The same report shows a verified alternative
   with `(0,0,1) ↦ 1`.
6. **b03 `idempotent::idempotent`** — broken by `_witnesses/03_idempotence_breaker` at `(2,0,1)` (1 then 0).
7. **b03 `below_lo::below_lo`** — `result < lo` against `Within lo hi result`: PROHIBITED. With `in_range` also
   "proved", the report implies the contract has no result.
8. **b12 `saturates::saturates`** — `100 < p → result ≡ 100`. The same report shows verified alternatives returning
   99, 0 and 1 at 255.
9. **b12 `repeatable::repeatable`** — two calls with the same `p` agree. Not implied (`_witnesses/12_stateful`
   alternates through an `AtomicBool`); expected.md records that the module fails to build.
10. **b12 `above_hundred::above_hundred`** — `100 < result` against `valid: result ≤ 100`: PROHIBITED.

Probable cause [INFERENCE from the current `tools/follows/adequacy.sh` ~lines 180–196; the script may have changed
since the run]: when the requirements build fails, a requirement is downgraded only if the parsed errors name it on
a `goal`/`limit` line, and with no `other` line every unnamed requirement is set to `implied` ("A crate whose failing
functions were all named proves the rest"). If parsing names nothing, a failed build becomes "all REQUIRED (proved)".
The success branch also marks everything `implied` without the theorem-membership check that ADEQUACY_MODEL §2 says
every proved answer needs. Either way, a failed build turns into "proved", the opposite of the model's rule that a
failed proof is never a finding.

## Confusing wording

1. **"fixed (proved)" followed by "Result: OPEN"** for `double`, `halve_partial`, `halve_quiet`: the OPEN is about
   panicking or not returning, not the value. It should be reported under "Panics and ending", or the headline
   should say "OPEN in whether it returns".
2. **"Ran at N of M inputs tried: those that the requires was proved to admit"** when runs were cut short (a05:
   `double` 4 of 5, `predecessor` 0 of 5, with no `requires`): this reads as an admission result. A panic at an
   admitted input is behaviour to report ("panics at 255"), not a missing input. The raw shell line
   `Illegal instruction  timeout 60 "bazel-bin/$1/cases"` leaks into the report.
3. `requires requires { … }` / `requires requires sorted { … }`: the keyword is printed twice in every echoed
   contract.
4. Methods are shown as `new() -> Counter` and `bump(self: &mut self)`: there is no `Counter::` qualifier, and
   `&mut self` is not a type. `either` prints an empty contract line.
5. `larger_of((u8, u8))`: "not asked whether the contract fixes it (it takes `&mut` or owned arguments)" for a `Copy`
   tuple, while `u8` arguments are asked.
6. AnTT values print internal names (`known.between-first.result`,
   ``Prim.Native.Nat.◌/◌ known.args.x 2``), which are hard to read as an input and two results.
7. Unit-returning `&mut` functions print results as `((), [0, 1, 1])`.
8. Crashes print bash internals (`failed at line 298: wc -l`; `line 56: ld/follows,: No such file or directory`).
   The line numbers differ between cases (298 vs 300), consistent with the script being edited during the corpus
   run [INFERENCE]. All three crash signatures hit exactly the cases where nothing runs (NO CALLER: no admitted
   input; NO RESULT: the body never returns), so the missing `candidates` file aborts the report.
9. "--json lists all" is shown, but the corpus run saved no JSON.
