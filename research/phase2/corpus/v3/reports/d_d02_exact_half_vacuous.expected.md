# d02_exact_half_vacuous: no result at some inputs, no caller at all, and vacuous requirements

No crate default mark: `exact_half` is `#[partial]`, `offset_in` is `#[total]`. Requirements crate in `reqs/`;
`reqs:reqs` fails to build by design, with goals failing in exactly `prohibited`. The three vacuous modules build.

```
#[partial]
pub fn exact_half(x: u32) -> u32
    ensures { result + result ≡ x }

#[total]
pub fn offset_in(x: u32, lo: u32, hi: u32) -> u32
    requires nonempty { specs.Below hi lo }          -- specs: Below a b = a < b, so this is hi < lo
    requires inside { (lo ≤ x) × (x < hi) }
    ensures { result + lo ≡ x }
```

## `exact_half(x: u32) -> u32`

- Caller: yes, every `x`. Not admitted: none.
- Result: only at even `x`. **NO RESULT at odd `x`** (e.g. `1`, `3`, `4294967295`): `result + result` is even. There an
  implementation must not return: it panics or never returns, both allowed by `#[partial]`.
  - This implementation loops at odd `x`; `_witnesses/panics_on_odd` (same contracts, `panic!` at odd `x`) builds.
  - That no call at `3` returns: `_checks/odd_input` (`≡ 1`) and `_checks/odd_input_negated` (`≢ 1`) both build.
- **FIXED** where it returns: `x / 2` (e.g. `0 ↦ 0`, `2 ↦ 1`). Checked: `_checks/fixed` (two calls agree) builds.
- Panics / non-termination: **allowed at every input** (`#[partial]`), even ones, too; required (one or the other)
  at odd ones.

## `offset_in(x: u32, lo: u32, hi: u32) -> u32`

- Caller: **NO CALLER**. `Below hi lo` unfolds to `hi < lo` (the arguments are swapped: the doc means "not empty",
  `lo < hi`), and `inside` gives `lo ≤ x < hi`, so `lo < hi < lo`. Not admitted: everything, e.g. `(0, 0, 1)`
  (`1 < 0` fails), `(1, 2, 0)` (`2 ≤ 1` fails).
  - Checked: `_checks/no_caller_false` (that `requires`, unfolded, proves `x < x`) builds.
- Result, fixedness, panics, non-termination: vacuous.

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `half_of_ten` (`exact_half(10) ≡ 5`) | `required` | **REQUIRED** | `r + r = 10`. `_checks/required` builds. |
| `rounds_down` (`exact_half(x) ≡ x / 2`) | `required` | **REQUIRED** | Not vacuous: calls at even `x` return. `_checks/required` builds. |
| `half_of_three` (`exact_half(3) ≡ 1`) | `odd_input` | **VACUOUS** | No implementation returns at `3`. Its build passes (`_checks/odd_input`), and so does its negation `≢ 1` (`_checks/odd_input_negated`): it is neither REQUIRED in any useful sense nor PROHIBITED. |
| `offset_below_end` (`requires hi < lo × lo ≤ x × x < hi`, `result < hi`) | `no_caller` | **VACUOUS** | `offset_in` has no caller; the requirement's own `requires` is unsatisfiable. `_checks/no_caller` builds. |
| `half_of_negative` (`requires x < 0`, `result ≡ 7`) | `impossible_requires` | **VACUOUS** | No `u32` is `< 0`. `_checks/impossible_requires` builds. |
| `half_of_four_is_three` (`exact_half(4) ≡ 3`) | `prohibited` | **PROHIBITED** | `3 + 3 ≢ 4`. `_checks/prohibited` fails (AnTT: `result = 2`); `_checks/prohibited_negated` builds. |

Where a tool may go wrong: reporting `half_of_three` REQUIRED (its build passes) or PROHIBITED (its negation's does),
or the other two vacuous modules REQUIRED; reporting `exact_half` NO RESULT for the whole function, or panics as not
allowed at even inputs because this body never panics; missing that `offset_in`'s contradiction is hidden in a
specs/ definition.
