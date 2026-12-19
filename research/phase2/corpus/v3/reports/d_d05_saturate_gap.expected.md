# d05_saturate_gap: open only away from the default inputs

Crate `#![total]`. Requirements crate in `reqs/`; `reqs:reqs` fails to build by design, with goals failing in exactly
`saturates`, `monotone`, `thousand` and `prohibited`.

```
pub fn to_byte(x: u32) -> u8
    ensures fits { x ≤ 255 → result ≡ x }
    ensures saturates { 65535 < x → result ≡ 255 }
```

The doc says "or 255 if it is larger"; `saturates` starts at 65536 (a `u16` bound), not 256.

## `to_byte(x: u32) -> u8`

- Caller: yes, every `x`. Result: yes everywhere.
- **OPEN** exactly for `256 ≤ x ≤ 65535`, where neither clause applies and any byte is allowed.
  - Input `256` (also `1000`, `65535`). **None of the tool's default inputs (0–3 and 4294967295) is in this range**:
    the result is fixed at each of them (`0..3 ↦ itself`, `4294967295 ↦ 255`). Finding the gap needs `--inputs`.
  - Output `255` (this implementation): both clauses vacuous (`256 ≤ 255` and `65535 < 256` are false).
  - Output `0`: both clauses vacuous.
  - Checked: `_witnesses/zero_in_gap` (same contract, returns `0` for `256..=65535`) builds.
- FIXED for `x ≤ 255` (`x`) and `x > 65535` (`255`).
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `keeps_small` (`x ≤ 255 → result ≡ x`) | `required` | **REQUIRED** | `fits`. `_checks/required` builds. |
| `seventy_thousand` (`to_byte(70000) ≡ 255`) | `required` | **REQUIRED** | `saturates`. `_checks/required` builds. |
| `saturates` (`255 < x → result ≡ 255`) | `saturates` | **NOT REQUIRED** | True of this implementation; `_witnesses/zero_in_gap` returns `0` at `256`. `_checks/saturates` fails (AnTT: `x = 256, result = 0`). |
| `monotone` (relational: `x ≤ y → to_byte x ≤ to_byte y`) | `monotone` | **NOT REQUIRED** | True of this implementation; `_witnesses/zero_in_gap` gives `255` at `255` and `0` at `256`. A one-input change at `256` breaks it at the pair `(255, 256)`. `_checks/monotone` fails (AnTT: `x = 1, y = 256` with results `1`, `0`). |
| `thousand` (`to_byte(1000) ≡ 255`) | `thousand` | **NOT REQUIRED** | True of this implementation; `_witnesses/zero_in_gap` returns `0`. The requirement names its input, so no `--inputs` is needed. `_checks/thousand` fails. |
| `wraps` (`to_byte(70000) ≡ 112`, what `x as u8` gives) | `prohibited` | **PROHIBITED** | `saturates` forces `255`. `_checks/prohibited` fails; `_checks/prohibited_negated` builds. |

Where a tool may go wrong: reporting `to_byte` as fixed (or "no other implementation") from the default inputs alone;
`saturates` and `monotone` only break at inputs from 256 to 65535, so without `--inputs` a tool should say NOT SHOWN,
never REQUIRED.
