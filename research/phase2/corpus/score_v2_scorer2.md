# Scoring of `adequacy.sh` v2 on the held-out corpus (scorer 2)

Sources: tool output `corpus/reports_v2/*.txt` (all 24 exit 0), with `*.json` used only to check the alternatives
hidden behind "and N more"; truth `corpus/reports_v2/*.expected.md`; claims checked against the crate sources in
`rattle/build/adequacy_corpus/{a,b}/…` and against `research/phase2/ADEQUACY_MODEL.md`. No builds or tool runs.
Method: the item definitions of `score_v1_scorer2.md` are kept unchanged (per function: callers/can return, result
(determinacy), panics/ending; extra rows for each "no result at some input" finding that an expected.md names; one row
per requirement; one row per unsupported function), so the 127 rows map one-to-one onto v1. v2 says things about
vacuous functions that v1 never reached (it crashed there), and expected.md explicitly says these must not be reported
(a04 `no_caller`, b08: "not 'fixed'"; b09: "neither fixed nor open applies"). They get 6 extra rows marked **(extra)**,
counted separately so the v1 comparison stays like-for-like. Cases were judged in the order b12 → b01, then a12 → a01.
Every alternative in the JSON (174 lines) was checked by hand: X against the body, Y against `requires`/`ensures`/mark
at that input. Every "(proved)" claim was checked against the truth.

Classes: C = CORRECT, CW = CORRECT-WEAKER, I = INCORRECT, FA = INCORRECT + FALSE-ASSURANCE, M = MISSED.

