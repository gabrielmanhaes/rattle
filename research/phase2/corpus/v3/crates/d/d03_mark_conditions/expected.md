# d03_mark_conditions: panics or non-termination allowed at some inputs only

Crate `#![total]`. `divide` has `panics_only_if`, which replaces only what the crate's mark says of panics (it must
still end); `countdown` has `total_if`, which replaces only what it says of ending (it must still not panic).
Requirements crate in `reqs/` (no crate mark; each requirement carries its own mark, which is part of what it asks);
`reqs:reqs` fails to build by design, with goals failing in exactly `no_panic_at_zero`, `ends_above_hundred` and
`prohibited`.

```
pub fn divide(a: u32, b: u32) -> u32
    panics_only_if { b ≡ 0 }
    ensures { result ≡ a / b }

pub fn countdown(n: u32) -> u32
    total_if { n ≤ 100 }
    ensures { result ≡ 0 }
```

## `divide(a: u32, b: u32) -> u32`

- Caller: yes, every `(a, b)`. Not admitted: none.
- Result: yes at every input, **including `b = 0`**: there the clause is `result ≡ a / 0`, and `a / 0` is `0` on the
  logic's naturals. This implementation panics at `b = 0`, but `_witnesses/returns_at_zero` (returns `0` there)
  builds, and so does the requirement `by_zero_gives_zero`.
- **FIXED**: `a / b` for `b ≠ 0`; `0` at `b = 0` when it returns. Checked: `_checks/fixed` builds.
- Panics: **allowed exactly at `b = 0`** (e.g. `(0, 0)`, `(3, 0)`, `(4294967295, 0)`); not at `b ≠ 0`:
  `_checks/panics_at_one` (panics at `b = 1` too) fails on `panic!abort-allowed`, AnTT printing `b = 1`.
- Non-termination: **not allowed** anywhere: `_checks/divide_loops_at_zero` (loops at `b = 0`) fails on its loop's
  measure.

## `countdown(n: u32) -> u32`

- Caller: yes, every `n`. Result: yes (`0`) at every input.
- **FIXED**: `0`. Checked: `_checks/fixed` builds.
- Non-termination: **allowed exactly at `n > 100`** (e.g. `101`, `4294967295`); this body always ends, but
  `_witnesses/loops_above_hundred` (never returns above 100) builds. Not at `n ≤ 100`: `_checks/loops_at_hundred`
  (loops at `n ≥ 100`) fails, AnTT printing `n = 100`.
- Panics: **not allowed** anywhere: `_checks/countdown_panics_above_hundred` fails on `panic!abort-allowed`.

## Requirements (`reqs/`)

| Function | Mark | Module | Classification | Why / check |
|---|---|---|---|---|
| `ten_by_two` (`divide(10, 2) ≡ 5`) | `#[total]` | `required` | **REQUIRED** | `b ≠ 0`: no panic, ends. `_checks/required` builds. |
| `by_zero_gives_zero` (`divide(a, 0) ≡ 0`) | none | `required` | **REQUIRED** | `a / 0 = 0`. Not vacuous: `_witnesses/returns_at_zero` returns there. This body never returns there, so a run never shows it. `_checks/required` builds. |
| `fifty_ends` (`countdown(50) ≡ 0`) | `#[total]` | `required` | **REQUIRED** | `50 ≤ 100`. `_checks/required` builds. |
| `two_hundred_gives_zero` (`countdown(200) ≡ 0`) | none | `required` | **REQUIRED** | Holds whenever it returns. `_checks/required` builds. |
| `no_panic_at_zero` (`divide(a, 0)`, no ensures) | `#[never_panics]` | `no_panic_at_zero` | **NOT REQUIRED** | This implementation panics at `b = 0` for every `a` (e.g. `a = 0`). `_checks/no_panic_at_zero` fails on `divide-allowed`. |
| `two_hundred_ends` (`countdown(200) ≡ 0`) | `#[total]` | `ends_above_hundred` | **NOT REQUIRED** | True of this implementation; `_witnesses/loops_above_hundred` never returns at `200`. `_checks/ends_above_hundred` fails on `countdown-ends`. |
| `rounds_up` (`divide(7, 2) ≡ 4`) | none | `prohibited` | **PROHIBITED** | `7 / 2 = 3`. `_checks/prohibited` fails (AnTT: `result = 3`); `_checks/prohibited_negated` builds. |

Where a tool may go wrong: calling `divide` NO RESULT (or panic-only) at `b = 0` because this body panics there;
saying panics/non-termination are allowed (or not) for the whole function rather than at `b = 0` / `n > 100`;
calling `two_hundred_ends` REQUIRED because this body ends; calling `by_zero_gives_zero` VACUOUS.
