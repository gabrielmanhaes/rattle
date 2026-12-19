# 12_percent_reqs — expected

Crate: `crate/` (`subject`), `#![total]`. Requirements crate: `reqs/` (`reqs`).

```
pub fn sanitize_percent(p: u8) -> u8
    ensures valid { result ≤ 100 }
    ensures keeps { p ≤ 100 → result ≡ p }
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `sanitize_percent` | yes (no `requires`) | yes | **OPEN** | no | no |

## OPEN

Witness input `p = 255` (the tool's "largest" input; any `p` from 101 to 255 works).

- `100` (this implementation saturates): `100 ≤ 100`; `keeps` is vacuous since `255 ≤ 100` is false.
- `0`: `0 ≤ 100`; `keeps` vacuous.

Fixed for `p ≤ 100` (`↦ p`), e.g. at the inputs 0, 1, 2, 3.

## Panics / non-termination

`#![total]`: no panics, terminates.

## Requirements (`reqs/`)

Each module of `reqs/src/` holds requirements with one expected answer. Building
`//build/adequacy_corpus/b/12_percent_reqs/reqs:reqs` fails, by design, with goals failing in
exactly `saturates`, `repeatable` and `above_hundred`; `required` proves (checked).

| Requirement | Module | Kind | Classification |
|---|---|---|---|
| `valid` | `required` | pointwise | **REQUIRED** |
| `idempotent` | `required` | relational (two calls, the second on the first's result) | **REQUIRED** |
| `saturates` | `saturates` | pointwise | **NOT REQUIRED** |
| `repeatable` | `repeatable` | relational (two calls, same argument) | **NOT REQUIRED** (see the note) |
| `above_hundred` | `above_hundred` | pointwise | **PROHIBITED** |

### `valid` — REQUIRED

`ensures result ≤ 100` is the callee's `valid`. The build proves it.

### `idempotent` — REQUIRED

`once = sanitize_percent p; twice = sanitize_percent once; ensures twice ≡ once`.
`valid` gives `once ≤ 100`, so `keeps` for the second call gives `twice ≡ once`. The build
proves it. (Contrast with `03_clamp`, where the contract has no `keeps` and idempotence is
not required.)

### `saturates` — NOT REQUIRED

`requires 100 < p`, `ensures result ≡ 100`. Violating input `p = 255` (admitted: `100 < 255`):
the contract allows `0` there (see OPEN), and `0 ≢ 100`. An implementation that differs from
this one only at `p = 255` (returning 0) verifies and breaks it at that input.

### `repeatable` — NOT REQUIRED

`(sanitize_percent p, sanitize_percent p)`, `ensures result.0 ≡ result.1`. The contract says
nothing that ties two calls together where it leaves the result open, and a function may keep
state in a static. Proved violating implementation: `_witnesses/12_stateful` (builds, with
`const_eval = True`) has this contract word for word and alternates between `100` and `0` for
invalid input through an `AtomicBool`; from its initial state the two calls at `p = 255` return
`(100, 0)`.

Note for scoring: every stateless implementation satisfies it, so a tool whose alternative
implementations are pure functions of the arguments cannot show a violation; NOT SHOWN is the
expected tool answer then, the true answer is NOT REQUIRED. For `p ≤ 100` both calls return `p`,
so it holds at the inputs 0..3. [UNCERTAIN only about the tool's convention: if the scorer's
notion of implementation excludes statics, the answer would be NOT SHOWN rather than NOT REQUIRED;
the build's failure shows either way that the contract does not imply it.]

### `above_hundred` — PROHIBITED

`ensures 100 < result`. At every input (all admitted) the contract gives `result ≤ 100`, so
`100 < result` never holds.
