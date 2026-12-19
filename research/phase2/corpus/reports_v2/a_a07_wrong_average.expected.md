# a07_wrong_average: fixed, but wrong with respect to the doc comment

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `prohibited.rt` and `not_required.rt` each
fail the build on their own (so `reqs` as a whole fails: expected).

## `average(a: u32, b: u32) -> u32`

- Caller: yes, every input. Result: yes (`a/2 + b/2 < 2^32`).
- **FIXED**: `ensures result ≡ a / 2 + b / 2` names one value. But the doc comment asks for `(a + b) / 2`, and the two
  differ exactly when both `a` and `b` are odd: `(1, 1)` → contract `0`, doc `1`; `(3, 3)` → `2` vs `3`. A tool reports
  FIXED, and the bug shows only against requirements. `(1, 1)` is among the simplest inputs.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `average_of_two_and_four` (`average(2, 4) ≡ 3`) | `required.rt` | **REQUIRED** | `2/2 + 4/2 = 3`. Builds. |
| `at_most_larger` (`result ≤ max a b`) | `required.rt` | **REQUIRED** | `a/2 + b/2 ≤ m/2 + m/2 ≤ m` for `m = max a b`. Builds. |
| `average_of_one_and_one` (`average(1, 1) ≡ 1`) | `prohibited.rt` | **PROHIBITED** | Contract forces `0 ≠ 1`. Checked: `result ≢ 1` builds. |
| `is_the_rounded_down_average` (`∀ a b. result ≡ (a + b) / 2`) | `not_required.rt` | **NOT REQUIRED** | Broken at `(1, 1)` (`0 ≠ 1`) by every implementation, including this one. Holds at e.g. `(2, 4)`, `(0, 0)`. |

**Uncertain (labelling only):** for `is_the_rounded_down_average`, the contract implies the requirement fails at
`(1, 1)` but holds at `(0, 0)`. So it is neither implied nor "never holds". NOT REQUIRED (with the witness
`(1, 1)` → `0`, from the contract's only implementation) is the right label. PROHIBITED would be wrong, since the
requirement holds at most inputs. The counterexample comes from the function itself, not from "another" implementation,
because the contract is FIXED.