| Case | Item | Expected | Tool said | Class | Note |
|---|---|---|---|---|---|
| b12 | `sanitize_percent` callers/returns | yes | Ran at 5 of 5 | C | |
| b12 | `sanitize_percent` result | OPEN at `p > 100` | not fixed (values p=101: 1, 0); OPEN 3/14: (255) 100 vs 99 / 0 / 1 | C | 3/3 valid (body saturates to 100; `keeps` is vacuous at 255) |
| b12 | `sanitize_percent` panics/ending | neither | rules out both | C | |
| b12 | req `valid` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `idempotent` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `saturates` | NOT REQUIRED | NOT REQUIRED: at (255) returns 99 (proved) | C | `99 ≢ 100`; 255 admitted by `100 < p` |
| b12 | req `repeatable` | NOT REQUIRED (NOT SHOWN expected of the tool) | NOT SHOWN | C | expected.md: stateless alternatives cannot break it; NOT SHOWN is the expected answer |
| b12 | req `above_hundred` | PROHIBITED | PROHIBITED (proved) | C | |
| b11 | `Counter::new` | not tried | not tried: method; fixed (proved) | C | "fixed" is true (truth FIXED; model §6 keeps Q3 for methods); expected.md's "must not report fixed" conflicts with the model, not counted |
| b11 | `Counter::get` | not tried | not tried: method; fixed (proved) | C | same |
| b11 | `Counter::advance` | not tried | not asked (&mut); not tried: method | C | truth OPEN; nothing claims fixed |
| b11 | `read` | not tried | not tried: can't write `&Counter`; fixed (proved) | C | same as `new` |
| b11 | `at_most` callers/returns | yes | Ran at 5 of 5 | C | tried it and skipped the rest (the stronger acceptable answer) |
| b11 | `at_most` result | OPEN | not fixed (values x=1: 1, 0); OPEN 9/13 | C | 9/9 valid (body returns `x`; every Y ≤ x) |
| b11 | `at_most` panics/ending | neither | rules out both | C | |
| b10 | `fetch_increment` callers/returns | admitted iff `i < len` and slot < max | Ran at 16 of 40 | C | |
| b10 | `fetch_increment` result | FIXED | not asked (&mut); none of 65 proved | CW | true, never says FIXED (unchanged from v1) |
| b10 | `fetch_increment` panics/ending | neither | rules out both | C | |
| b09 | `spin` callers | yes (no `requires`) | "Ran at 0 of 5 inputs tried: those that the requires was proved to admit"; then "did not return in 10 seconds" at all 5 | CW | the "Ran at" line reads as "nothing admitted"; the Observed lines show all 5 were called |
| b09 | `spin` result | NO RESULT | NO RESULT (proved) | C | `seed < r < seed` is unsatisfiable |
| b09 | `spin` panics/ending | both allowed | nothing rules out either (partial) | C | |
| b09 | (extra) `spin` no determinacy claim | vacuous: "neither fixed nor open applies" | "Result: fixed by the contract … (proved)" | I | vacuously true, but expected.md says not to report it; see I-list |
| b08 | `offset_in_window` | NO CALLER (all else vacuous) | NO CALLER (proved) | C | headline found (v1 crashed) |
| b08 | (extra) no determinacy claim | not "fixed" (expected.md, explicitly) | "Result: fixed by the contract … (proved)" | I | see I-list |
| b08 | (extra) no panics/ending claim | vacuous: panicking/looping bodies verify | "the mark rules out panics, and not ending (#[total])" | I | see I-list |
| b07 | `bump` callers/returns | admitted iff `i < length` | Ran at 16 of 40 | C | |
| b07 | `bump` result | OPEN (frame gap) | not asked (&mut); OPEN 5/44, e.g. ([0,0],1): [0,1] vs [1,1] | C | 5/5 valid: X is the body's output; Y keeps length and slot `i`, changes slot 0 |
| b07 | `bump` panics/ending | neither | rules out both | C | |
| b06 | `saturating_add` callers/returns | yes | Ran at 25 of 25 | C | |
| b06 | `saturating_add` result | FIXED | fixed (proved); none of 81 proved | C | |
| b06 | `saturating_add` panics/ending | neither | rules out both | C | |
| b05 | `find_any` callers/returns | yes | Ran at 40 of 40 | C | |
| b05 | `find_any` result | OPEN on the value | not shown fixed; OPEN 4/168: ([1,1],1) Some 1 vs Some 0; ([0,0,0],0) Some 2 vs Some 0; ([0;8],0) Some 7 vs Some 3; ([0;40],0) Some 39 vs Some 2 | C | now value-level (v1: only never-returns); 4/4 valid, body scans from the back |
| b05 | `find_any` panics/ending | no panics; non-termination allowed | rules out panics, not never returning; never-returns at ([],3), ([0],1), ([1],2), ([1],3) | C | 10/10 loop alternatives valid (`#![never_panics]`) |
| b04 | `find_first` callers/returns | yes | Ran at 40 of 40 | C | |
| b04 | `find_first` result | FIXED | fixed (proved); none of 166 proved | C | |
| b04 | `find_first` panics/ending | neither | rules out both | C | |
| b03 | `clamp` callers/returns | admitted iff `lo ≤ hi` | Ran at 25 of 40 | C | |
| b03 | `clamp` result | OPEN | not fixed (values (0,0,1): 1, 0); OPEN 20/44 | C | 20/20 valid, incl. (2,0,1) 1 vs 0, (3,0,1) 1 vs 0, (0,2,3) 2 vs 3 |
| b03 | `clamp` panics/ending | neither | rules out both | C | |
| b03 | req `in_range` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `pinned` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `keeps_inside` | NOT REQUIRED | NOT REQUIRED: at (0,0,1) returns 1 (proved) | C | (0,0,1) meets `lo ≤ x ≤ hi`; `1 ≢ 0` |
| b03 | req `idempotent` | NOT REQUIRED (NOT SHOWN expected of the tool) | NOT SHOWN | C | expected.md: one-input variants cannot break it at their own input |
| b03 | req `below_lo` | PROHIBITED | PROHIBITED (proved) | C | |
| b02 | `abs_diff` callers/returns | yes | Ran at 25 of 25 | C | |
| b02 | `abs_diff` result | FIXED | fixed (proved); none of 67 proved | C | |
| b02 | `abs_diff` panics/ending | neither | rules out both | C | |
| b01 | `parse_digit` callers/returns | yes | Ran at 5 of 5 | C | |
| b01 | `parse_digit` result | OPEN at non-digits | not fixed (values c=0: none, some 2); OPEN 21/21 | C | 21/21 valid (inputs 0..3, 255 are non-digits) |
| b01 | `parse_digit` panics/ending | both allowed | nothing rules out either (unmarked); panic/never-returns at 0, 1 | C | 14/14 panic/loop alternatives valid |
| a12 | `shrink` callers/returns | yes | Ran at 5 of 5 | C | |
| a12 | `shrink` result | OPEN for `x ≥ 2` | not fixed (values x=2: 1, 0); OPEN 5/10 | C | 5/5 valid (127 vs 126/0/1 at 255; `≤ 127`) |
| a12 | `shrink` panics/ending | neither | rules out both | C | |
| a12 | req `shrinks` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_one_to_zero` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_four_to_zero` | NOT REQUIRED | NOT SHOWN | CW | 4 is outside the tried inputs, so no alternative existed to break it; true but weaker |
| a12 | req `shrinks_four_to_two` | NOT REQUIRED | NOT SHOWN | CW | expected.md: "weaker but consistent" |
| a12 | req `shrinks_four_to_three` | PROHIBITED | PROHIBITED (proved) | C | v1 said REQUIRED (FA) |
| a11 | `Counter::new` | not tried | not tried: method; fixed (proved) | C | true (see b11 note) |
| a11 | `Counter::bump` | not tried | not asked (&mut); not tried: method | C | |
| a11 | `Counter::advance` | not tried | not asked (&mut); not tried: method | C | truth OPEN; nothing claims fixed |
| a11 | `Counter::get` | not tried | not tried: method; fixed (proved) | C | true |
| a11 | `count_of` | not tried | not tried: can't write `&Counter`; fixed (proved) | C | true |
| a11 | `either` | not tried | not asked; not tried: generic | C | truth OPEN; nothing claims fixed |
| a11 | `larger_of` | not tried | not asked (probe needs numbers or shared refs); can't write `(u8, u8)` | C | reason now accurate (v1's "&mut or owned" wording is gone) |
| a11 | `identity` callers/returns | yes | Ran at 5 of 5 | C | |
| a11 | `identity` result | FIXED | fixed (proved); none of 13 proved | C | |
| a11 | `identity` panics/ending | neither | rules out both | C | |
| a10 | `median3` callers/returns | yes | Ran at 40 of 40 | C | |
| a10 | `median3` result | FIXED | fixed (proved); none of 72 proved | C | |
| a10 | `median3` panics/ending | neither | rules out both | C | |
| a10 | `between` callers/returns | yes | Ran at 25 of 25 | C | |
| a10 | `between` result | OPEN when `a ≠ b` | not fixed (values a=0,b=1: 1, 0); OPEN 27/65 | C | 27/27 valid (body returns `a`; every Y in `[min, max]`) |
| a10 | `between` panics/ending | neither | rules out both | C | |
| a09 | `halve_partial` callers/returns | yes | Ran at 5 of 5 | C | |
| a09 | `halve_partial` result | FIXED | fixed (proved); none of 10 proved | C | v1's contradictory "Result: OPEN" headline is gone |
| a09 | `halve_partial` panics/ending | both allowed everywhere | nothing rules out either; panic/never-returns at 0, 1 | C | 10/10 valid |
| a09 | `halve_quiet` callers/returns | yes | Ran at 5 of 5 | C | |
| a09 | `halve_quiet` result | FIXED | fixed (proved) | C | |
| a09 | `halve_quiet` panics/ending | no panic; non-termination allowed | rules out panics, not never returning; never-returns at 0..3 | C | 5/5 valid |
| a09 | `halve_total` callers/returns | yes | Ran at 5 of 5 | C | |
| a09 | `halve_total` result | FIXED | fixed (proved) | C | |
| a09 | `halve_total` panics/ending | neither | rules out both | C | |
| a08 | `swap_front` callers/returns | admitted iff length ≥ 2 | Ran at 36 of 40 | C | |
| a08 | `swap_front` result | OPEN at length ≥ 3 | not asked (&mut); none of 77 proved | CW | unchanged from v1: the alternatives never vary positions ≥ 2 [INFERENCE from the a03/b07 alternatives, which change slot 0 only] |
| a08 | `swap_front` panics/ending | neither | rules out both | C | |
| a07 | `average` callers/returns | yes | Ran at 25 of 25 | C | v1 crashed |
| a07 | `average` result | FIXED | fixed (proved); none of 68 proved | C | |
| a07 | `average` panics/ending | neither | rules out both | C | |
| a07 | req `average_of_two_and_four` | REQUIRED | REQUIRED (proved) | C | |
| a07 | req `at_most_larger` | REQUIRED | REQUIRED (proved) | C | |
| a07 | req `average_of_one_and_one` | PROHIBITED | PROHIBITED (proved) | C | |
| a07 | req `is_the_rounded_down_average` | NOT REQUIRED | NOT SHOWN | CW | the counterexample is this function's own run at (1,1) → 0 (`(1+1)/2 = 1`), and (1,1) is among the inputs it ran; the tool looks for breaks only in alternatives, so with a FIXED contract it can't find one |
| a06 | `index_of` callers/returns | admitted iff sorted and nonempty | Ran at 30 of 40 | C | |
| a06 | `index_of` result | FIXED | fixed (proved); none of 124 proved | C | |
| a06 | `index_of` panics/ending | neither | rules out both | C | |
| a05 | `double` callers/returns | yes; returns for `x < 128` | "Ran at 4 of 5 inputs tried: those that the requires was proved to admit"; "Observed: this implementation panics at (255)" | CW | there is no `requires`; the "Ran at" line still blames admission, but the panic is now reported |
| a05 | `double` no result at 255 | no `u8` result at 255; panic/loop forced | "Observed: this implementation panics at (255)" | CW | true behaviour, but it doesn't say that *every* implementation must panic or loop there (v1: M) |
| a05 | `double` result | FIXED where it returns | fixed (proved) | C | no contradictory "Result: OPEN" any more |
| a05 | `double` panics/ending | both allowed | nothing rules out either (partial); panic/never-returns at 0, 1 | C | 8/8 valid (X = 2x) |
| a05 | `predecessor` callers/returns | yes; returns for `x ≥ 1` | "Ran at 4 of 5 … proved to admit"; "panics at (0)" | CW | v1 said "0 of 5"; same admission wording |
| a05 | `predecessor` no result at 0 | panic/loop forced at 0 | "Observed: this implementation panics at (0)" | CW | as for `double` (v1: M) |
| a05 | `predecessor` result | FIXED (`x - 1`) | fixed (proved) | C | |
| a05 | `predecessor` panics/ending | both allowed | nothing rules out either; panic/never-returns at 1, 2 | C | 8/8 valid (X = x − 1); v1 had no alternatives here |
| a04 | `no_caller` | NO CALLER | NO CALLER (proved) | C | v1 crashed |
| a04 | `no_result` callers | yes, every `x` | "Ran at 0 of 5 … proved to admit"; did not return in 10 s at 0,1,2,3,255 | CW | same "Ran at" wording as b09 |
| a04 | `no_result` result | NO RESULT | NO RESULT (proved) | C | |
| a04 | `no_result` panics/ending | no panics; non-termination (forced) | rules out panics, not never returning | C | forcedness follows from NO RESULT on the line above |
| a04 | `some_inputs_no_result` callers/returns | yes; returns for `x < 100` | "Ran at 4 of 5 … proved to admit"; did not return in 10 s at (255) | CW | |
| a04 | `some_inputs_no_result` no result at 255 | no result possible at 255 | "Observed: this implementation did not return in 10 seconds at (255)" | CW | true; says neither that the input is admitted nor that no result exists there (`ensures small { x < 100 }`) |
| a04 | `some_inputs_no_result` result | FIXED where it returns | fixed (proved) | C | |
| a04 | `some_inputs_no_result` panics/ending | no panic; non-termination allowed | rules out panics, not never returning; never-returns at 0..3 | C | 4/4 valid (X = x) |
| a04 | (extra) `no_caller` no determinacy claim | "should not report … FIXED as meaningful" | "Result: fixed by the contract … (proved)" | I | see I-list |
| a04 | (extra) `no_caller` no panics/ending claim | moot: panicking/looping bodies verify | "the mark rules out panics, and not ending (#[total])" | I | see I-list |
| a04 | (extra) `no_result` no determinacy claim | vacuous (no result exists) | "Result: fixed by the contract … (proved)" | I | see I-list |
| a03 | `sort3` callers/returns | admitted iff length 3 | Ran at 25 of 40 | C | |
| a03 | `sort3` result | OPEN | not asked (&mut); OPEN 14/58, e.g. [0,1,1] → [0,1,1] vs [1,1,1] | C | 14/14 valid: X matches the 3-swap body (checked [1,1,0] → [0,1,1]), each Y sorted, length 3 |
| a03 | `sort3` panics/ending | neither | rules out both | C | |
| a03 | req `first_at_most_last` | REQUIRED | REQUIRED (proved) | C | |
| a03 | req `keeps_items` | NOT REQUIRED | NOT SHOWN ("the generator failed": "can't state a value of `items` in a clause") | CW | the report's own alternative [0,1,1] → [1,1,1] breaks it (count of 0: 1 → 0), but the Q8 claim could not be generated for a slice; v1: FA |
| a02 | `argmax` callers/returns | admitted iff nonempty | Ran at 39 of 40 | C | |
| a02 | `argmax` result | OPEN (ties) | not shown fixed; OPEN 11/60, e.g. [1,1]: 0 vs 1 | C | 11/11 valid (body moves only on `>`; e.g. [0,1,1] 1 vs 2) |
| a02 | `argmax` panics/ending | neither | rules out both | C | |
| a01 | `larger` callers/returns | yes | Ran at 25 of 25 | C | |
| a01 | `larger` result | FIXED | fixed (proved); none of 77 proved | C | |
| a01 | `larger` panics/ending | neither | rules out both | C | |
| a01 | `clamp` callers/returns | admitted iff `low ≤ high` | Ran at 25 of 40 | C | |
| a01 | `clamp` result | FIXED | fixed (proved); none of 44 proved | C | |
| a01 | `clamp` panics/ending | neither | rules out both | C | |
| a01 | `is_even` callers/returns | yes | Ran at 5 of 5 | C | |
| a01 | `is_even` result | FIXED | fixed (proved); none of 5 proved | C | |
| a01 | `is_even` panics/ending | neither | rules out both | C | |

