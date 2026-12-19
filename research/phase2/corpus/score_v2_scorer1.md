# Scoring of adequacy.sh v2 against the held-out corpus (scorer 1)

Sources: `research/phase2/corpus/reports_v2/*.txt` (tool, v2) vs `reports_v2/*.expected.md` (truth). Claims were checked
against `rattle/build/adequacy_corpus/{a,b}/…/crate/src/lib.rt`, the `b/_witnesses/` crates and `ADEQUACY_MODEL.md`.
No builds or tool runs. The method and item set are the same as `score_v1_scorer1.md`, so the two can be compared row by
row. Each function gets one **result** item (FIXED / OPEN / NO CALLER / NO RESULT / unsupported) and one **marks** item
(panics / not ending). There are extra items where expected.md names a specific finding (no result at some inputs, the
admission line in a05), and one item per requirement. Classes: C = CORRECT, CW = CORRECT-WEAKER, I = INCORRECT,
FA = INCORRECT + FALSE-ASSURANCE (critical), M = MISSED. Every shown alternative (`at (…): this one gives X; another
gives Y`) was checked: Y against the contract at that input, X against the body. Panic / never-returns alternatives were
checked against the mark. Hidden alternatives ("and N more") were not checked.

| case | item | expected | tool said | class | note |
|---|---|---|---|---|---|
| a01 | `larger` result | FIXED | fixed (proved); none of 77 proved | C | |
| a01 | `larger` marks | no panic, terminates | rules out both (#[total]) | C | |
| a01 | `clamp` result | FIXED | fixed (proved); ran 25/40; none of 44 proved | C | |
| a01 | `clamp` marks | no panic, terminates | rules out both | C | |
| a01 | `is_even` result | FIXED | fixed (proved) | C | |
| a01 | `is_even` marks | no panic, terminates | rules out both | C | |
| a02 | `argmax` result | OPEN at ties, e.g. `[1,1]` → 0 or 1 | not shown fixed; OPEN 11/60, e.g. `[1,1]`: 0 vs 1 | C | 4 witnesses valid (ties; 1 < length, item 1 is the max) |
| a02 | `argmax` marks | no panic, terminates | rules out both | C | |
| a03 | `sort3` result | OPEN | not asked (&mut); OPEN 14/58, e.g. `[0,1,1]` → `[1,1,1]` | C | 4 witnesses valid (sorted, length 3) |
| a03 | `sort3` marks | no panic, terminates | rules out both | C | |
| a03 | req `first_at_most_last` | REQUIRED | REQUIRED (proved) | C | |
| a03 | req `keeps_items` | NOT REQUIRED | NOT SHOWN: "no other implementation tried was shown to break it" | CW | label is weaker and true. The reason it gives is false: its own witness `[0,1,1]` → `[1,1,1]` breaks `SameItems` (count of 0 goes from 1 to 0). The report also prints "no requirement's claims were asked: the generator failed" |
| a04 | `no_caller` | NO CALLER | NO CALLER (proved) | C | it also prints "fixed (proved)" and "the mark rules out panics", which are vacuous (see wording) |
| a04 | `no_result` | NO RESULT | NO RESULT (proved) | C | it also prints "fixed (proved)" (vacuous) and "Ran at 0 of 5 … that the requires was proved to admit", although there is no `requires` |
| a04 | `no_result` marks | no panic; not ending allowed (forced) | rules out panics, not never returning; did not return in 10 s at 0,1,2,3,255 | C | "forced" follows from the NO RESULT headline |
| a04 | `some_inputs_no_result` result | FIXED where it returns (`x`) | fixed (proved) | C | |
| a04 | `some_inputs_no_result` no result at x ≥ 100 (255) | flagged: no result possible | "Observed: this implementation did not return in 10 seconds at (255)" | CW | 255 is flagged, but only as how this body behaves. The report does not say that the contract leaves no result there |
| a04 | `some_inputs_no_result` marks | no panic; not ending allowed | rules out panics, not never returning; loop witnesses at 0–3 | C | witnesses valid (`#[never_panics]` allows `loop {}`) |
| a05 | `double` result | FIXED where it returns (`2x`) | fixed (proved); none of 12 proved | C | the v1 contradictory "Result: OPEN" line is gone |
| a05 | `double` no result at x ≥ 128 (255) | flagged: no u8 result | "Observed: this implementation panics at (255)" | CW | flagged as this body's behaviour, not as forced by the contract |
| a05 | `double` caller | every x admitted | "Ran at 4 of 5 inputs tried: those that the requires was proved to admit" | I | there is no `requires`, so 255 is admitted. It was not counted because it panicked. The "Observed" line now gives the real reason |
| a05 | `double` marks | panic and not ending allowed | nothing rules out either (partial); panic/loop witnesses at 0, 1 | C | 4 witnesses valid |
| a05 | `predecessor` result | FIXED where it returns (`x-1`) | fixed (proved); none of 10 proved | C | |
| a05 | `predecessor` no result at 0 | flagged | "Observed: this implementation panics at (0)" | CW | same as `double` |
| a05 | `predecessor` caller | every x admitted | "Ran at 4 of 5 … that the requires was proved to admit" | I | same false attribution. v1 said "0 of 5" here |
| a05 | `predecessor` marks | panic and not ending allowed | nothing rules out either; witnesses at 1, 2 | C | 4 witnesses valid |
| a06 | `index_of` result | FIXED (overconstrained) | fixed (proved); ran 30/40; none of 124 proved | C | |
| a06 | `index_of` marks | no panic, terminates | rules out both | C | |
| a07 | `average` result | FIXED | fixed (proved); none of 68 proved | C | |
| a07 | `average` marks | no panic, terminates | rules out both | C | |
| a07 | req `average_of_two_and_four` | REQUIRED | REQUIRED (proved) | C | |
| a07 | req `at_most_larger` | REQUIRED | REQUIRED (proved) | C | |
| a07 | req `average_of_one_and_one` | PROHIBITED | PROHIBITED (proved) | C | |
| a07 | req `is_the_rounded_down_average` | NOT REQUIRED | NOT SHOWN | CW | the counterexample `(1,1)` → 0 comes from the only implementation (the contract is FIXED). The tool ran 25 inputs [INFERENCE: these include (1,1)] but looks only for an "other" implementation that breaks it |
| a08 | `swap_front` result | OPEN at length ≥ 3 | not asked (&mut); none of 77 proved | CW | unchanged from v1. Length-3 inputs were tried (36/40 admitted), yet no tail-changing alternative was found |
| a08 | `swap_front` marks | no panic, terminates | rules out both | C | |
| a09 | `halve_partial` result | FIXED | fixed (proved); none of 10 proved | C | the v1 double headline is gone |
| a09 | `halve_partial` marks | panic and not ending allowed | nothing rules out either; panic/loop witnesses at 0, 1 | C | valid |
| a09 | `halve_quiet` result | FIXED | fixed (proved) | C | |
| a09 | `halve_quiet` marks | no panic; not ending allowed | rules out panics, not never returning; loop witnesses 0–3 | C | valid |
| a09 | `halve_total` result | FIXED | fixed (proved) | C | |
| a09 | `halve_total` marks | no panic, terminates | rules out both | C | |
| a10 | `median3` result | FIXED | fixed (proved); none of 72 proved | C | |
| a10 | `median3` marks | no panic, terminates | rules out both | C | |
| a10 | `between` result | OPEN when a ≠ b | not fixed (AnTT a=0,b=1: 1 vs 0); OPEN 27/65 | C | 4 witnesses valid, e.g. (2,0): 2 vs 1 |
| a10 | `between` marks | no panic, terminates | rules out both | C | |
| a11 | `Counter::new` | unsupported (truth FIXED) | fixed (proved); alternatives not tried: method | C | expected.md says it "must not report FIXED". The claim is still true; same deviation scored C in v1 |
| a11 | `Counter::bump` | unsupported | not asked; not tried: method | C | |
| a11 | `Counter::advance` | unsupported (truth OPEN) | not asked; not tried: method | C | |
| a11 | `Counter::get` | unsupported (truth FIXED) | fixed (proved); not tried | C | true; same deviation |
| a11 | `count_of` | unsupported (truth FIXED) | fixed (proved); can't write `&Counter` | C | true; same deviation |
| a11 | `either` | unsupported (generic) | not asked (needs numbers / shared refs); not tried: generic | C | the reason is now accurate (v1 said "&mut or owned") |
| a11 | `larger_of` | unsupported (tuple) | not asked; can't write `(u8, u8)` | C | |
| a11 | `identity` result | FIXED | fixed (proved); none of 13 proved | C | |
| a11 | `identity` marks | no panic, terminates | rules out both | C | |
| a12 | `shrink` result | OPEN for x ≥ 2 | not fixed (AnTT x=2: 1 vs 0); OPEN 5/10 | C | 4 witnesses valid (e.g. 255: 127 vs 126 ≤ 127) |
| a12 | `shrink` marks | no panic, terminates | rules out both | C | |
| a12 | req `shrinks` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_one_to_zero` | REQUIRED | REQUIRED (proved) | C | |
| a12 | req `shrinks_four_to_zero` | NOT REQUIRED | NOT SHOWN | CW | x = 4 is not among the tried inputs. The current body (2 at 4) breaks it, but it is not an "other" implementation |
| a12 | req `shrinks_four_to_two` | NOT REQUIRED | NOT SHOWN | CW | expected.md names NOT SHOWN as weaker but consistent |
| a12 | req `shrinks_four_to_three` | PROHIBITED | PROHIBITED (proved) | C | |
| b01 | `parse_digit` result | OPEN at non-digits | not fixed (AnTT c=0: None vs Some 2); OPEN 21/21 | C | 4 witnesses valid (`Some 0..3` at 0) |
| b01 | `parse_digit` marks | panic and not ending allowed | nothing rules out either (unmarked); panic/loop witnesses | C | valid |
| b02 | `abs_diff` result | FIXED | fixed (proved); none of 67 proved | C | |
| b02 | `abs_diff` marks | no panic, terminates | rules out both | C | |
| b03 | `clamp` result | OPEN where lo < hi | not fixed (AnTT (0,0,1): 1 vs 0); OPEN 20/44 | C | 4 witnesses valid (e.g. (1,0,1): 1 vs 0) |
| b03 | `clamp` marks | no panic, terminates | rules out both | C | |
| b03 | req `in_range` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `pinned` | REQUIRED | REQUIRED (proved) | C | |
| b03 | req `keeps_inside` | NOT REQUIRED | NOT REQUIRED: at (0,0,1) it returns 1 (proved) | C | matches expected.md's witness |
| b03 | req `idempotent` | NOT REQUIRED | NOT SHOWN | CW | expected.md predicts exactly this from one-input variants. `_witnesses/03_idempotence_breaker` shows NOT REQUIRED |
| b03 | req `below_lo` | PROHIBITED | PROHIBITED (proved) | C | |
| b04 | `find_first` result | FIXED | fixed (proved); none of 166 proved | C | |
| b04 | `find_first` marks | no panic, terminates | rules out both | C | |
| b05 | `find_any` result | OPEN in value | not shown fixed; OPEN 4/168, e.g. `([1,1],1)`: Some 1 vs Some 0 | C | all 4 value witnesses valid (this body scans from the back: Some(len−1)). v1 was CW (loop witnesses only) |
| b05 | `find_any` marks | no panic; not ending allowed | rules out panics, not never returning; loop witnesses | C | valid |
| b06 | `saturating_add` result | FIXED | fixed (proved); none of 81 | C | |
| b06 | `saturating_add` marks | no panic, terminates | rules out both | C | |
| b07 | `bump` result | OPEN (frame gap) | not asked (&mut); OPEN 5/44, e.g. `([0,0],1)`: `[0,1]` vs `[1,1]` | C | 4 witnesses valid (slot i bumped, the other slot changed) |
| b07 | `bump` marks | no panic, terminates | rules out both | C | |
| b08 | `offset_in_window` | NO CALLER | NO CALLER (proved) | C | also prints "fixed (proved)" and "the mark rules out panics", which expected.md says should not be reported (vacuous, see wording) |
| b09 | `spin` | NO RESULT | NO RESULT (proved); did not return in 10 s at all 5 | C | also prints vacuous "fixed (proved)" |
| b09 | `spin` marks | panic and not ending allowed | nothing rules out either (partial) | C | |
| b10 | `fetch_increment` result | FIXED | not asked (&mut); none of 65 proved | CW | unchanged; never states FIXED |
| b10 | `fetch_increment` marks | no panic, terminates | rules out both | C | |
| b11 | `Counter::new` | unsupported | fixed (proved); not tried: method | C | true; same deviation as a11 |
| b11 | `Counter::get` | unsupported | fixed (proved); not tried | C | true |
| b11 | `Counter::advance` | unsupported (truth OPEN) | not asked; not tried: method | C | |
| b11 | `read` | unsupported | fixed (proved); can't write `&Counter` | C | true |
| b11 | `at_most` result | OPEN | not fixed (AnTT x=1: 1 vs 0); OPEN 9/13 | C | 4 witnesses valid |
| b11 | `at_most` marks | no panic, terminates | rules out both | C | |
| b12 | `sanitize_percent` result | OPEN for p > 100 | not fixed (AnTT p=101: 1 vs 0); OPEN 3/14 at 255 | C | 3 witnesses (99, 0, 1) valid |
| b12 | `sanitize_percent` marks | no panic, terminates | rules out both | C | |
| b12 | req `valid` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `idempotent` | REQUIRED | REQUIRED (proved) | C | |
| b12 | req `saturates` | NOT REQUIRED | NOT REQUIRED: at (255) it returns 99 (proved) | C | 99 ≤ 100 and `keeps` is vacuous at 255 |
| b12 | req `repeatable` | NOT REQUIRED | NOT SHOWN | CW | expected.md names NOT SHOWN as the expected tool answer. `_witnesses/12_stateful` gives (100, 0) |
| b12 | req `above_hundred` | PROHIBITED | PROHIBITED (proved) | C | |

## Totals (99 items, same item set as v1)

| Class | All | Part a (62) | Part b (37) |
|---|---|---|---|
| CORRECT | 86 | 52 | 34 |
| CORRECT-WEAKER | 11 | 8 | 3 |
| INCORRECT | 2 | 2 | 0 |
| FALSE-ASSURANCE | **0** | 0 | 0 |
| MISSED | 0 | 0 | 0 |

CW items: a03 `keeps_items`, a04 no result at 255, a05 ×2 (no result at 255 / 0), a07 `is_the_rounded_down_average`,
a08 `swap_front`, a12 `shrinks_four_to_zero`, a12 `shrinks_four_to_two`, b03 `idempotent`, b10 `fetch_increment`,
b12 `repeatable`.

By kind:
- Runs: all 24 exit 0. In v1, a04, a07, b08 and b09 crashed.
- Requirements: 27 items. REQUIRED 11/11 C. PROHIBITED 5/5 C. NOT REQUIRED: 2 C (both pointwise, with a witness at a tried
  input) and 7 NOT SHOWN (CW). None is labelled with more certainty than the evidence gives.
- Vacuity: NO CALLER 2/2 and NO RESULT 2/2 found. The 3 "no result at some inputs" findings show up only as run
  observations of this body (CW).
- Shown witnesses: every one checked was valid (a02 4, a03 4, a04 4, a05 8, a09 8, a10 4, a12 4, b01 8, b03 4, b05 8,
  b07 4, b11 4, b12 3), and every "this one gives X" matched the body.

## FA and I items

FALSE-ASSURANCE: none. Every "(proved)" claim in the 24 reports was checked against the truth and holds. The "fixed"
claims for NO CALLER / NO RESULT functions hold vacuously (see wording).

INCORRECT:
1. **a05 `double` admission line.** "Ran at 4 of 5 inputs tried: those that the requires was proved to admit". `double`
   has no `requires`, so all 5 inputs (0, 1, 2, 3, 255) are admitted. 255 is missing because the body panics there
   (`x ≥ 128` → `panic!()`), as the next line, "Observed: this implementation panics at (255)", says.
2. **a05 `predecessor` admission line.** "Ran at 4 of 5 …" is wrong in the same way. 0 is admitted (no `requires`), and
   the body panics there (`x == 0` → `panic!()`).

## Confusing wording

- **"Ran at K of N inputs tried: those that the requires was proved to admit"** counts the runs that returned, not the
  admitted inputs. It also appears with no `requires` at all: a04 `no_result` "0 of 5", a04 `some_inputs_no_result`
  "4 of 5", b09 `spin` "0 of 5", a05 "4 of 5". For b08 "0 of 25" the count and the reason happen to agree.
- **"Result: fixed by the contract … (proved)" under NO CALLER / NO RESULT** (a04 `no_caller`, `no_result`; b08; b09).
  This is vacuously true, but expected.md for a04 and b08 says not to report it. For b08 and a04 `no_caller` the line
  "the mark rules out panics, and not ending" is also vacuous: under contradictory `requires`, a panicking body verifies.
- **"NOT SHOWN: … no other implementation tried was shown to break it"** (a03 `keeps_items`) contradicts the report's
  own OPEN witness `[0,1,1]` → `[1,1,1]`, which breaks `SameItems`. Just above, the same report says "no requirement's
  claims were asked: the generator failed" ("this version can't state a value of `items`"). The real reason is that
  nothing was asked, not that nothing broke it.
- **NOT SHOWN for a07 `is_the_rounded_down_average`**. The only implementation breaks it at (1,1), an input the tool
  ran [INFERENCE], but the wording looks only at "other" implementations. The same applies to a12 `shrinks_four_to_zero`,
  where the body itself gives 2 at 4.
- **"Observed: this implementation panics / did not return at (x)"** (a04, a05) is the only sign that no result exists
  there, and it reads as a property of this body, not of the contract.
- **"Result: not asked … " followed by "Result: OPEN"** (a03, b07). There are two "Result:" headlines, and the first
  reads as if the result question was skipped.
- **"not fixed: AnTT's values meet the contract with two results: at `known.…`"**: raw solver names, and a level-1 value
  phrased as definite. All 6 were right.
- **Rendering:** `requires { … }` is fine now. `either` still prints an empty contract line.

## Comparison with v1

v1 totals were counted from **`score_v1_scorer1.md`** (99 items, the same item set as here). The split by part was
recomputed from its table.

| Class | v1 all | v2 all | v1 a | v2 a | v1 b | v2 b |
|---|---|---|---|---|---|---|
| C | 67 | 86 | 41 | 52 | 26 | 34 |
| CW | 3 | 11 | 1 | 8 | 2 | 3 |
| I | 2 | 2 | 2 | 2 | 0 | 0 |
| FA | 10 | **0** | 4 | 0 | 6 | 0 |
| M | 17 | 0 | 14 | 0 | 3 | 0 |

- All 10 v1 FAs (requirements reported "REQUIRED (proved)") are now correct: 4 PROHIBITED / NOT REQUIRED labels are C
  and 6 NOT SHOWN labels are CW. That accounts for most of the CW increase.
- All 17 v1 MISSED items are now covered: the 4 crashes are fixed, NO CALLER / NO RESULT are found, and the a05 no-result
  inputs are observed (CW).
- b05 went from CW to C (value-level witnesses are now shown). a09 / a05 lost the contradictory second "Result: OPEN"
  headline.
- What has not changed: the a05 admission line is still I (the wording now says "4 of 5" for both functions), and
  a08 / b10 are still CW.
