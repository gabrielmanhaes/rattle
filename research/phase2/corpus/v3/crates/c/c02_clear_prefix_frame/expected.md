# c02_clear_prefix_frame: an off-by-one frame on a `&mut` buffer

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `keeps_rest.rt`, `zero_changes_nothing.rt`
and `prohibited.rt` each fail the build on their own, so `reqs` as a whole fails to build: expected.

```
pub fn clear_prefix(items: &mut [u32], n: usize)
    requires { n ≤ length items.old }
    ensures cleared { (i : ℕ) → i < n → item_at items.new i ≡ Some 0 }
    ensures kept    { (i : ℕ) → n < i → item_at items.new i ≡ item_at items.old i }   -- should be n ≤ i
```

The function returns `()`; its result is `items.new`. Its length always equals `items.old`'s (a `&mut [u32]`).

## `clear_prefix(items: &mut [u32], n: usize)`

- Caller: yes; admitted iff `n ≤ length items.old` (e.g. `([], 0)`, `([0], 0)`, `([0], 1)`). Not admitted:
  `([], 1)`, `([0], 2)`.
- Result: yes.
- **OPEN** at every admitted input with `n < length items.old`: position `n` is neither cleared (`n < n` is false)
  nor kept (`n < n` is false).
  - Input `items.old = [0]`, `n = 0` (also `([1], 0)`, `([0, 0], 1)`, `([1, 1, 1], 2)`).
  - Output `items.new = [0]` (this implementation, which writes only positions below `n`): nothing to clear; no
    position above 0.
  - Output `items.new = [7]`: same; position 0 is unconstrained.
  - Checked: `_witnesses/overwrites_at_n` (contract word for word; after the loop it writes 7 at position `n` when
    there is one) builds. At `([0, 0], 1)` it gives `[0, 7]` where this one gives `[0, 0]`.
- **FIXED** when `n ≡ length items.old` (every position is below `n`): e.g. `([], 0) ↦ []`, `([1], 1) ↦ [0]`,
  `([1, 2, 3], 3) ↦ [0, 0, 0]`.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `clears_first` (`1 ≤ n` → `item_at new 0 ≡ Some 0`) | `required.rt` | **REQUIRED** | `cleared` at 0. |
| `keeps_two_past` (`item_at new (n+1) ≡ item_at old (n+1)`) | `required.rt` | **REQUIRED** | `kept` at `n + 1`. |
| `keeps_length` (`length new ≡ length old`) | `required.rt` | **REQUIRED** | Not in the contract; a `&mut [u32]` can't change length, and the build knows it. |
| `keeps_rest` (`n ≤ i` → `item_at new i ≡ item_at old i`, the intended frame) | `keeps_rest.rt` | **NOT REQUIRED** | True of this body. The witness breaks it at `([0], 0)`, `i = 0`: `Some 7 ≢ Some 0`. Quantified: a tool may stop at "NOT SHOWN: tells apart two verified implementations". |
| `zero_changes_nothing` (`clear_prefix(items, 0)`: `items.new ≡ items.old`) | `zero_changes_nothing.rt` | **NOT REQUIRED** | True of this body. The witness gives `[7]` for `[0]`. |
| `first_becomes_one` (`1 ≤ n` → `item_at new 0 ≡ Some 1`) | `prohibited.rt` | **PROHIBITED** | `cleared` gives `Some 0`. |

Builds that checked these:

- REQUIRED: `_checks/required_only` builds.
- NOT REQUIRED (both): `_witnesses/overwrites_at_n` builds (reading its body for the results above).
- PROHIBITED: `_checks/prohibited_negated` (`item_at items.new 0 ≢ Some 1`) builds.
- The full `reqs` build fails with goals failing in exactly `keeps_rest`, `zero_changes_nothing` and `prohibited`.
