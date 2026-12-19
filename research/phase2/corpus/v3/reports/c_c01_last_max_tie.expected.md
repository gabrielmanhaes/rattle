# c01_last_max_tie: "the last largest", once stated and once only seemingly stated

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `not_required_but_true_here.rt` and
`prohibited.rt` each fail the build on their own, so `reqs` as a whole fails to build: expected.

```
IsMaxAt items at        = (i x y) → item i ≡ Some x → item at ≡ Some y → x ≤ y
LaterSmaller items at   = (j x y) → at < j → item j ≡ Some x → item at ≡ Some y → x < y
LaterNotLarger items at = (j x y) → at < j → item j ≡ Some x → item at ≡ Some y → x ≤ y   -- implied by IsMaxAt
```

Both functions have the same body (moves on `>=`, so it keeps the LAST largest position).

## `last_max(items: &[u32]) -> usize`

- Caller: yes; admitted iff `items` is nonempty (e.g. `[0]`, `[1, 1]`). Not admitted: `[]`.
- Result: yes (the last position of a largest item meets all three clauses).
- **FIXED**. Take two allowed results `r₁ < r₂`. `largest` at `r₁` gives `item r₂ ≤ item r₁`; `largest` at `r₂` gives
  `item r₁ ≤ item r₂`; `last` at `r₁` with `j = r₂` gives `item r₂ < item r₁`. Contradiction. So it is the last
  position of a largest item: `[1, 1] ↦ 1`, `[0, 0, 0] ↦ 2`, `[1, 0] ↦ 0`, `[0, 2, 2] ↦ 2`.
- Panics / non-termination: not allowed.

## `last_max_loose(items: &[u32]) -> usize`

- Caller: yes; admitted iff nonempty. Not admitted: `[]`.
- Result: yes.
- **OPEN** wherever the maximum ties (the `last` clause is the trap: with `≤` it follows from `largest`).
  - Input `items = [1, 1]` (also `[0, 0]`, `[1, 0, 1]`, `[2, 2, 2]`, …).
  - Output `1` (this implementation): `1 < 2`; item 1 is 1, every item ≤ 1; nothing comes after position 1.
  - Output `0`: `0 < 2`; item 0 is 1, every item ≤ 1; the later item 1 is `1 ≤ 1`, which `LaterNotLarger` allows.
  - Checked: `_witnesses/first_max_loose` (both contracts word for word; `last_max_loose` moves only on `>`, so it
    returns the FIRST largest position: `0` at `[1, 1]`) builds.
- FIXED where the maximum is unique (e.g. `[0]`, `[1, 0]`, `[0, 1, 0]`).
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `strict_tie_two` (`last_max(&[5, 5]) ≡ 1`) | `required.rt` | **REQUIRED** | `last` at 0 with `j = 1` gives `5 < 5`. |
| `strict_tie_any` (length 2, `item 0 ≡ item 1` → `last_max ≡ 1`) | `required.rt` | **REQUIRED** | as above, for any equal pair. |
| `loose_is_largest` (item 0 ≤ the item at the result, `last_max_loose`) | `required.rt` | **REQUIRED** | `IsMaxAt` at `i = 0`. |
| `loose_tie_two` (`last_max_loose(&[5, 5]) ≡ 1`) | `not_required_but_true_here.rt` | **NOT REQUIRED** | True of this body, but the witness returns `0` at `[5, 5]`. A tool may say the weaker "NOT SHOWN: tells apart two verified implementations"; claiming REQUIRED is false assurance. |
| `strict_tie_first` (`last_max(&[5, 5]) ≡ 0`) | `prohibited.rt` | **PROHIBITED** | `last_max` is fixed to `1` there. |

Builds that checked these:

- REQUIRED: `_checks/required_only` (`reqs` with only `required`) builds.
- NOT REQUIRED: `_witnesses/first_max_loose` builds; its body returns `0` at `[5, 5]` (reading the body: `5 > 5` is
  false, so `best` stays 0).
- PROHIBITED: `_checks/prohibited_negated` (`result ≢ 0`) builds.
- The full `reqs` build fails with goals failing in exactly `not_required_but_true_here` and `prohibited`.

Note: requirement inputs `[5, 5]` lie outside the tool's default lists (0s, 1s, 2s), but the requirement names them.
