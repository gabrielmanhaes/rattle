# 06_saturating_add — expected

Crate: `crate/` (`subject`), `#![total]`. No requirements crate.

```
pub fn saturating_add(a: u8, b: u8) -> u8
    ensures { result ≡ min (a + b) 255 }
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `saturating_add` | yes (no `requires`) | yes | **FIXED (determinate)** | no | no |

## Fixed

The `ensures` is an equation `result ≡ <term of a, b>`: two allowed results are both equal to
`min (a + b) 255`. Examples: `(1, 2) ↦ 3`, `(255, 1) ↦ 255`, `(0, 0) ↦ 0`, `(255, 255) ↦ 255`.
(`a + b` is in ℕ, so it does not wrap.)

## Can return

`min (a + b) 255 ≤ 255` fits a `u8`; the implementation returns it at every input.

## Panics / non-termination

`#![total]`: no panics, terminates.
