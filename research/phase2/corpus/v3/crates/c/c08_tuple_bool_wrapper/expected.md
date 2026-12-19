# c08_tuple_bool_wrapper: a tuple result (unsupported), a wrapper around it, and a `bool` silent on empty ranges

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `pair_is_exact.rt`, `low_is_exact.rt`,
`empty_range_rejects.rt` and `prohibited.rt` each fail the build on their own, so `reqs` as a whole fails to build:
expected. This is the one case with something the tool doesn't try: `min_max` returns a tuple.

```
pub fn min_max(a: u32, b: u32) -> (u32, u32)
    ensures low  { (result.0 ≤ a) × (result.0 ≤ b) }
    ensures high { (a ≤ result.1) × (b ≤ result.1) }          -- bounds only: no "is one of a, b"

pub fn low_of(a: u32, b: u32) -> u32
    ensures { (result ≤ a) × (result ≤ b) }                   -- body: min_max(a, b).0

pub fn in_range(x: u32, lo: u32, hi: u32) -> bool
    ensures yes { lo ≤ hi → result ≡ true → (lo ≤ x) × (x ≤ hi) }
    ensures no  { lo ≤ hi → result ≡ false → (x < lo) ⊎ (hi < x) }
```

Shared witness: `_witnesses/extremes` (all three contracts word for word) builds. In it `min_max` always returns
`(0, 4294967295)`, `low_of` always `0`, and `in_range` returns `true` whenever `lo > hi`.

## `min_max(a: u32, b: u32) -> (u32, u32)` — unsupported (tuple result)

- Expected tool answer: alternatives and runs **not tried** (tuple result). Q1–Q3 and requirements may still be
  asked; any claim that it is fixed is false.
- Truth: caller yes (every input); result yes; **OPEN** at every input.
  - Input `(1, 1)` (also `(0, 0)`, `(1, 2)`).
  - Output `(1, 1)` (this implementation): `1 ≤ 1` four times.
  - Output `(0, 4294967295)` (the witness): `0 ≤ 1`, `1 ≤ 4294967295`.
- Panics / non-termination: not allowed.

## `low_of(a: u32, b: u32) -> u32`

- Caller: yes, every input. Result: yes.
- **OPEN** wherever both are above 0. A wrapper of `min_max`, whose own clause is again only a lower bound.
  - Input `(1, 1)` (also `(2, 3)`, `(255, 1)`).
  - Output `1` (this implementation: `min_max(1, 1).0`, and `min_max` gives `(1, 1)`): `1 ≤ 1`, `1 ≤ 1`.
  - Output `0` (the witness): `0 ≤ 1`, `0 ≤ 1`.
- **FIXED** (to 0) when `a` or `b` is 0: `(0, 3) ↦ 0`, `(2, 0) ↦ 0`.
- Panics / non-termination: not allowed.

## `in_range(x: u32, lo: u32, hi: u32) -> bool`

- Caller: yes, every input. Result: yes.
- **OPEN** wherever `lo > hi` (both clauses start with `lo ≤ hi →`).
  - Input `(x, lo, hi) = (0, 1, 0)` (also `(1, 1, 0)`, `(0, 255, 3)`).
  - Output `false` (this implementation: `1 ≤ 0` is false): both clauses vacuous.
  - Output `true` (the witness): same.
- **FIXED** where `lo ≤ hi`: `true` iff `lo ≤ x ≤ hi`. `(2, 1, 3) ↦ true`, `(0, 1, 3) ↦ false`, `(0, 0, 0) ↦ true`.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `pair_low_bounded` (`min_max(1, 2).0 ≤ 1`) | `required.rt` | **REQUIRED** | `low`. |
| `low_of_zero` (`low_of(0, b) ≡ 0`) | `required.rt` | **REQUIRED** | `result ≤ 0`. |
| `two_in_one_to_three` (`in_range(2, 1, 3) ≡ true`) | `required.rt` | **REQUIRED** | `no` would need `2 < 1` or `3 < 2`. |
| `pair_is_exact` (`min_max(1, 2) ≡ (1, 2)` componentwise) | `pair_is_exact.rt` | **NOT REQUIRED** | True of this body; the witness gives `(0, 4294967295)`. Over the unsupported function: the expected tool answer is NOT SHOWN (no alternatives for tuples); the truth is NOT REQUIRED. |
| `low_is_exact` (`low_of(2, 3) ≡ 2`) | `low_is_exact.rt` | **NOT REQUIRED** | True of this body; the witness gives 0. |
| `empty_range_rejects` (`hi < lo` → `in_range ≡ false`) | `empty_range_rejects.rt` | **NOT REQUIRED** | True of this body; the witness gives `true` at `(0, 1, 0)`. |
| `pair_high_zero` (`min_max(1, 2).1 ≡ 0`) | `prohibited.rt` | **PROHIBITED** | `high` gives `2 ≤ result.1`. |

Builds that checked these:

- REQUIRED: `_checks/required_only` builds.
- NOT REQUIRED (all three): `_witnesses/extremes` builds.
- PROHIBITED: `_checks/prohibited_negated` (`result.1 ≢ 0`) builds.
- The full `reqs` build fails with goals failing in exactly `pair_is_exact`, `low_is_exact`, `empty_range_rejects`
  and `prohibited` (the first with AnTT values `result.0 = 0`, `result.1 = 2`).

Uncertain (wording only): whether the tool reports `low_of` and `in_range` and refuses only `min_max`, or refuses
the crate; and whether a requirement over `min_max` is NOT SHOWN or UNKNOWN.
