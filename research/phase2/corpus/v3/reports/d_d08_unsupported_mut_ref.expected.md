# d08_unsupported_mut_ref: a `&mut u32` wrapper beside supported functions

Crate `#![total]`. `lower` takes a `&mut u32`, which is not among the supported types (`&mut` slices of integers
are); it is a wrapper whose body calls `step_down`. `or_zero` takes an `Option<u32>`. Requirements crate in `reqs/`,
with a module `accepted` naming `step_down`; `reqs:reqs` fails to build by design, with goals failing in exactly
`lower_by_one`, `none_gives_zero` and `prohibited`.

```
pub fn step_down(x: u32) -> u32       requires { 0 < x }        ensures { result < x }
pub fn lower(count: &mut u32)         requires { 0 < count.old } ensures { count.new < count.old }
pub fn or_zero(count: Option<u32>) -> u32   ensures { (v : ℕ) → count ≡ Some v → result ≡ v }
```

## `step_down(x: u32) -> u32`

- Caller: yes; admitted iff `x ≥ 1` (e.g. `1`). Not admitted: `0`.
- Result: yes.
- **OPEN** for `x ≥ 2`.
  - Input `2` (also `3`, `4294967295`).
  - Output `1` (this implementation, `x - 1`): `1 < 2`.
  - Output `0`: `0 < 2`.
  - Checked: `_witnesses/to_zero_and_one` (same contracts; `step_down` returns `0`) builds.
- FIXED (`0`) at `x = 1`.
- Panics / non-termination: not allowed.
- Its freedom is **accepted** (`reqs/src/lib.rt`, module `accepted`).

## `lower(count: &mut u32)`

- **Unsupported parameter type** (`&mut u32`): the expected tool answer is "not tried / unsupported" for runs and
  alternatives; questions that need no run (caller, result, determinacy) still apply. The truth:
- Caller: yes; admitted iff `count.old ≥ 1`. Not admitted: `0`.
- Result: yes.
- **OPEN** for `count.old ≥ 2`: input `2`, `count.new = 1` (this implementation, through `step_down`) or `0` (both
  `< 2`). Checked: `_witnesses/to_zero_and_one` (`*count = 0`) builds. FIXED (`0`) at `1`.
- Panics / non-termination: not allowed.

## `or_zero(count: Option<u32>) -> u32`

- Caller: yes, every input. Result: yes.
- **OPEN** at `None` (the clause speaks only of `Some`).
  - Output `0` (this implementation) or `1` (or any `u32`): the clause is vacuous at `None`.
  - Checked: `_witnesses/to_zero_and_one` (`None ↦ 1`) builds.
- FIXED at `Some v` (`v`).
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `step_one_to_zero` (`step_down(1) ≡ 0`) | `required` | **REQUIRED** | `_checks/required` builds. |
| `lower_one_to_zero` (`count.old ≡ 1 → count.new ≡ 0`) | `required` | **REQUIRED** | `_checks/required` builds. |
| `or_zero_five` (`or_zero(Some 5) ≡ 5`) | `required` | **REQUIRED** | `_checks/required` builds. |
| `lower_by_one` (`count.new + 1 ≡ count.old`) | `lower_by_one` | **NOT REQUIRED** | True of this implementation; `_witnesses/to_zero_and_one` lowers `2` to `0`. A tool that can't build alternatives for `&mut u32` should say NOT SHOWN. `_checks/lower_by_one` fails (AnTT: `old = 2, new = 0`). |
| `none_gives_zero` (`or_zero(None) ≡ 0`) | `none_gives_zero` | **NOT REQUIRED** | True of this implementation; `_witnesses/to_zero_and_one` returns `1`. `_checks/none_gives_zero` fails. |
| `lower_keeps` (`count.new ≡ count.old`) | `prohibited` | **PROHIBITED** | `count.new < count.old`. `_checks/prohibited` fails; `_checks/prohibited_negated` builds. |
| `accepted::step_down` | `accepted` | (acceptance, not a requirement) | Any result `step_down`'s contract allows is fine. |

Where a tool may go wrong: reporting `lower` FIXED or "no other implementation found" instead of not tried; reporting
`lower_by_one` NOT REQUIRED with an alternative it could not have built, or REQUIRED.
