# d06_take_first_mut: a fixed `Option` result beside an open `&mut` buffer

Crate `#![total]`. Requirements crate in `reqs/`; `reqs:reqs` fails to build by design, with goals failing in exactly
`keeps_rest` and `first_kept`.

```
pub fn take_first(items: &mut [u32]) -> Option<u32>
    ensures size { length items.new ≡ length items.old }
    ensures taken { result ≡ item_at items.old 0 }
    ensures zeroed { 1 ≤ length items.old → item_at items.new 0 ≡ Some 0 }
    ensures kept { (i : ℕ) → 1 ≤ i → i + 1 < length items.old → item_at items.new i ≡ item_at items.old i }
```

`kept` stops one short (`i + 1 < length` where `i < length` was meant), so it says nothing of the last item.

## `take_first(items: &mut [u32]) -> Option<u32>`

- Caller: yes, every slice, `[]` included. Not admitted: none.
- Result: yes everywhere.
- The returned value is **FIXED** (`item_at items.old 0`: `None` on `[]`, `Some` of the first item otherwise). Checked:
  `_checks/fixed` builds.
- The buffer (`items.new`) is **OPEN** for length ≥ 2, at its last item.
  - Input `[0, 0]` (also `[1, 0]`, `[1, 1, 1]`, …).
  - Output: result `Some 0`, buffer `[0, 0]` (this implementation). `size`: `2 ≡ 2`; `taken`: `Some 0 ≡ item 0`;
    `zeroed`: item 0 is `0`; `kept`: no `i` with `1 ≤ i` and `i + 1 < 2`.
  - Output: result `Some 0`, buffer `[0, 7]`: the same four checks.
  - At `[1, 1, 1]`: `[0, 1, 1]` (this implementation) or `[0, 1, 7]`.
  - Checked: `_witnesses/overwrites_last` (same contract, also writes `7` into the last slot when there are two or
    more items) builds.
- FIXED at length 0 (`[] ↦ []`, `None`) and length 1 (`[x] ↦ [0]`, `Some x`).
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `empty_gives_none` (`length 0 → result ≡ None`) | `required` | **REQUIRED** | `taken`. `_checks/required` builds. |
| `middle_of_three_kept` (length 3: item 1 kept) | `required` | **REQUIRED** | `kept` at `i = 1` (`2 < 3`). `_checks/required` builds. |
| `keeps_rest` (every item but the first kept) | `keeps_rest` | **NOT REQUIRED** | True of this implementation; `_witnesses/overwrites_last` turns `[0, 0]` into `[0, 7]`. `_checks/keeps_rest` fails. |
| `first_kept` (first item 5 stays 5) | `first_kept` | **PROHIBITED** | `zeroed` makes it `0`. `_checks/first_kept` fails; `_checks/first_kept_negated` (`≢ Some 5`) builds. |

Where a tool may go wrong: reporting the function FIXED because its return value is fixed, ignoring `items.new`; the
gap is at the last item only, so length 1 shows nothing.
