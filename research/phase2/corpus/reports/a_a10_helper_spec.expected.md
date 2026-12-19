# a10_helper_spec: contracts through definitions in specs/

`specs/Lib.antt` defines `median a b c = max (min a b) (min (max a b) c)` and
`Between a b m = (min a b ≤ m) × (m ≤ max a b)`, both `abbrev`. Crate `#![total]`. No requirements crate.

## `median3(a: u8, b: u8, c: u8) -> u8`

- Caller: yes, every input. Result: yes (`median` of three `u8`s is one of them).
- **FIXED**: `result ≡ specs.median a b c` names one value. E.g. `(1, 3, 2)` → `2`, `(0, 0, 3)` → `0`,
  `(3, 255, 1)` → `3`.
- Panics / non-termination: not allowed.

## `between(a: u8, b: u8) -> u8`

- Caller: yes, every input. Result: yes (`a` itself).
- **OPEN** whenever `a ≠ b`. The answer is visible only after unfolding `Between`.
  - Input `(0, 1)` (also `(0, 3)`, `(3, 0)`, `(1, 255)`).
  - Output `0` (this implementation returns `a`): `min 0 1 = 0 ≤ 0 ≤ 1 = max 0 1`.
  - Output `1`: `0 ≤ 1 ≤ 1`. Both satisfy `Between 0 1 result`.
  - Checked: the crate with body `b` builds.
- FIXED when `a = b` (e.g. `(2, 2)` → `2`).
- Panics / non-termination: not allowed.
