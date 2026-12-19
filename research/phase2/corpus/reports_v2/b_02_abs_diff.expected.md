# 02_abs_diff — expected

Crate: `crate/` (`subject`), `#![total]`. No requirements crate.

```
pub fn abs_diff(a: u32, b: u32) -> u32
    ensures { result + min a b ≡ max a b }
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `abs_diff` | yes (no `requires`) | yes | **FIXED (determinate)** | no | no |

## Fixed

The contract never names the answer, but it determines it. In ℕ, addition cancels:
if `r₁ + min a b ≡ max a b` and `r₂ + min a b ≡ max a b`, then `r₁ ≡ r₂`
(both equal `max a b - min a b`). So two results allowed at the same `(a, b)` are equal.

Examples: `(0, 3) ↦ 3`, `(3, 0) ↦ 3`, `(2, 2) ↦ 0`, `(0, 4294967295) ↦ 4294967295`.

## Can return

`max a b - min a b ≤ max a b < 2^32`, so the forced value fits a `u32`; the implementation
returns it at every input.

## Panics / non-termination

`#![total]`: no panics, terminates.