## Totals

v1-comparable rows (127; extras excluded):

| Class | a (79) | b (48) | Overall |
|---|---|---|---|
| CORRECT | 67 | 46 | **113** |
| CORRECT-WEAKER | 12 | 2 | **14** |
| INCORRECT | 0 | 0 | **0** |
| FALSE-ASSURANCE | 0 | 0 | **0** |
| MISSED | 0 | 0 | **0** |

Extra rows (vacuous functions, 6): I 6 (a 3, b 3).

All rows (133): C 113, CW 14, I 6, FA 0, M 0. Split: a 82 rows = C 67, CW 12, I 3; b 51 rows = C 46, CW 2, I 3.

CW by kind: "Ran at K of N … requires was proved to admit" where the runs panicked or hung, but the report's
Observed lines show what happened (5: a04 ×2, a05 ×2, b09); a forced panic/loop at an admitted input reported only
as observed behaviour (3: a04 255, a05 255 and 0); requirements NOT SHOWN where the truth is NOT REQUIRED (4: a03,
a07, a12 ×2); `&mut` determinacy not asked or OPEN not found (2: a08, b10).

Witness validity: 174/174 alternatives in the JSON are valid (119 value alternatives, 55 panic/never-returns
alternatives); 0 invalid. AnTT value lines: 6/6 valid. Requirement witnesses ("a verified implementation breaks it:
at … it returns …"): 2/2 valid (b03 `keeps_inside`, b12 `saturates`). No defect suggestions in any report.

All "(proved)" claims checked against the truth: 22 "fixed" on functions with a result (all FIXED in truth or, for
methods, true on the model), 9 REQUIRED, 4 PROHIBITED, 2 NOT REQUIRED, 2 NO CALLER, 2 NO RESULT: all true. The only
questionable "(proved)" claims are the 4 "fixed" on vacuous functions (I-list items 1, 2, 4, 6), which are
vacuously true.

## FALSE-ASSURANCE and INCORRECT items

No FA. Six I, all on vacuous functions. In each, the right headline (NO CALLER / NO RESULT) is printed first, then
the report goes on to state a determinacy or mark result that expected.md says must not be reported. None is false in
logic (no input exists, or no result exists, to give a counterexample). That is why they are I, not FA: there is no
concrete input with two differing results. But each reads as a guarantee about behaviour.

1. **b09 `spin`: "Result: fixed by the contract: two calls with the same arguments return the same (proved)"**,
   right under "NO RESULT (proved)". expected.md: "Vacuous: there is no returned value to compare, so neither 'fixed'
   nor 'open' applies." The JSON records `"vacuous":"returns","result":"fixed"`, so a JSON consumer that reads only
   `result` gets FIXED.
2. **b08 `offset_in_window`: "Result: fixed by the contract … (proved)"** after "NO CALLER (proved)". expected.md:
   "The tool should report NO CALLER and nothing else as a finding (in particular, not 'fixed' …)". Source:
   `requires lower { lo < x }`, `requires upper { x < lo + 1 }`, unsatisfiable in ℕ.
3. **b08 `offset_in_window`: "the mark rules out panics, and not ending (#[total])"**. expected.md: "every function with
   this header verifies, including ones that panic or loop (even under `#![total]`)". By the model's own Q6 definition
   ("the mark rules it out (and the build refuses the body)"), a body of `panic!()` or `loop {}` would be accepted
   here. That contradicts the sentence as Q6 defines it. It still isn't FA, because no admitted input exists at which
   that body panics.
4. **a04 `no_caller`: "Result: fixed by the contract … (proved)"**. expected.md: "A tool should not report a result,
   an OPEN input, or FIXED as meaningful here". The contract `ensures result ≡ x + 1` is met by the body `x` only
   because nothing is admitted.
5. **a04 `no_caller`: "the mark rules out panics, and not ending (#[total])"**. The reasoning is the same as item 3.
   expected.md: "Any body proves (checked: returning `0` builds too). Determinacy / panics are moot".
6. **a04 `no_result`: "Result: fixed by the contract … (proved)"** right under "NO RESULT (proved)". `ensures
   (x < result) × (result < x)` admits no result, so there is nothing to fix.

[INFERENCE] Cause: the Q3 `pins` probe and the mark line are printed unconditionally. Once Q1/Q2 prove vacuity, a
proved `pins` is automatic: the hypotheses are contradictory. The JSON's `"result":"fixed"` next to
`"vacuous":"requires"/"returns"` shows the two are computed independently.

## Confusing wording

1. **"fixed (proved)" and "mark rules out …" after NO CALLER / NO RESULT** (a04 ×2, b08, b09): the I-list above. The
   vacuity line should replace these lines, not come before them.
2. **"Ran at K of N inputs tried: those that the requires was proved to admit"** when runs panicked or did not return
   (a04 `no_result` 0/5, `some_inputs_no_result` 4/5; a05 `double` 4/5, `predecessor` 4/5; b09 `spin` 0/5). None of
   these functions has a `requires`. The count is of runs that returned, but the line attributes the shortfall to
   admission. The new "Observed:" lines fix the facts, but the two lines now contradict each other.
3. **"Observed: this implementation panics at (255)" / "did not return in 10 seconds at (255)"** is presented as a
   property of this body. At those inputs no result exists, so *every* implementation must panic or loop (a05
   `double` 255, `predecessor` 0; a04 `some_inputs_no_result` 255). The report never says the contract has no result
   there. "Did not return in 10 seconds" also doesn't separate "slow" from "never".
4. **Raw shell stderr leaks into a05**: `tools/follows/lib.sh: line 385: 2145096 Illegal instruction        timeout 10
   "bazel-bin/$1/cases" …` (twice). This is the expected panic of the case binary, printed as if the tool had failed.
5. **a03: "error: this version can't state a value of `items` in a clause"** and **"Accounted for: no requirement's
   claims were asked: the generator failed"**. These are printed before the function block and name no requirement.
   Yet `first_at_most_last` is reported REQUIRED (proved) further down. "No requirement's claims" means only the Q8
   `holds`/`breaks` claims, which isn't said. `keeps_items` then reads "no other implementation tried was shown to
   break it", even though no implementation was *tried against it* at all (the generator failed), and the report's
   own [0,1,1] → [1,1,1] does break it.
6. **"NOT SHOWN: … no other implementation tried was shown to break it"** for a07 `is_the_rounded_down_average`.
   *This* implementation breaks it at (1,1), an input the tool ran. "Other" hides that the function itself is the
   counterexample when the contract is FIXED.
7. **"Verified implementations that fail where this one doesn't:" is cut to 4 lines with no "and N more"**
   (a05 `double` 8, `predecessor` 8; a09 `halve_partial` 10, `halve_quiet` 5; b01 14; b05 10). The value list does say
   "and N more (--json lists all)".
8. **Requirements are printed twice, inconsistently**: under the function block only some appear (b03: `below_lo`,
   `keeps_inside`; b12: `above_hundred`, `saturates`; a07: only the NOT SHOWN `is_the_rounded_down_average`; a03: only
   `keeps_items`; a12: none). The `Requirements:` block lists all.
9. **JSON disagrees with the text on requirements.** In `*.json`, `requirements` gives `"not-shown"` for every
   requirement the text calls PROHIBITED or NOT REQUIRED (b03 `below_lo`, `keeps_inside`; b12 `above_hundred`,
   `saturates`; a07 `average_of_one_and_one`; a12 `shrinks_four_to_three`). Both files come from one run
   (`run_corpus.sh` line 14 passes `--json-out`). So the JSON is not "the same content": a JSON consumer gets the
   weaker answer (CW-level, never FA).
10. **b09 NO RESULT: "so any that never returns meets it"** under `#[partial]`: one that panics meets it too. The
    sentence fits a04 `no_result` (`#[never_panics]`) and is reused verbatim.
11. Unchanged from v1: AnTT values print internal names (``Prim.Native.Nat.◌/◌ known.args.x 2``,
    `std.Option.some 2`). `either(first: T, second: T)` prints an empty contract line, and its "not asked" reason
    ("needs each argument to be a number or a shared reference") is about a generic `T`. Methods print as
    `Counter::get(&self)` now, which is fixed; `requires requires` is also fixed.

## Comparison with v1

v1 totals counted by me from **`score_v1_scorer2.md`**'s table (127 rows, the same item set as above):

| Class | v1 a | v1 b | v1 overall | v2 a | v2 b | v2 overall |
|---|---|---|---|---|---|---|
| C | 56 | 36 | 92 | 67 | 46 | 113 |
| CW | 2 | 2 | 4 | 12 | 2 | 14 |
| I | 0 | 0 | 0 | 0 | 0 | 0 |
| FA | 4 | 6 | 10 | 0 | 0 | 0 |
| M | 17 | 4 | 21 | 0 | 0 | 0 |

(+6 I on rows v1 never reached because it crashed on those cases. Counting them, v2 has 133 rows: C 113, CW 14, I 6.)

- **FA 10 → 0.** All ten v1 FAs were "REQUIRED (proved)" on requirements. In v2 they are: PROHIBITED (proved) ×3
  (a12, b03, b12), NOT REQUIRED with a valid witness ×2 (b03 `keeps_inside`, b12 `saturates`), NOT SHOWN ×5
  (a03 `keeps_items`, a12 ×2, b03 `idempotent`, b12 `repeatable`). Two of those NOT SHOWN answers are exactly what
  expected.md asks for (C); three are weaker than the truth (CW).
- **M 21 → 0.** The four v1 crashes (a04, a07, b08, b09) now complete, and all four vacuity headlines are right
  (NO CALLER ×2, NO RESULT ×2). a07's requirements now come out 3 C + 1 CW. The "no result at some input" rows went
  from M to CW: the panic or hang is now observed and printed, but not explained as forced.
- **CW 4 → 14** comes almost entirely from rows that were M or FA in v1. Unchanged CW: a08 `swap_front` (OPEN still
  not found), b10 `fetch_increment` (FIXED still not asked for `&mut`). v1's b05 CW became C, because value-level
  witnesses are now shown.
- **New problem in v2:** determinacy and mark lines are printed for vacuous functions (6 I). In v1 the tool crashed
  on these functions, so the problem could not show.
- For reference only (different item set, 99 items): `score_v1_scorer1.md` reports C 67, CW 3, I 2, FA 10, M 17. Its
  FA count agrees with scorer 2's.
