# 08_no_caller_window — expected

Crate: `crate/` (`subject`), `#![total]`. No requirements crate.

```
pub fn offset_in_window(x: u32, lo: u32) -> u32
    requires lower { lo < x }
    requires upper { x < lo + 1 }
    ensures { result + lo ≡ x }
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `offset_in_window` | **NO CALLER** | (vacuous) | (vacuous) | (vacuous) | (vacuous) |

## NO CALLER

The two `requires` say `lo < x < lo + 1`. In ℕ, `lo < x` is `lo + 1 ≤ x`, which contradicts
`x < lo + 1`. So no `(x, lo)` — of any size, not only within `u32` — meets the `requires`, and
no verified caller can call the function. The off-by-one is in `lower`: it should be
`lo ≤ x`, which admits exactly `x ≡ lo` (offset 0).

## Everything else is vacuous

Every goal of any body sits under the contradictory `requires`, so every function with this
header verifies, including ones that panic or loop (even under `#![total]`). There is no
admitted input at which to ask what it returns, whether the result is fixed, or whether it
may panic or not terminate. The tool should report NO CALLER and nothing else as a finding
(in particular, not "fixed" and not a NO RESULT).
