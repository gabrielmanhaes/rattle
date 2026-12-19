# d07_monus_distance: two specs/ definitions that read alike

Crate `#![total]`. Both functions have the same body (`|a − b|`); their contracts differ only in the specs/
definition. Requirements crate in `reqs/`; `reqs:reqs` fails to build by design, with goals failing in exactly
`one_from_zero`, `symmetric`, `apart_is_positive` and `prohibited`.

```
-- specs/Lib.antt
Distance a b d = (d ≡ a - b) ⊎ (d ≡ b - a)      -- `-` on ℕ stops at 0
Gap a b d = (b + d ≡ a) ⊎ (a + d ≡ b)

pub fn distance(a: u32, b: u32) -> u32  ensures { specs.Distance a b result }
pub fn gap(a: u32, b: u32) -> u32       ensures { specs.Gap a b result }
```

## `distance(a: u32, b: u32) -> u32`

- Caller: yes, every `(a, b)`. Result: yes everywhere.
- **OPEN** wherever `a ≠ b`: allowed results are exactly `|a − b|` and `0`, since one of `a - b`, `b - a` is `0` on
  naturals.
  - Input `(1, 0)` (also `(0, 1)`, `(3, 0)`, `(0, 4294967295)`, …).
  - Output `1` (this implementation): `1 ≡ 1 - 0` (left).
  - Output `0`: `0 ≡ 0 - 1` (right, `0 - 1 = 0`).
  - Checked: `_witnesses/distance_zero` (same contracts, `distance` always `0`) and
    `_witnesses/distance_zero_one_way` (`0` when `a > b`, else `b - a`) build.
- FIXED (`0`) where `a = b`.
- Panics / non-termination: not allowed.

## `gap(a: u32, b: u32) -> u32`

- Caller: yes. Result: yes.
- **FIXED**: `|a − b|`. Checked: `_checks/fixed` (two calls agree) builds.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `same_is_zero` (`distance(a, a) ≡ 0`) | `required` | **REQUIRED** | `a - a = 0`. `_checks/required` builds. |
| `at_most_larger` (`distance(a, b) ≤ max a b`) | `required` | **REQUIRED** | `_checks/required` builds. |
| `gap_one_from_zero` (`gap(1, 0) ≡ 1`) | `required` | **REQUIRED** | `_checks/required` builds. |
| `gap_symmetric` (relational: `gap(a, b) ≡ gap(b, a)`) | `required` | **REQUIRED** | `_checks/required` builds. |
| `one_from_zero` (`distance(1, 0) ≡ 1`) | `one_from_zero` | **NOT REQUIRED** | True of this implementation; both witnesses return `0` at `(1, 0)`. `_checks/one_from_zero` fails (AnTT: `result = 0`). |
| `symmetric` (relational: `distance(a, b) ≡ distance(b, a)`) | `symmetric` | **NOT REQUIRED** | True of this implementation, and of `_witnesses/distance_zero`; `_witnesses/distance_zero_one_way` gives `0` at `(1, 0)` and `1` at `(0, 1)`. A one-input change at `(1, 0)` breaks it. `_checks/symmetric` fails (AnTT: `a = 1, b = 0`, results `1`, `0`). |
| `apart_is_positive` (`a < b → 0 < distance(a, b)`) | `apart_is_positive` | **NOT REQUIRED** | True of this implementation; `_witnesses/distance_zero` returns `0` at `(0, 1)`. `_checks/apart_is_positive` fails (AnTT: `a = 0, b = 1, result = 0`). |
| `one_from_zero_is_two` (`distance(1, 0) ≡ 2`) | `prohibited` | **PROHIBITED** | Only `1` or `0` allowed. `_checks/prohibited` fails; `_checks/prohibited_negated` builds. |

Where a tool may go wrong: the two functions run alike everywhere; only the specs/ definitions differ. Reading
`Distance` as an absolute difference gives FIXED, and `symmetric` / `apart_is_positive` REQUIRED; all false.
