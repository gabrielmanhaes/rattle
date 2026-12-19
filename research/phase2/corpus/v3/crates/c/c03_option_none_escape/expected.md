# c03_option_none_escape: an `Option` result whose `None` is always allowed; an `Option` parameter

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `finds_second.rt`, `none_means_all_zero.rt`
and `prohibited.rt` each fail the build on their own, so `reqs` as a whole fails to build: expected.

```
pub fn find_nonzero(items: &[u32]) -> Option<usize>
    ensures hit   { (i : ℕ) → result ≡ Some i → (i < length items.now) × (item_at items.now i ≢ Some 0) }
    ensures first { (i j : ℕ) → result ≡ Some i → j < i → item_at items.now j ≡ Some 0 }
    -- missing: result ≡ None → every item is 0

pub fn or_default(x: Option<u32>, fallback: u32) -> u32
    ensures some { (v : ℕ) → x ≡ Some v → result ≡ v }
    ensures none { x ≡ None → result ≡ fallback }
```

## `find_nonzero(items: &[u32]) -> Option<usize>`

- Caller: yes, every input (no `requires`). Result: yes (`None` always meets both clauses).
- **OPEN** wherever some item isn't 0: the only `Some` allowed is the first nonzero position, but `None` is also
  allowed, since neither clause says anything when `result ≡ None`.
  - Input `items = [1]` (also `[0, 1]`, `[1, 1]`, `[2, 0, 1]`).
  - Output `Some 0` (this implementation): `0 < 1`, item 0 is `Some 1 ≢ Some 0`; no `j < 0`.
  - Output `None`: both clauses are about `Some`, so vacuous.
  - Checked: `_witnesses/always_none` (both contracts word for word; `find_nonzero` always returns `None`) builds.
- **FIXED** (to `None`) where every item is 0: `[] ↦ None`, `[0] ↦ None`, `[0, 0] ↦ None` (`Some i` needs a
  nonzero item at `i`).
- At `[1, 1]` exactly two results are allowed: `Some 0` and `None` (`Some 1` breaks `first` at `j = 0`).
- Panics / non-termination: not allowed.

## `or_default(x: Option<u32>, fallback: u32) -> u32`

- Caller: yes, every input. Result: yes.
- **FIXED**: `Some v ↦ v`, `None ↦ fallback`. E.g. `(Some 3, 9) ↦ 3`, `(None, 9) ↦ 9`, `(Some 0, 1) ↦ 0`.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `hit_is_nonzero` (`Some i` → item `i` isn't 0) | `required.rt` | **REQUIRED** | `hit`. |
| `none_among_zeros` (`find_nonzero(&[0, 0]) ≡ None`) | `required.rt` | **REQUIRED** | `Some i` would need `i < 2` and item `i ≢ Some 0`. |
| `keeps_value` (`or_default(Some(3), 9) ≡ 3`) | `required.rt` | **REQUIRED** | `some` at `v = 3`. |
| `finds_second` (`find_nonzero(&[0, 1]) ≡ Some 1`) | `finds_second.rt` | **NOT REQUIRED** | True of this body; the witness returns `None` there. Unquantified, so a proved break (`None ≢ Some 1`) is in reach. |
| `none_means_all_zero` (`None` → every item is 0) | `none_means_all_zero.rt` | **NOT REQUIRED** | True of this body; the witness returns `None` at `[1]`, whose item 0 is 1. Quantified: a tool may stop at "NOT SHOWN: tells apart". |
| `finds_zero` (`find_nonzero(&[0, 1]) ≡ Some 0`) | `prohibited.rt` | **PROHIBITED** | `hit` would need item 0 `≢ Some 0`. |

Builds that checked these:

- REQUIRED: `_checks/required_only` builds.
- NOT REQUIRED (both): `_witnesses/always_none` builds.
- PROHIBITED: `_checks/prohibited_negated` (`result ≢ Some 0`) builds.
- The full `reqs` build fails with goals failing in exactly `finds_second`, `none_means_all_zero` and `prohibited`.
