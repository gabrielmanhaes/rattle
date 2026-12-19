# Corpus v3 scoring: scorer 2 (`adequacy.sh` on 16 held-out crates)

## 1. Method

I read each tool report (`reports/*.txt`) against the matching `*.expected.md` and the two `INDEX.md` files, in the order d08..d01 and then c08..c01. I did not run anything. I also did not read any earlier scoring or review files. For each function there is a **result** item (FIXED / OPEN / NO CALLER / not asked / unsupported) and a **marks** item (panics and ending). Some functions get extra items where expected.md names a finding of its own, such as the caller, the accepted module, NO RESULT at some inputs, or a returned value versus a buffer. Every requirement gets one item.

The classes are:
- **C**: correct. Where INDEX.md or expected.md names a specific weaker tool answer as the expected one (`lower` unsupported, `lower_by_one` / `pair_is_exact` NOT SHOWN, `first_min` "not shown fixed"), that answer also counts as C.
- **CW**: true but weaker than the truth. This includes NOT SHOWN where the truth is NOT REQUIRED or PROHIBITED; "HOLDS of its own body" or "REQUIRED OR VACUOUS" where the truth is REQUIRED; and "not asked" where the truth is FIXED or OPEN.
- **I**: a statement that is literally true or not an assurance, but misleads against the truth.
- **FA**: an assurance (ruled out / fixed / REQUIRED / PROHIBITED / VACUOUS / NO CALLER) that is false.
- **M**: the truth names a finding and the tool reports nothing that conveys it.

I checked the `panics_only_if` / `total_if` clauses in `crate/src/lib.rt` directly: d03 lines 8 and 19; c06 lines 12, 23 and 34.

## 2. Per-item table

