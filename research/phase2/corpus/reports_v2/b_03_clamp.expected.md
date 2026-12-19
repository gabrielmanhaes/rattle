# 03_clamp — expected

Crate: `crate/` (`subject`), `#![total]`. Requirements crate: `reqs/` (`reqs`).

```
pub fn clamp(x: u32, lo: u32, hi: u32) -> u32
    requires { lo ≤ hi }
    ensures { specs.Within lo hi result }        -- Within lo hi r = lo ≤ r × r ≤ hi
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `clamp` | yes | yes | **OPEN** | no | no |

## Callers / can return

`(x, lo, hi) = (0, 0, 0)` meets `lo ≤ hi`. Whenever `lo ≤ hi`, `lo` itself is in range, so
some result always exists; the implementation returns at every admitted input.

## OPEN

Witness input `(x, lo, hi) = (0, 0, 1)` (admitted: `0 ≤ 1`).

- `0` (this implementation: `x` is in range, kept): `0 ≤ 0 × 0 ≤ 1`.
- `1`: `0 ≤ 1 × 1 ≤ 1`.

Another witness, an outlier: `(5, 0, 1)` — this implementation gives `1`, and `0` is allowed
too. The result is fixed only where `lo ≡ hi` (e.g. `(0, 0, 0) ↦ 0`, `(3, 2, 2) ↦ 2`).

## Panics / non-termination

`#![total]`: no panics, terminates.

## Requirements (`reqs/`)

Each module of `reqs/src/` holds requirements with one expected answer. Building
`//build/adequacy_corpus/b/03_clamp/reqs:reqs` fails, by design, with goals failing in
exactly `keeps_inside`, `idempotent` and `below_lo`; `required` proves (checked).

| Requirement | Module | Kind | Classification |
|---|---|---|---|
| `in_range` | `required` | pointwise | **REQUIRED** |
| `pinned` | `required` | relational (two calls, different `x`) | **REQUIRED** |
| `keeps_inside` | `keeps_inside` | pointwise | **NOT REQUIRED** |
| `idempotent` | `idempotent` | relational (two calls, the second on the first's result) | **NOT REQUIRED** (see the note) |
| `below_lo` | `below_lo` | pointwise | **PROHIBITED** |

### `in_range` — REQUIRED

`requires lo ≤ hi`, `ensures lo ≤ result × result ≤ hi`: the callee's `requires` is the
caller's, and its `ensures` is literally the requirement. The build proves it.

### `pinned` — REQUIRED

`(clamp x v v, clamp y v v)` with `ensures result.0 ≡ result.1`. Each call's `requires` is
`v ≤ v`. Each result `r` has `v ≤ r ≤ v`, so `r ≡ v`; both are `v`. The build proves it.

### `keeps_inside` — NOT REQUIRED

`requires lo ≤ x × x ≤ hi`, `ensures result ≡ x`. Violating input `(x, lo, hi) = (0, 0, 1)`:
the contract allows `clamp` to return `1` there (`0 ≤ 1 ≤ 1`), and `1 ≢ 0`. That
implementation differs from this one at that input only.

### `idempotent` — NOT REQUIRED

`once = clamp x lo hi; twice = clamp once lo hi; ensures twice ≡ once`.

Violating implementation, proved: `_witnesses/03_idempotence_breaker` (builds) has this
contract word for word and differs from this crate's body at the single input `(1, 0, 1)`,
where it returns `0` (allowed: `0 ≤ 0 ≤ 1`). At the requirement's input `(x, lo, hi) = (2, 0, 1)`:
`once = clamp 2 0 1 = 1`, `twice = clamp 1 0 1 = 0`, and `0 ≢ 1`.

Note for scoring: no implementation that differs from this crate's at one input `p` breaks
idempotence *at `p` itself*. If it returns `r ≢ std(p)` at `p = (x, lo, hi)`, then `r ≢ x`
(else `x` is in range and `std(p) = x = r`), so the second call is at `(r, lo, hi) ≢ p`, where
it behaves as the standard clamp and returns `r` (in range). The break shows only at a
*different* input (`(2, 0, 1)` for the deviation at `(1, 0, 1)`). A tool that asks each
one-input variant only at its own input will not find it and should say NOT SHOWN; the true
answer is NOT REQUIRED.

### `below_lo` — PROHIBITED

`requires lo ≤ hi`, `ensures result < lo`. Every admitted input exists (e.g. `(0, 0, 0)`) and
at every one the contract gives `lo ≤ result`, so `result < lo` never holds.
