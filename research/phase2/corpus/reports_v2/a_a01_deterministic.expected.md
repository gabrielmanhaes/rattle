# a01_deterministic: fully determined contracts

Crate `#![total]`: no function may panic, and each must return. No requirements crate.

## `larger(x: u8, y: u8) -> u8`

- Caller: yes, every `(x, y)` (no `requires`).
- Result: yes (`max x y` is a `u8` because `x` and `y` are).
- **FIXED.** `ensures result ≡ max x y` names exactly one value for each input. E.g. `(1, 3)` → `3`, `(3, 3)` → `3`.
- Panics: not allowed. Non-termination: not allowed.

## `clamp(value: u8, low: u8, high: u8) -> u8`

- Caller: yes; admitted iff `low ≤ high` (e.g. `(0, 0, 0)`). Not admitted: `(0, 3, 1)`.
- Result: yes.
- **FIXED.** Given `low ≤ high`, the three cases `value < low`, `low ≤ value ≤ high`, `high < value` are exhaustive and
  disjoint; `below`, `kept` and `above` each pin the result (to `low`, `value`, `high`) in its case. So the result is
  `min high (max low value)`. Checked: a crate whose function calls `clamp` and states `result ≡ min high (max low value)`
  builds. E.g. `(0, 1, 3)` → `1`, `(2, 1, 3)` → `2`, `(255, 1, 3)` → `3`.
  (Without `below`/`above` the contract would be OPEN: `(0, 1, 3)` could give 1, 2 or 3.)
- Panics / non-termination: not allowed.

## `is_even(x: u32) -> bool`

- Caller: yes, every `x`. Result: yes.
- **FIXED.** A `bool` is `true` or `false`; `(result ≡ true) ↔ (x % 2 ≡ 0)` picks `true` exactly when `x` is even and
  `false` otherwise. E.g. `0` → `true`, `3` → `false`, `4294967295` → `false`.
- Panics / non-termination: not allowed.