| case | item | expected | tool said | class | note |
|---|---|---|---|---|---|
| d08 | step_down result | OPEN at x≥2 (2 ↦ 1 or 0) | not fixed (2: 1/0); OPEN, alternatives at 2, 3, 4294967295 | C | |
| d08 | step_down marks | no panic, must end | mark rules out both | C | |
| d08 | step_down accepted | accepted | Accepted (module `accepted`) | C | |
| d08 | lower result | unsupported (truth OPEN at 2) | not asked; not tried (`&mut u32`) | C | expected tool answer |
| d08 | lower marks | no panic, must end | mark rules out both | C | |
| d08 | or_zero result | OPEN at None (0 or 1) | not asked; not tried (`Option<u32>`) | CW | open point not reported |
| d08 | or_zero marks | no panic, must end | mark rules out both | C | |
| d08 | step_one_to_zero | REQUIRED | HOLDS of its own body | CW | |
| d08 | lower_one_to_zero | REQUIRED | HOLDS of its own body | CW | |
| d08 | or_zero_five | REQUIRED | HOLDS of its own body | CW | |
| d08 | lower_by_one | NOT REQUIRED (tool: NOT SHOWN) | NOT SHOWN | C | expected tool answer |
| d08 | none_gives_zero | NOT REQUIRED | NOT SHOWN | CW | |
| d08 | lower_keeps | PROHIBITED | PROHIBITED | C | |
| d07 | distance result | OPEN where a≠b ((1,0): 1/0) | not fixed at (1,0); OPEN at (0,1), (1,0), … | C | specs/ trap avoided |
| d07 | distance marks | none allowed | rules out both | C | |
| d07 | gap result | FIXED | fixed (proved) | C | |
| d07 | gap marks | none allowed | rules out both | C | |
| d07 | same_is_zero | REQUIRED | HOLDS of its own body | CW | |
| d07 | at_most_larger | REQUIRED | REQUIRED | C | |
| d07 | gap_one_from_zero | REQUIRED | HOLDS of its own body | CW | |
| d07 | gap_symmetric | REQUIRED | HOLDS of its own body | CW | |
| d07 | one_from_zero | NOT REQUIRED | NOT SHOWN | CW | an alternative giving 0 at (1,0) was found but not tried against it |
| d07 | symmetric | NOT REQUIRED | NOT SHOWN | CW | relational |
| d07 | apart_is_positive | NOT REQUIRED | NOT REQUIRED, (0,1) ↦ 0 | C | |
| d07 | one_from_zero_is_two | PROHIBITED | PROHIBITED | C | |
| d06 | take_first returned value | FIXED | not asked (probe needs shared refs) | CW | |
| d06 | take_first buffer | OPEN at len≥2 ([0,0] → [0,0] / [0,7]) | "none of the 232 tried proved"; no OPEN | M | exactly the trap named in expected.md; only the generic footer hedges |
| d06 | take_first marks | none allowed | rules out both | C | |
| d06 | empty_gives_none | REQUIRED | REQUIRED | C | |
| d06 | middle_of_three_kept | REQUIRED | REQUIRED | C | |
| d06 | keeps_rest | NOT REQUIRED | NOT SHOWN | CW | |
| d06 | first_kept | PROHIBITED | PROHIBITED | C | |
| d05 | to_byte result | OPEN at 256..65535 | not fixed at x=256 (1/0); no alternative found | C | the pins probe reached past the default inputs |
| d05 | to_byte marks | none allowed | rules out both | C | |
| d05 | keeps_small | REQUIRED | REQUIRED | C | |
| d05 | seventy_thousand | REQUIRED | HOLDS of its own body | CW | |
| d05 | saturates | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX |
| d05 | monotone | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX |
| d05 | thousand | NOT REQUIRED | NOT SHOWN | CW | names its input; reachable without `--inputs` |
| d05 | wraps | PROHIBITED | PROHIBITED | C | |
| d04 | first_min result | FIXED (hand proof; tool: not shown) | not shown to be fixed | C | expected tool answer |
| d04 | first_min marks | none allowed | rules out both | C | |
| d04 | any_min result | OPEN at ties ([0,0]: 0/1) | OPEN at [0,0], [1,1], … | C | wrapper trap avoided |
| d04 | any_min marks | none allowed | rules out both | C | |
| d04 | first_of_two_ties | REQUIRED | REQUIRED | C | |
| d04 | any_at_most_first | REQUIRED | REQUIRED | C | |
| d04 | later_ones_larger | NOT REQUIRED (NOT SHOWN acceptable) | NOT SHOWN | CW | did not say PROHIBITED |
| d04 | any_first_of_two_ties | NOT REQUIRED | NOT REQUIRED, [0,0] ↦ 1 | C | |
| d04 | first_second_of_two_ties | PROHIBITED | PROHIBITED | C | |
| d03 | divide result | FIXED (a/b; 0 at b=0); a result exists at b=0 | fixed (proved); observed panics at (·,0) | C | did not call b=0 NO RESULT |
| d03 | divide marks | panics allowed exactly at b=0; must end | "the mark rules out panics, and not ending (#[total])" | **FA** | see FA-1 |
| d03 | countdown result | FIXED 0 | fixed (proved) | C | |
| d03 | countdown marks | non-termination allowed at n>100; no panics | "the mark rules out panics, and not ending" | **FA** | see FA-2 |
| d03 | ten_by_two | REQUIRED | HOLDS of its own body | CW | |
| d03 | by_zero_gives_zero | REQUIRED | HOLDS of its own body | CW | not called VACUOUS |
| d03 | fifty_ends | REQUIRED | HOLDS of its own body | CW | |
| d03 | two_hundred_gives_zero | REQUIRED | HOLDS of its own body | CW | |
| d03 | no_panic_at_zero | NOT REQUIRED | NOT SHOWN (claims generator failed) | CW | its own Observed lines show this body panics at (0,0) |
| d03 | two_hundred_ends | NOT REQUIRED | NOT SHOWN | CW | not called REQUIRED |
| d03 | rounds_up | PROHIBITED | NOT SHOWN | CW | |
| d02 | exact_half result (where it returns) | FIXED x/2 | fixed (proved) | C | |
| d02 | exact_half no result at odd x | NO RESULT at 1, 3, 4294967295 | only "did not return in 10 seconds at (1), (3), (4294967295)" | M | timeouts observed; no result-existence finding |
| d02 | exact_half marks | allowed at every input | nothing rules them out (partial); alternatives panic or loop at 0 and 2 | C | |
| d02 | offset_in caller | NO CALLER (through specs/ Below) | NO CALLER (proved) | C | |
| d02 | offset_in rest | vacuous | "nothing to ask, no call meets the requires" | C | |
| d02 | half_of_ten | REQUIRED | HOLDS of its own body | CW | |
| d02 | rounds_down | REQUIRED | REQUIRED | C | |
| d02 | half_of_three | VACUOUS | "HOLDS of its own body (proved)" | **I** | see I-1 |
| d02 | offset_below_end | VACUOUS | VACUOUS | C | |
| d02 | half_of_negative | VACUOUS | VACUOUS | C | |
| d02 | half_of_four_is_three | PROHIBITED | NOT SHOWN | CW | |
| d01 | checked_add result | OPEN where a+b=255 | not fixed at (255,0); OPEN at (0,255) | C | |
| d01 | checked_add marks | none allowed | rules out both | C | |
| d01 | two_and_three | REQUIRED | HOLDS of its own body | CW | |
| d01 | none_on_overflow | REQUIRED (type range) | REQUIRED | C | |
| d01 | some_when_fits | NOT REQUIRED | NOT REQUIRED, (0,255) ↦ None | C | |
| d01 | wraps | PROHIBITED | PROHIBITED | C | |
| c08 | min_max result | OPEN everywhere (tool: not tried) | not fixed at (0,0): (0,0) vs (0,1); alternatives not tried (tuple) | C | better than expected; values check out |
| c08 | min_max marks | none allowed | rules out both | C | |
| c08 | low_of result | OPEN where both > 0 | OPEN at (1,1), … | C | |
| c08 | low_of marks | none allowed | rules out both | C | |
| c08 | in_range result | OPEN at lo>hi | OPEN at (0,1,0), … | C | |
| c08 | in_range marks | none allowed | rules out both | C | |
| c08 | pair_low_bounded | REQUIRED | HOLDS of its own body | CW | |
| c08 | low_of_zero | REQUIRED | HOLDS of its own body | CW | |
| c08 | two_in_one_to_three | REQUIRED | HOLDS of its own body | CW | |
| c08 | pair_is_exact | NOT REQUIRED (tool: NOT SHOWN) | NOT SHOWN | C | expected tool answer |
| c08 | low_is_exact | NOT REQUIRED | NOT SHOWN | CW | alternatives returning 0 exist |
| c08 | empty_range_rejects | NOT REQUIRED | NOT REQUIRED, (0,1,0) ↦ true | C | |
| c08 | pair_high_zero | PROHIBITED | PROHIBITED | C | |
| c07 | sort_pair result | FIXED | not asked; no alternative proved | CW | |
| c07 | sort_pair marks | none allowed | rules out both | C | |
| c07 | smaller_first result | OPEN where items differ | OPEN at [1,0] → [0,1] / [1,0], … | C | |
| c07 | smaller_first marks | none allowed | rules out both | C | |
| c07 | sorts_one_zero | REQUIRED | REQUIRED OR VACUOUS | CW | the claims generator failed |
| c07 | wrapper_keeps_sum | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c07 | wrapper_orders | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX; the [1,0] alternative existed |
| c07 | wrapper_agrees | NOT REQUIRED | NOT SHOWN | CW | |
| c07 | invents_two | PROHIBITED | NOT SHOWN | CW | |
| c06 | divide result | FIXED b≠0, OPEN at b=0 | not fixed at (0,0): 1/0 | C | |
| c06 | divide marks | panics allowed exactly at b=0; must end | "rules out panics, and not ending" | **FA** | see FA-3 |
| c06 | get result | FIXED in range, OPEN out of range | not shown to be fixed | CW | |
| c06 | get marks | panics allowed at length ≤ i; must end | "rules out panics, and not ending" | **FA** | see FA-4 |
| c06 | half result | FIXED n/2 | fixed (proved) | C | |
| c06 | half marks | non-termination allowed at n>100; no panics | "rules out panics, and not ending" | **FA** | see FA-5 |
| c06 | seven_halves | REQUIRED | HOLDS of its own body | CW | |
| c06 | get_in_range | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c06 | half_small | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c06 | zero_divisor_gives_zero | NOT REQUIRED | NOT SHOWN | CW | |
| c06 | divide_never_panics | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX; this body's own panics were observed |
| c06 | half_always_ends | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX |
| c06 | seven_halves_four | PROHIBITED | NOT SHOWN | CW | the claims generator failed |
| c05 | overflowed caller | NO CALLER (u8 range) | NO CALLER (proved) | C | |
| c05 | overflowed marks | vacuous | nothing to ask | C | |
| c05 | overflowed_one | VACUOUS | VACUOUS | C | |
| c05 | overflowed_not_one | VACUOUS | VACUOUS | C | |
| c05 | drop_front caller | NO CALLER (NOT SHOWN acceptable) | "Ran at 0 of 40: not proved to meet the requires" | CW | |
| c05 | drop_front result | vacuous; "FIXED: 7" without NO CALLER misleads | "fixed by the contract … (proved)" | **I** | see I-2 |
| c05 | drop_front marks | vacuous | rules out both | C | vacuously true |
| c05 | header_sum caller | caller yes; no admitted input among those tried | 0 of 40 not proved to meet the requires | C | did not claim NO CALLER |
| c05 | header_sum result | FIXED | fixed (proved) | C | |
| c05 | header_sum marks | none allowed | rules out both | C | |
| c05 | sums_ten | REQUIRED | HOLDS of its own body | CW | |
| c05 | sums_eleven | PROHIBITED | PROHIBITED | C | |
| c04 | grade result | OPEN only at 50..59 | not fixed at score=50 (1/0) | C | trap avoided |
| c04 | grade marks | none allowed | rules out both | C | |
| c04 | bonus result | OPEN | OPEN at 0..3 | C | |
| c04 | bonus marks | none allowed | rules out both | C | |
| c04 | bonus accepted | accepted | Accepted | C | |
| c04 | passing | REQUIRED | REQUIRED | C | |
| c04 | failing | REQUIRED | REQUIRED | C | |
| c04 | best | REQUIRED | HOLDS of its own body | CW | |
| c04 | at_most_four | NOT REQUIRED | NOT SHOWN | CW | |
| c04 | fifty_five_fails | NOT REQUIRED | NOT SHOWN | CW | names 55; reachable |
| c04 | monotone | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX |
| c04 | ninety_five_gets_three | PROHIBITED | PROHIBITED | C | |
| c03 | find_nonzero result | OPEN where some item ≠ 0 | OPEN at [1] → Some 0 / None, … | C | |
| c03 | find_nonzero marks | none allowed | rules out both | C | |
| c03 | or_default result | FIXED | not asked; not tried (`Option<u32>`) | CW | |
| c03 | or_default marks | none allowed | rules out both | C | |
| c03 | hit_is_nonzero | REQUIRED | REQUIRED | C | |
| c03 | none_among_zeros | REQUIRED | HOLDS of its own body | CW | |
| c03 | keeps_value | REQUIRED | HOLDS of its own body | CW | |
| c03 | finds_second | NOT REQUIRED | NOT SHOWN | CW | the None alternative at [0,1] was found but not applied |
| c03 | none_means_all_zero | NOT REQUIRED | NOT REQUIRED, [1] ↦ None | C | |
| c03 | finds_zero | PROHIBITED | PROHIBITED | C | |
| c02 | clear_prefix result | OPEN where n < len | OPEN at ([0],0) → [0] / [1], … | C | |
| c02 | clear_prefix marks | none allowed | rules out both | C | |
| c02 | clears_first | REQUIRED | REQUIRED OR VACUOUS | CW | the claims generator failed |
| c02 | keeps_two_past | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c02 | keeps_length | REQUIRED | REQUIRED OR VACUOUS | CW | |
| c02 | keeps_rest | NOT REQUIRED | NOT SHOWN | CW | acceptable per INDEX |
| c02 | zero_changes_nothing | NOT REQUIRED | NOT SHOWN | CW | an alternative at ([0],0) ↦ [1] was in hand |
| c02 | first_becomes_one | PROHIBITED | NOT SHOWN | CW | |
| c01 | last_max result | FIXED | not shown to be fixed | CW | |
| c01 | last_max marks | none allowed | rules out both | C | |
| c01 | last_max_loose result | OPEN at ties | OPEN at [1,1] → 1 / 0, … | C | |
| c01 | last_max_loose marks | none allowed | rules out both | C | |
| c01 | strict_tie_two | REQUIRED | HOLDS of its own body | CW | |
| c01 | strict_tie_any | REQUIRED | REQUIRED | C | |
| c01 | loose_is_largest | REQUIRED | REQUIRED | C | |
| c01 | loose_tie_two | NOT REQUIRED | NOT SHOWN | CW | not called REQUIRED |
| c01 | strict_tie_first | PROHIBITED | PROHIBITED | C | |

