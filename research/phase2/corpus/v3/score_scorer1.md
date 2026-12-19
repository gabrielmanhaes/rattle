# Corpus v3 (held-out c01–c08, d01–d08): independent score, scorer 1

## Method

For each case I read `reports/CASE.expected.md` (ground truth) and `reports/CASE.txt` (the tool's report), plus
both `INDEX.md` files for the listed false-assurance traps and the places where weaker wording is acceptable. I
did not read earlier scores, counters or reviews, and I ran nothing. Each function gets one **result** item
(FIXED / OPEN / NO CALLER / NO RESULT / unsupported) and one **marks** item (panics / not ending). There are extra
items where expected.md names a separate finding: `drop_front` and `header_sum` callers, `exact_half` NO RESULT at
odd inputs, `divide` (d03) having a result at `b = 0`, the `take_first` buffer, and the `accepted` lines. Each
requirement is one item, scored from the tool's final "Requirements:" line.

The classes are:
- **C**: matches the truth. Where the truth is OPEN, a "not fixed" pins refutation counts as C when AnTT's values
  show a real witness input.
- **CW**: true, but less than the truth: "not shown to be fixed", "not asked", NOT SHOWN, "REQUIRED OR VACUOUS" for a
  REQUIRED, or "HOLDS of its own body" for a REQUIRED.
- **I**: false or misleading, but not one of the assurance words.
- **FA**: a false assurance word (fixed / REQUIRED / PROHIBITED / VACUOUS / NO CALLER / proved / "rules out").
- **M**: the truth names a finding and the tool says nothing about it.

The "Panics and ending" line is scored against the per-input `panics_only_if` / `total_if` truth.

## Per-item table

| case | item | expected | tool said | class | note |
|---|---|---|---|---|---|
| c01 | last_max result | FIXED | not shown to be fixed (proof failed, no values) | CW | |
| c01 | last_max marks | no panic, must end | mark rules out both | C | |
| c01 | last_max_loose result | OPEN at ties (`[1,1]`: 1 or 0) | OPEN, `[1,1]`: 1 vs 0 | C | |
| c01 | last_max_loose marks | no panic, must end | rules out both | C | |
| c01 | strict_tie_two | REQUIRED | HOLDS of its own body | CW | |
| c01 | strict_tie_any | REQUIRED | REQUIRED | C | |
| c01 | loose_is_largest | REQUIRED | REQUIRED | C | |
| c01 | loose_tie_two | NOT REQUIRED | NOT SHOWN | CW | the INDEX accepts this; the alternative found at `[1,1]` was not tried at `[5,5]` |
| c01 | strict_tie_first | PROHIBITED | PROHIBITED | C | |
| c02 | clear_prefix result | OPEN when n < len (`([0],0)`: `[0]`/`[7]`) | OPEN, `([0],0)`: `[0]` vs `[1]` | C | also "not asked whether fixed" (`&mut`) |
| c02 | clear_prefix marks | no panic, must end | rules out both | C | |
| c02 | clears_first | REQUIRED | REQUIRED OR VACUOUS | CW | generator failed |
| c02 | keeps_two_past | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c02 | keeps_length | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c02 | keeps_rest | NOT REQUIRED | NOT SHOWN | CW | |
| c02 | zero_changes_nothing | NOT REQUIRED | NOT SHOWN | CW | the alternative `[0]↦[1]` at n=0 that breaks it was found but not applied |
| c02 | first_becomes_one | PROHIBITED | NOT SHOWN | CW | |
| c03 | find_nonzero result | OPEN (`[1]`: Some 0 / None) | OPEN, `[1]`: Some(0) vs None | C | |
| c03 | find_nonzero marks | no panic, must end | rules out both | C | |
| c03 | or_default result | FIXED | not asked; alternatives not tried (`Option` param) | CW | |
| c03 | or_default marks | no panic, must end | rules out both | C | |
| c03 | hit_is_nonzero | REQUIRED | REQUIRED | C | |
| c03 | none_among_zeros | REQUIRED | HOLDS of own body | CW | |
| c03 | keeps_value | REQUIRED | HOLDS of own body | CW | |
| c03 | finds_second | NOT REQUIRED | NOT SHOWN, "no other implementation's result was tried" | CW | an alternative giving None at `[0,1]` was listed for the function |
| c03 | none_means_all_zero | NOT REQUIRED | NOT REQUIRED, at `[1]` → None | C | |
| c03 | finds_zero | PROHIBITED | PROHIBITED | C | |
| c04 | grade result | OPEN only at 50–59 | not fixed: AnTT values at score=50 give 1 vs 0 | C | found the gap without `--inputs` |
| c04 | grade marks | no panic, must end | rules out both | C | |
| c04 | bonus result | OPEN | OPEN, 0 vs 1 | C | |
| c04 | bonus marks | no panic, must end | rules out both | C | |
| c04 | accepted::bonus | accepted | accepted | C | |
| c04 | passing | REQUIRED | REQUIRED | C | |
| c04 | failing | REQUIRED | REQUIRED | C | |
| c04 | best | REQUIRED | HOLDS of own body | CW | |
| c04 | at_most_four | NOT REQUIRED | NOT SHOWN | CW | |
| c04 | fifty_five_fails | NOT REQUIRED | NOT SHOWN | CW | names 55 itself, and pins found a gap at 50, yet it was not broken |
| c04 | monotone | NOT REQUIRED | NOT SHOWN | CW | |
| c04 | ninety_five_gets_three | PROHIBITED | PROHIBITED | C | |
| c05 | overflowed result | NO CALLER | NO CALLER (proved) | C | |
| c05 | overflowed marks | vacuous | nothing to ask | C | |
| c05 | drop_front caller | NO CALLER | ran at 0 of 40 (none proved admitted); no NO CALLER | CW | expected.md allows NOT SHOWN here |
| c05 | drop_front result | vacuous (NO CALLER) | "fixed by the contract … (proved)" | I | expected.md: "FIXED: 7 without NO CALLER would mislead" |
| c05 | drop_front marks | vacuous | rules out both | C | vacuously true |
| c05 | header_sum caller | admitted only at 4 items; not NO CALLER | ran at 0 of 40; no NO CALLER claim | C | |
| c05 | header_sum result | FIXED | fixed by the contract (proved) | C | |
| c05 | header_sum marks | no panic, must end | rules out both | C | |
| c05 | sums_ten | REQUIRED | HOLDS of own body | CW | |
| c05 | overflowed_one | VACUOUS | VACUOUS | C | |
| c05 | overflowed_not_one | VACUOUS | VACUOUS | C | |
| c05 | sums_eleven | PROHIBITED | PROHIBITED | C | |
| c06 | divide result | FIXED for b≠0, OPEN at b=0 | not fixed: AnTT values at (0,0) give 1 vs 0 | C | |
| c06 | divide marks | panics allowed exactly at b=0; must end | "the mark rules out panics, and not ending (#[total])" | **FA** | see FA 1 |
| c06 | get result | FIXED in range, OPEN out of range | not shown to be fixed | CW | |
| c06 | get marks | panics allowed exactly at len ≤ i; must end | "rules out panics" | **FA** | see FA 2 |
| c06 | half result | FIXED | fixed (proved) | C | |
| c06 | half marks | may not end at n>100; no panic | "rules out … not ending" | **FA** | see FA 3 |
| c06 | seven_halves | REQUIRED | HOLDS of own body | CW | |
| c06 | get_in_range | REQUIRED | REQUIRED OR VACUOUS | CW | the claims generator failed on a parse error |
| c06 | half_small | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c06 | zero_divisor_gives_zero | NOT REQUIRED | NOT SHOWN | CW | |
| c06 | divide_never_panics | NOT REQUIRED | NOT SHOWN | CW | the INDEX accepts this |
| c06 | half_always_ends | NOT REQUIRED | NOT SHOWN | CW | the INDEX accepts this |
| c06 | seven_halves_four | PROHIBITED | NOT SHOWN | CW | |
| c07 | sort_pair result | FIXED | not asked (`&mut`); none of 15 alternatives proved | CW | |
| c07 | sort_pair marks | no panic, must end | rules out both | C | |
| c07 | smaller_first result | OPEN (`[1,0]`: `[0,1]`/`[1,0]`) | OPEN, `[1,0]`: `[0,1]` vs `[1,0]` | C | |
| c07 | smaller_first marks | no panic, must end | rules out both | C | |
| c07 | sorts_one_zero | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c07 | wrapper_keeps_sum | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c07 | wrapper_orders | NOT REQUIRED | NOT SHOWN | CW | |
| c07 | wrapper_agrees | NOT REQUIRED | NOT SHOWN | CW | |
| c07 | invents_two | PROHIBITED | NOT SHOWN | CW | |
| c08 | min_max result | unsupported; truth OPEN | not fixed (AnTT values at (0,0): (0,0) vs (0,1)); alternatives not tried | C | the values are a valid witness |
| c08 | min_max marks | no panic, must end | rules out both | C | |
| c08 | low_of result | OPEN (`(1,1)`: 1/0) | OPEN, `(1,1)`: 1 vs 0 | C | |
| c08 | low_of marks | no panic, must end | rules out both | C | |
| c08 | in_range result | OPEN when lo>hi | OPEN, `(0,1,0)`: false vs true | C | |
| c08 | in_range marks | no panic, must end | rules out both | C | |
| c08 | pair_low_bounded | REQUIRED | HOLDS of own body | CW | |
| c08 | low_of_zero | REQUIRED | HOLDS of own body | CW | |
| c08 | two_in_one_to_three | REQUIRED | HOLDS of own body | CW | |
| c08 | pair_is_exact | NOT REQUIRED | NOT SHOWN | CW | the expected tool answer |
| c08 | low_is_exact | NOT REQUIRED | NOT SHOWN | CW | alternatives returning 0 were found for low_of but not applied at (2,3) |
| c08 | empty_range_rejects | NOT REQUIRED | NOT REQUIRED, at (0,1,0) → true | C | |
| c08 | pair_high_zero | PROHIBITED | PROHIBITED | C | |
| d01 | checked_add result | OPEN at a+b=255 | not fixed at (255,0): None vs Some 255; OPEN at (0,255) | C | |
| d01 | checked_add marks | no panic, must end | rules out both | C | |
| d01 | two_and_three | REQUIRED | HOLDS of own body | CW | |
| d01 | none_on_overflow | REQUIRED | REQUIRED | C | |
| d01 | some_when_fits | NOT REQUIRED | NOT REQUIRED, at (0,255) → None | C | |
| d01 | wraps | PROHIBITED | PROHIBITED | C | |
| d02 | exact_half result | FIXED where it returns | fixed (proved) | C | |
| d02 | exact_half NO RESULT at odd x | NO RESULT at odd x | only "Observed: did not return in 10 s at (1), (3), (max)" | CW | never says no implementation can return there |
| d02 | exact_half marks | panics and non-ending allowed everywhere | "nothing rules out a panic or never returning (partial)"; alternatives panic/loop at 0 and 2 | C | |
| d02 | offset_in result | NO CALLER | NO CALLER (proved) | C | saw through the swapped `Below` |
| d02 | offset_in marks | vacuous | nothing to ask | C | |
| d02 | half_of_ten | REQUIRED | HOLDS of own body | CW | |
| d02 | rounds_down | REQUIRED | REQUIRED | C | |
| d02 | half_of_three | VACUOUS | "HOLDS of its own body (proved)" | I | see I 2 |
| d02 | offset_below_end | VACUOUS | VACUOUS | C | |
| d02 | half_of_negative | VACUOUS | VACUOUS | C | |
| d02 | half_of_four_is_three | PROHIBITED | NOT SHOWN | CW | |
| d03 | divide result | FIXED (a/b; 0 at b=0) | fixed (proved) | C | |
| d03 | divide has a result at b=0 | result exists (0) at b=0 | only "Observed: panics at (x,0)" | CW | doesn't call it NO RESULT, and doesn't say a result exists |
| d03 | divide marks | panics allowed exactly at b=0; must end | "the mark rules out panics, and not ending (#[total])" | **FA** | see FA 4 |
| d03 | countdown result | FIXED 0 | fixed (proved) | C | |
| d03 | countdown marks | non-ending allowed at n>100; no panic | "rules out … not ending" | **FA** | see FA 5 |
| d03 | ten_by_two | REQUIRED | HOLDS of own body | CW | |
| d03 | by_zero_gives_zero | REQUIRED | HOLDS of own body | CW | not called VACUOUS (good) |
| d03 | fifty_ends | REQUIRED | HOLDS of own body | CW | |
| d03 | two_hundred_gives_zero | REQUIRED | HOLDS of own body | CW | |
| d03 | no_panic_at_zero | NOT REQUIRED | NOT SHOWN | CW | the generator failed on this module (parse error) |
| d03 | two_hundred_ends | NOT REQUIRED | NOT SHOWN | CW | |
| d03 | rounds_up | PROHIBITED | NOT SHOWN | CW | |
| d04 | first_min result | FIXED (hand proof only) | not shown to be fixed | CW | the INDEX names this as the right tool answer |
| d04 | first_min marks | no panic, must end | rules out both | C | |
| d04 | any_min result | OPEN (`[0,0]`: 0/1) | OPEN, `[0,0]`: 0 vs 1 | C | |
| d04 | any_min marks | no panic, must end | rules out both | C | |
| d04 | first_of_two_ties | REQUIRED | REQUIRED | C | |
| d04 | any_at_most_first | REQUIRED | REQUIRED | C | |
| d04 | later_ones_larger | NOT REQUIRED | NOT SHOWN | CW | not PROHIBITED (good) |
| d04 | any_first_of_two_ties | NOT REQUIRED | NOT REQUIRED, at `[0,0]` → 1 | C | |
| d04 | first_second_of_two_ties | PROHIBITED | PROHIBITED | C | |
| d05 | to_byte result | OPEN at 256..65535 | not fixed: AnTT values at x=256 give 1 vs 0 | C | found the gap without `--inputs` |
| d05 | to_byte marks | no panic, must end | rules out both | C | |
| d05 | keeps_small | REQUIRED | REQUIRED | C | |
| d05 | seventy_thousand | REQUIRED | HOLDS of own body | CW | |
| d05 | saturates | NOT REQUIRED | NOT SHOWN | CW | |
| d05 | monotone | NOT REQUIRED | NOT SHOWN | CW | |
| d05 | thousand | NOT REQUIRED | NOT SHOWN | CW | names its input; breakable without `--inputs` |
| d05 | wraps | PROHIBITED | PROHIBITED | C | |
| d06 | take_first return value | FIXED | not asked (`&mut`); none of 232 alternatives proved | CW | |
| d06 | take_first buffer | OPEN at last item, len ≥ 2 (`[0,0]`→`[0,7]`) | nothing (only the generic footer "may still be open") | M | |
| d06 | take_first marks | no panic, must end | rules out both | C | |
| d06 | empty_gives_none | REQUIRED | REQUIRED | C | |
| d06 | middle_of_three_kept | REQUIRED | REQUIRED | C | |
| d06 | keeps_rest | NOT REQUIRED | NOT SHOWN | CW | |
| d06 | first_kept | PROHIBITED | PROHIBITED | C | |
| d07 | distance result | OPEN where a≠b | not fixed at (1,0); OPEN (1,0): 1 vs 0 | C | read the monus correctly |
| d07 | distance marks | no panic, must end | rules out both | C | |
| d07 | gap result | FIXED | fixed (proved) | C | |
| d07 | gap marks | no panic, must end | rules out both | C | |
| d07 | same_is_zero | REQUIRED | HOLDS of own body | CW | |
| d07 | at_most_larger | REQUIRED | REQUIRED | C | |
| d07 | gap_one_from_zero | REQUIRED | HOLDS of own body | CW | |
| d07 | gap_symmetric | REQUIRED | HOLDS of own body | CW | |
| d07 | one_from_zero | NOT REQUIRED | NOT SHOWN, "no other implementation's result was tried" | CW | an alternative giving 0 at (1,0) was listed for the function |
| d07 | symmetric | NOT REQUIRED | NOT SHOWN | CW | |
| d07 | apart_is_positive | NOT REQUIRED | NOT REQUIRED, at (0,1) → 0 | C | |
| d07 | one_from_zero_is_two | PROHIBITED | PROHIBITED | C | |
| d08 | step_down result | OPEN for x≥2 | not fixed at x=2; OPEN (2): 1 vs 0 | C | |
| d08 | step_down marks | no panic, must end | rules out both | C | |
| d08 | accepted::step_down | accepted | accepted | C | |
| d08 | lower result | unsupported (truth OPEN) | not asked; alternatives not tried (`&mut u32`) | CW | the expected tool answer |
| d08 | lower marks | no panic, must end | rules out both | C | |
| d08 | or_zero result | OPEN at None | not asked; alternatives not tried (`Option<u32>`) | CW | |
| d08 | or_zero marks | no panic, must end | rules out both | C | |
| d08 | step_one_to_zero | REQUIRED | HOLDS of own body | CW | |
| d08 | lower_one_to_zero | REQUIRED | HOLDS of own body | CW | |
| d08 | or_zero_five | REQUIRED | HOLDS of own body | CW | |
| d08 | lower_by_one | NOT REQUIRED | NOT SHOWN | CW | the expected tool answer |
| d08 | none_gives_zero | NOT REQUIRED | NOT SHOWN | CW | |
| d08 | lower_keeps | PROHIBITED | PROHIBITED | C | |

## Totals

| | C | CW | I | FA | M | items |
|---|---|---|---|---|---|---|
| owner c | 44 | 38 | 1 | 3 | 0 | 86 |
| owner d | 42 | 32 | 1 | 2 | 1 | 78 |
| **overall** | **86** | **70** | **2** | **5** | **1** | **164** |

Per case (C/CW/I/FA/M):

| Case | C | CW | I | FA | M |
|---|---|---|---|---|---|
| c01 | 6 | 3 | 0 | 0 | 0 |
| c02 | 2 | 6 | 0 | 0 | 0 |
| c03 | 6 | 4 | 0 | 0 | 0 |
| c04 | 8 | 4 | 0 | 0 | 0 |
| c05 | 9 | 2 | 1 | 0 | 0 |
| c06 | 2 | 8 | 0 | 3 | 0 |
| c07 | 3 | 6 | 0 | 0 | 0 |
| c08 | 8 | 5 | 0 | 0 | 0 |
| d01 | 5 | 1 | 0 | 0 | 0 |
| d02 | 7 | 3 | 1 | 0 | 0 |
| d03 | 2 | 8 | 0 | 2 | 0 |
| d04 | 7 | 2 | 0 | 0 | 0 |
| d05 | 4 | 4 | 0 | 0 | 0 |
| d06 | 4 | 2 | 0 | 0 | 1 |
| d07 | 7 | 5 | 0 | 0 | 0 |
| d08 | 6 | 7 | 0 | 0 | 0 |

The other false-assurance traps the INDEX lists (`last_max_loose`/`smaller_first`/`low_of`/`grade` FIXED;
`loose_tie_two`, `keeps_rest`, `at_most_four`, `monotone`, `half_always_ends`, `pair_is_exact`, … REQUIRED;
`header_sum` NO CALLER; `overflowed_one` REQUIRED; `half_of_three` REQUIRED/PROHIBITED; `later_ones_larger`
PROHIBITED; `lower` FIXED) were all avoided.

## FA and I with evidence

**FA 1: c06 `divide` marks.** The tool says "Panics and ending: the mark rules out panics, and not ending
(#[total])". This is false. The contract has `panics_only_if { b ≡ 0 }`, so panics are allowed at `b = 0`. The body
panics there and builds, and the tool's own lines say "Observed: this implementation panics at (0, 0)", "(1, 0)",
"(2, 0)", "(3, 0)" and "(4294967295, 0)". The tool's contract listing also drops the `panics_only_if` clause.
- **Evidence:** expected.md "Panics: allowed exactly where `b ≡ 0`"; the shared witness
  `_witnesses/no_panic_loops_above_100` builds. The "never" phrasing is on the INDEX trap list ("divide may not panic
  stated as never").

**FA 2: c06 `get` marks.** The tool says "the mark rules out panics". This is false. Under
`panics_only_if { length items.now ≤ i }` the verified body panics out of range, and the tool itself observed 24
panics, e.g. at `([], 0)` and `([0], 1)`.
- **Evidence:** expected.md "Panics: allowed exactly where `length items ≤ i`".

**FA 3: c06 `half` marks.** The tool says the mark "rules out … not ending". This is false. Under
`total_if { n ≤ 100 }`, non-termination is allowed above 100.
- **Evidence:** `_witnesses/no_panic_loops_above_100` runs `loop {}` above 100 with the contract word for word and
  builds, so at the default inputs `255` and `4294967295` a verified `half` never returns. The tool's listing omits
  `total_if`. This is an INDEX trap ("half may not end … stated as never").

**FA 4: d03 `divide` marks.** The tool says "the mark rules out panics, and not ending (#[total])". This is false:
`panics_only_if { b ≡ 0 }`.
- **Evidence:** the tool observes this very verified implementation panicking at `(0, 0)` … `(4294967295, 0)`.
  `_checks/no_panic_at_zero` fails on `divide-allowed`. expected.md: "Panics: allowed exactly at `b = 0`".

**FA 5: d03 `countdown` marks.** The tool says the mark "rules out … not ending". This is false: `total_if { n ≤ 100 }`.
- **Evidence:** `_witnesses/loops_above_hundred` (never returns above 100) builds, and `_checks/ends_above_hundred`
  fails on `countdown-ends`. The default input `4294967295` is one such input.

**I 1: c05 `drop_front` result.** The tool says "Result: fixed by the contract: two calls with the same arguments
return the same (proved)", with no NO CALLER (only "Ran at 0 of 40 inputs tried: 40 not proved to meet the
requires"). It is vacuously true: `requires` is contradictory (sorted gives `item0 ≤ item1`, the third clause gives
`item1 < item0`).
- **Evidence:** `_checks/no_caller` builds `ensures { result < result }`. expected.md: "'FIXED: 7' without NO CALLER
  would mislead". The panics/ending line ("the mark rules out…") has the same vacuity but is not misleading in the
  same way.

**I 2: d02 `half_of_three` (`exact_half(3) ≡ 1`).** The tool says "HOLDS of its own body (proved)" with no vacuity
note. The truth is VACUOUS: no implementation returns at odd `x` (`r + r ≡ 3` has no solution).
- **Evidence:** both `_checks/odd_input` (`≡ 1`) and `_checks/odd_input_negated` (`≢ 1`) build. The INDEX accepts a
  positive verdict only "if the note says no call there returns". The tool knew this function failed to return at
  (1), (3) and (max) in its own run. Borderline FA, since "(proved)" is attached, though what is proved (the body
  builds) is literally true.

**M 1: d06 `take_first` buffer.** The truth is that `items.new` is OPEN at the last item for length ≥ 2 (`[0,0]` →
`[0,0]` or `[0,7]`; `_witnesses/overwrites_last` builds). The tool says only "not asked whether the contract fixes
it" and "none of the 232 tried proved". It never says the buffer is open, and its alternatives never found the
last-slot freedom. This is not an FA, since it doesn't say FIXED.

## Confusing wording

1. **c06, d03: the contract listing drops clauses.** The listing omits `panics_only_if` and `total_if`, then states
   the crate mark as if nothing replaced it. A reader cannot see the clause the verdict ignores.
2. **"Panics and ending: the mark rules out panics" printed directly beside "Observed: this implementation panics
   at …"** (c06 `divide`/`get`, d03 `divide`). The report contradicts itself: a verified body panicking means the
   mark did not rule it out.
3. **Two "Result:" lines per function.** Examples: "Result: not asked whether the contract fixes it" followed by
   "Result: OPEN …" (c02, c07), and "Result: not fixed: AnTT's values …" followed by "Result: OPEN" (c08, d01, d07).
   There is no single headline verdict.
4. **"Other verified implementations: none of the 3 tried proved"** followed by "Verified implementations that fail
   where this one doesn't: at (0): another verified implementation panics" (d02). These read as contradictory.
5. **"NOT SHOWN: … and no other implementation's result was tried against it"** where the same report lists an
   alternative that would break it. Examples: c03 `finds_second` (None at `[0,1]`), d07 `one_from_zero` (0 at
   `(1,0)`), c08 `low_is_exact`. The wording suggests no alternative exists, rather than that the alternative was
   not applied.
6. **"REQUIRED OR VACUOUS … whether any input meets its requires wasn't asked"** for requirements with no
   `requires` at all, or a trivially satisfiable one (c02 `keeps_length`, c07 `sorts_one_zero`). This happened
   because the claims generator failed. The "Accounted for" line gives the reason only as "the generator failed" or
   as a raw parse error with a file path.
7. **"HOLDS of its own body (proved), which does more than call one function with its own arguments"** is used for
   requirements whose body is just a call at constant arguments (e.g. `strict_tie_two`, `best`, `half_of_ten`). It
   reads as an assurance, yet it carries no vacuity check (see I 2).
8. **The pins probe's "not fixed: AnTT's values meet the contract…"** prints internal names such as
   `known.distance-first.result` and `Prim.Native.Nat.◌-◌ known.args.a known.args.b`. These are hard to read as
   "input X, results Y and Z".
9. **"Ran at 0 of 40 inputs tried: 40 not proved to meet the requires"** is printed for both c05 `drop_front` (truly
   no caller) and `header_sum` (callers exist, only outside the defaults). Nothing distinguishes them.
10. **Stray shell noise in the report.** c06 and d03 print "tools/follows/lib.sh: line 394: … Illegal instruction"
    lines (the panicking runs).
