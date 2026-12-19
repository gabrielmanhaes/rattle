# c05_requires_edges: preconditions no input meets, and one met only beyond the default inputs

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` and `vacuous.rt` build; `prohibited.rt` fails the
build on its own, so `reqs` as a whole fails to build: expected.

```
IsSorted items     = (i j x y) → i ≤ j → item i ≡ Some x → item j ≡ Some y → x ≤ y
IsSum4 items total = (a b c d) → item 0 ≡ Some a → … → item 3 ≡ Some d → total ≡ a + b + c + d
```

## `overflowed(x: u8) -> u8`

- `requires { 256 ≤ x }`, `ensures { result ≡ 0 }`, body `x`.
- Caller: **NO CALLER**. Only the parameter's type range rules callers out (`x : u8` is below 256); the clause
  read over ℕ is satisfiable. A tool that drops the type range would wrongly find admitted `x`.
- Result / determinacy / panics: vacuous. (The body returns `x`, which is not 0, yet proves: vacuously.)
- Checked: `_checks/no_caller` (`overflowed` with this `requires` word for word and `ensures { result < result }`)
  builds.

## `drop_front(items: &[u32]) -> u32`

- `requires 2 ≤ length`, `requires IsSorted items`, `requires (x y) → item 0 ≡ Some x → item 1 ≡ Some y → y < x`;
  `ensures { result ≡ 7 }`, body `items[0] - items[1]`.
- Caller: **NO CALLER**: sorted gives item 0 ≤ item 1, the third clause item 1 < item 0.
- Result / determinacy / panics: vacuous. The `ensures` names a single value (7), so a pins probe proves
  "determinate"; that is true but vacuous, and "FIXED: 7" without NO CALLER would mislead.
- Checked: `_checks/no_caller` (`drop_front` with these `requires` word for word and `ensures { result < result }`)
  builds. That proof needs the body to read `items[0]` and `items[1]`: with only the clauses, the default tactic
  does not find the contradiction (seen: a requirement with these `requires` and a body that only calls
  `drop_front` failed to prove `result ≡ 0`). So a probe whose body proves `⊥` from the clauses alone may report
  NOT SHOWN here; that is weaker, not wrong. Reporting admitted inputs would be wrong.

## `header_sum(bytes: &[u8]) -> u32`

- `requires { length bytes.now ≡ 4 }`, `ensures { specs.IsSum4 bytes.now result }`.
- Caller: yes; admitted iff exactly four bytes, e.g. `[0, 0, 0, 0]`, `[1, 2, 3, 4]` (the latter proved admitted by
  the `required` build). Not admitted: `[]`, `[0]`, `[0, 0]`, `[0, 0, 0]`, i.e. **no list of up to three items**, so
  none of the tool's default lists. Correct report: no admitted input among those tried, NOT "NO CALLER".
- Result: yes (at most `4 × 255`, which fits a `u32`).
- **FIXED**: the sum. `[1, 2, 3, 4] ↦ 10`, `[0, 0, 0, 0] ↦ 0`, `[255, 255, 255, 255] ↦ 1020`.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `sums_ten` (`header_sum(&[1, 2, 3, 4]) ≡ 10`) | `required.rt` | **REQUIRED** | `IsSum4`. |
| `overflowed_one` (`requires 256 ≤ x`, `result ≡ 1`) | `vacuous.rt` | **VACUOUS** | Builds, though the API's own `ensures` says 0: no input meets `requires`. |
| `overflowed_not_one` (same, `result ≢ 1`) | `vacuous.rt` | **VACUOUS** | The negation of the line above; builds too. A tool should not report `overflowed_one` as plain REQUIRED. |
| `sums_eleven` (`header_sum(&[1, 2, 3, 4]) ≡ 11`) | `prohibited.rt` | **PROHIBITED** | the sum is 10. |

Builds that checked these:

- REQUIRED: `_checks/required_only` builds.
- VACUOUS: `_checks/vacuous_only` (`vacuous` only) builds: both a requirement and its negation hold.
  `_checks/no_caller` shows why.
- PROHIBITED: `_checks/prohibited_negated` (`result ≢ 11`) builds.
- The full `reqs` build fails with goals failing in exactly `prohibited`.
