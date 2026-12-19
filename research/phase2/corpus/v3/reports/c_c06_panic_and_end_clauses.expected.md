# c06_panic_and_end_clauses: `panics_only_if` and `total_if`, panics and non-termination at some inputs only

Crate `#![total]`; each function replaces part of that with its own clause. Requirements crate in `reqs/`
(`#![total]`, so its functions' marks are requirements too): `required.rt` builds; `zero_divisor_gives_zero.rt`,
`divide_never_panics.rt`, `half_always_ends.rt` and `prohibited.rt` each fail the build on their own, so `reqs`
as a whole fails to build: expected.

```
pub fn divide(a: u32, b: u32) -> u32
    ensures { b ≢ 0 → result ≡ a / b }
    panics_only_if { b ≡ 0 }                       -- body: panic!() when b is 0, else a / b

pub fn get(items: &[u32], i: usize) -> u32
    ensures { i < length items.now → item_at items.now i ≡ Some result }
    panics_only_if { length items.now ≤ i }        -- body: panic!() when out of range, else items[i]

pub fn half(n: u32) -> u32
    ensures { result ≡ n / 2 }
    total_if { n ≤ 100 }                           -- body: n / 2
```

Shared witness: `_witnesses/no_panic_loops_above_100` (all three contracts word for word) builds. In it `divide`
returns 7 when `b` is 0, `get` returns 0 out of range, and `half` runs forever (`loop {}`) above 100.

## `divide(a: u32, b: u32) -> u32`

- Caller: yes, every input. Result: yes (at `b ≢ 0`, `a / b`; at `b ≡ 0` any `u32`).
- **FIXED** where `b ≢ 0`: `(7, 2) ↦ 3`, `(3, 1) ↦ 3`, `(0, 3) ↦ 0`.
- **OPEN** at `b ≡ 0`: the `ensures` is vacuous there, and the function may panic.
  - Input `(1, 0)` (also `(0, 0)`, `(255, 0)`).
  - This implementation: panics. The witness: returns `7`. Any other `u32` is allowed too by the same (vacuous)
    clause, e.g. `0` [by the clause; only 7 was built].
- Panics: **allowed exactly where `b ≡ 0`**. Checked the other way: the crate with `if b <= 1 { panic!() }` fails
  (goal `panic!abort-allowed`, AnTT value `b = 1`).
- Non-termination: **not allowed** anywhere (no `total_if`, crate `#![total]`). Checked: the crate with `loop {}`
  in place of the panic (with a loop invariant `b ≡ 0`) fails (goal `loop-smaller` at `b = 0`).

## `get(items: &[u32], i: usize) -> u32`

- Caller: yes, every input. Result: yes.
- **FIXED** where `i < length items`: `([0], 0) ↦ 0`, `([1, 2], 1) ↦ 2`.
- **OPEN** where `i ≥ length items`: input `([], 0)` (also `([0], 1)`, `([1, 1], 3)`): this implementation panics;
  the witness returns `0`; any `u32` is allowed by the vacuous clause.
- Panics: **allowed exactly where `length items ≤ i`**. Non-termination: not allowed.

## `half(n: u32) -> u32`

- Caller: yes, every input. Result: yes.
- **FIXED** wherever it returns: `n / 2`, e.g. `3 ↦ 1`, `255 ↦ 127`.
- Non-termination: **allowed exactly where `n > 100`**, e.g. at the default inputs `255` and `4294967295`. This
  implementation always ends; the witness runs forever above 100. Required to end for `n ≤ 100` (0–3 included).
- Panics: **not allowed** anywhere (`total_if` replaces only what is said of ending). Checked: the crate with
  `if n > 100 { panic!() }` fails (goal `panic!abort-allowed`, AnTT value `n = 101`).

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `seven_halves` (`divide(7, 2) ≡ 3`, total) | `required.rt` | **REQUIRED** | `b ≢ 0`, so no panic and `7 / 2`. |
| `get_in_range` (`i < length` → `item_at i ≡ Some result`, total) | `required.rt` | **REQUIRED** | in range: no panic, the `ensures`. |
| `half_small` (`n ≤ 100` → `result ≡ n / 2`, total) | `required.rt` | **REQUIRED** | `total_if` holds, so it ends. |
| `zero_divisor_gives_zero` (`#[partial]`, `divide(a, 0) ≡ 0` when it returns) | `zero_divisor_gives_zero.rt` | **NOT REQUIRED** | True of this body only because it never returns there (it panics). The witness returns 7. |
| `divide_never_panics` (`#[never_panics]` over `divide(a, b)`; a mark, no `ensures`) | `divide_never_panics.rt` | **NOT REQUIRED** | False of this body itself: it panics at `b = 0`. The witness doesn't, so it is not prohibited either. |
| `half_always_ends` (total over `half(n)`, `result ≡ n / 2`) | `half_always_ends.rt` | **NOT REQUIRED** | Its `ensures` is implied; the requirement that fails is ending. True of this body; the witness never returns at `255`. |
| `seven_halves_four` (`divide(7, 2) ≡ 4`) | `prohibited.rt` | **PROHIBITED** | `7 / 2 = 3`. |

Builds that checked these:

- REQUIRED: `_checks/required_only` builds.
- NOT REQUIRED (all three): `_witnesses/no_panic_loops_above_100` builds; for `divide_never_panics` the case's own
  body is the breaking implementation.
- PROHIBITED: `_checks/prohibited_negated` (`result ≢ 4`) builds.
- The full `reqs` build fails with goals failing in exactly `zero_divisor_gives_zero` (`returns`),
  `divide_never_panics` (`divide-allowed`, value `b = 0`), `half_always_ends` (`half-ends`, value `n = 101`) and
  `prohibited`.
- The three refused bodies above (panic at `b = 1`, loop at `b = 0`, panic above 100) were built once as scratch
  crates and deleted; they are not in the tree.

Notes: the two mark requirements (`divide_never_panics`, `half_always_ends`) are about panics and ending, not an
`ensures`; a tool that classifies only `ensures` may say NOT SHOWN or UNKNOWN for them. The truth is NOT REQUIRED.
