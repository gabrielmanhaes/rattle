# Adequacy corpus, owner `d`

Each case is `CASE/crate` (`//build/adequacy_corpus/d/CASE/crate:subject`, builds and proves), a `CASE/reqs`
(`:reqs`, which fails to build by design: each requirement that isn't implied is in its own module), and
`CASE/expected.md` with the justified ground truth.

Not cases, and nothing depends on them:

- `CASE/_witnesses/NAME` (`:subject`): other verified implementations, the same contracts word for word, each builds.
  Every OPEN, NOT REQUIRED, "result exists" and "panic / non-termination allowed" claim names the witness behind it.
- `CASE/_checks/NAME` (`:reqs`, or `:subject` for a changed crate): one build per claim. `_checks/required` is the
  requirements crate with only `required` (builds: REQUIRED); `_checks/MODULE` is it with only that module (fails:
  not implied); `_checks/*_negated` proves the negation (builds: PROHIBITED, or with the module also building,
  VACUOUS); `_checks/fixed` proves two calls agree (builds: FIXED). Each `expected.md` says which build checked what,
  and whether it builds or fails.

| Case | What it covers | Expected headline |
|---|---|---|
| `d01_checked_add_edge` | `Option<u8>` result, off-by-one edge, `u8` range | `checked_add` OPEN only where `a + b = 255`, e.g. `(255, 0)`: `Some 255` or `None`. Reqs: `two_and_three`, `none_on_overflow` (needs the type range) REQUIRED; `some_when_fits` NOT REQUIRED (true here); `wraps` PROHIBITED. |
| `d02_exact_half_vacuous` | per-input no result under `#[partial]`; no caller through a specs/ definition; vacuous requirements | `exact_half` FIXED (`x / 2`) where it returns, NO RESULT at odd `x`, panics and non-termination allowed everywhere. `offset_in` NO CALLER (`Below hi lo` swapped). Reqs: `half_of_ten`, `rounds_down` REQUIRED; `half_of_three` (odd input), `offset_below_end` (no caller), `half_of_negative` (`x < 0`) VACUOUS; `half_of_four_is_three` PROHIBITED. |
| `d03_mark_conditions` | `panics_only_if`, `total_if` under `#![total]`; requirements with their own marks | `divide` FIXED (`a / b`, and `0` at `b = 0`), result exists at `b = 0`, panics allowed only at `b = 0`, must end. `countdown` FIXED (`0`), non-termination allowed only at `n > 100`, no panics. Reqs: `ten_by_two`, `by_zero_gives_zero`, `fifty_ends`, `two_hundred_gives_zero` REQUIRED; `no_panic_at_zero` (broken by this body), `two_hundred_ends` (true here) NOT REQUIRED; `rounds_up` PROHIBITED. |
| `d04_min_index_ties` | first vs any smallest position; a wrapper; FIXED only by a hand proof | `first_min` FIXED; `any_min` OPEN at `[0, 0]`: `0` or `1`. Reqs: `first_of_two_ties`, `any_at_most_first` REQUIRED; `later_ones_larger` NOT REQUIRED (broken by every implementation at `[0, 0]`, holds at `[0]`); `any_first_of_two_ties` NOT REQUIRED (true here); `first_second_of_two_ties` PROHIBITED. |
| `d05_saturate_gap` | open only outside the default inputs; relational requirement | `to_byte` OPEN at `256..=65535`, e.g. `256`: `255` or `0`; fixed at every default input. Reqs: `keeps_small`, `seventy_thousand` REQUIRED; `saturates`, `monotone`, `thousand` NOT REQUIRED (all true here); `wraps` PROHIBITED. |
| `d06_take_first_mut` | `&mut [u32]` plus `Option` result; open buffer, fixed return value | `take_first` returns a FIXED value; buffer OPEN at length ≥ 2, e.g. `[0, 0]`: `[0, 0]` or `[0, 7]`. Reqs: `empty_gives_none`, `middle_of_three_kept` REQUIRED; `keeps_rest` NOT REQUIRED (true here); `first_kept` PROHIBITED. |
| `d07_monus_distance` | specs/ definitions that read alike (`ℕ` subtraction stops at 0) | `distance` OPEN wherever `a ≠ b`, e.g. `(1, 0)`: `1` or `0`; `gap` FIXED. Reqs: `same_is_zero`, `at_most_larger`, `gap_one_from_zero`, `gap_symmetric` REQUIRED; `one_from_zero`, `symmetric`, `apart_is_positive` NOT REQUIRED (all true here); `one_from_zero_is_two` PROHIBITED. |
| `d08_unsupported_mut_ref` | `&mut u32` (unsupported) wrapper; `Option<u32>` parameter; `accepted` | `lower` not tried / unsupported (truth: OPEN at `2`: `1` or `0`); `step_down` OPEN at `2` (accepted); `or_zero` OPEN at `None`: `0` or `1`. Reqs: `step_one_to_zero`, `lower_one_to_zero`, `or_zero_five` REQUIRED; `lower_by_one`, `none_gives_zero` NOT REQUIRED (true here); `lower_keeps` PROHIBITED. |

Points where the right *wording* is uncertain (the truth isn't):

- `d02` `half_of_three`: its build and its negation's both pass. VACUOUS is the truth; a tool may print REQUIRED
  with a vacuity note, which is acceptable only if the note says no call there returns.
- `d02` `exact_half`: no result per input (odd `x`), not for the whole function.
- `d03` `divide` at `b = 0`: the result exists (`0`), though this body never returns there; panic allowed there only.
- `d04` `first_min`: FIXED, but the default tactic doesn't prove it (`_checks/fixed` has a proof by hand); a tool
  should say it didn't show it, never OPEN.
- `d04` `later_ones_larger`: NOT REQUIRED, broken by this very implementation; a tool limited to alternatives may say
  NOT SHOWN, but it must not say PROHIBITED (it holds at `[0]`).
- `d05`: without `--inputs` covering 256..65535, NOT SHOWN for `saturates` / `monotone` / OPEN is the honest tool
  answer; `thousand` names its input, so a tool can break it without `--inputs`.
- `d08` `lower` / `lower_by_one`: truth OPEN / NOT REQUIRED; the expected tool answer is unsupported / NOT SHOWN.