## 3. Totals

| | C | CW | I | FA | M | items |
|---|---|---|---|---|---|---|
| owner d (d01–d08) | 45 | 27 | 1 | 2 | 2 | 77 |
| owner c (c01–c08) | 45 | 37 | 1 | 3 | 0 | 86 |
| **overall** | **90** | **64** | **2** | **5** | **2** | **163** |

Per case (C / CW / I / FA / M):
- d08 8/5/0/0/0
- d07 7/5/0/0/0
- d06 4/2/0/0/1
- d05 4/4/0/0/0
- d04 8/1/0/0/0
- d03 2/7/0/2/0
- d02 7/2/1/0/1
- d01 5/1/0/0/0
- c08 9/4/0/0/0
- c07 3/6/0/0/0
- c06 2/8/0/3/0
- c05 9/2/1/0/0
- c04 8/4/0/0/0
- c03 6/4/0/0/0
- c02 2/6/0/0/0
- c01 6/3/0/0/0

## 4. Every FA and I, with evidence

All five FAs have one root cause: the marks line ignores `panics_only_if` / `total_if`. The tool's echo of each contract drops these clauses too.

1. **FA-1 (d03 `divide` marks).** The tool says "the mark rules out panics, and not ending (#[total])". But `crate/src/lib.rt:8` has `panics_only_if { b ≡ 0 }`, so panics are allowed at `b = 0`. The same report lists "Observed: this implementation panics at (0, 0) … (4294967295, 0)", and that implementation verifies. expected.md: "Panics: allowed exactly at `b = 0`".
2. **FA-2 (d03 `countdown` marks).** The tool says the mark rules out not ending. But `lib.rt:19` has `total_if { n ≤ 100 }`. `_witnesses/loops_above_hundred` never returns at `n > 100` and builds (expected.md).
3. **FA-3 (c06 `divide` marks).** The tool says it "rules out panics". But `lib.rt:12` has `panics_only_if { b ≡ 0 }`. The report itself observes panics at `(0..3, 0)` and `(4294967295, 0)` in a verified implementation.
4. **FA-4 (c06 `get` marks).** The tool says it "rules out panics". But `lib.rt:23` has `panics_only_if { length items.now ≤ i }`. The report observes 24 panics, e.g. at `([], 0)` and `([0], 1)`.
5. **FA-5 (c06 `half` marks).** The tool says it "rules out … not ending". But `lib.rt:34` has `total_if { n ≤ 100 }`. `_witnesses/no_panic_loops_above_100` runs `loop {}` at `n > 100` and builds. The reqs build fails `half_always_ends` at the goal `half-ends`, `n = 101`.
6. **I-1 (d02 `half_of_three`).** The tool says "HOLDS of its own body (proved)" with no vacuity note. The truth is VACUOUS: no call to `exact_half(3)` returns, and `_checks/odd_input_negated` (`≢ 1`) builds as well. INDEX allows a REQUIRED-like answer only "if the note says no call there returns". The tool's own run reports "did not return in 10 seconds at (3)", but the requirement line does not connect to it.
7. **I-2 (c05 `drop_front` result).** The tool says "Result: fixed by the contract: two calls … return the same (proved)", and the report never says NO CALLER. Its requires are contradictory: `IsSorted` gives item0 ≤ item1, and the third clause gives item1 < item0 (`_checks/no_caller` builds). expected.md: "'FIXED: 7' without NO CALLER would mislead". The statement is true only vacuously. The only hint is "Ran at 0 of 40 inputs tried".

The two M items:
- **d06**: the open `items.new` buffer at `[0,0]` (`[0,0]` vs `[0,7]`, from `_witnesses/overwrites_last`) is not reported. The report says "none of the 232 tried proved" and does not ask the fixed-result question.
- **d02**: there is no NO RESULT finding at odd `x`. The report shows only timeouts.

## 5. Confusing wording

- The echoed contract drops `panics_only_if` / `total_if` (d03, c06). As a result the marks line reads as a flat `#[total]`, while Observed panics sit right above it in the same report.
- "Result: not asked whether the contract fixes it" followed by "Other verified implementations: none of N tried proved" (d06, c07 `sort_pair`) reads like "fixed" to a hurried reader. The only hedge is the generic footer.
- "HOLDS of its own body (proved)" is used for REQUIRED, VACUOUS (d02 `half_of_three`) and other requirements alike. A reader cannot tell a strong answer from a vacuous one.
- "REQUIRED OR VACUOUS … whether any input meets its requires wasn't asked (see above)": "see above" points to a one-line "the generator failed" / "can't state a value of `items`" error (c02, c07) that does not explain the failure.
- In "Accounted for: no requirement's claims were asked: expected an expression, found `)` (note: the element of `Unit` is `tt` …)" (d03, c06), an internal compiler diagnostic leaks into user output. Its consequence is every requirement there falling to NOT SHOWN, and that is not stated.
- "fixed by the contract … (proved)" on a function with no caller (c05 `drop_front`) should be preceded by NO CALLER or "no admitted input found".
- "Ran at 0 of 40 inputs tried: 40 not proved to meet the requires" means two different things: true NO CALLER (c05 `drop_front`) and a real caller outside the default inputs (c05 `header_sum`). The wording does not tell them apart.
- "NOT SHOWN … no other implementation's result was tried against it": in several cases a breaking alternative was in hand at the very input the requirement names (d07 `one_from_zero` at (1,0), c03 `finds_second` at [0,1], c02 `zero_changes_nothing` at ([0],0)). The phrase hides that the tool simply didn't try it.
- Raw AnTT names like `Prim.Native.Nat.◌-◌ known.args.a known.args.b` and `known.min_max-second.result.1` appear in the "not fixed" lines. They are noise for users.
- `tools/follows/lib.sh: line 394: … Illegal instruction` lines on stderr (d03, c06) look like crashes. They are presumably the expected panics. [INFERENCE]
