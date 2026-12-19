# a12_requirements: requirements implied, not implied, prohibited

Crate `#![total]`. Requirements crate in `reqs/`. Only `required.rt` builds. Each other module fails the build on
its own, so `reqs` as a whole fails to build: expected. (Checked by building each module alone.)

## `shrink(x: u8) -> u8`

- Caller: yes, every `x`. Result: yes (`0` always works).
- **OPEN** for `x ≥ 2`; fixed (`0`) for `x ∈ {0, 1}`.
  - Input `x = 2` (also `3`, `4`, `255`).
  - Output `1` (this implementation, `x / 2`): `1 ≤ 2/2 = 1`.
  - Output `0`: `0 ≤ 1`. Both satisfy `result ≤ x / 2`.
  - Checked: the crate with body `0` builds.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `shrinks` (`requires 1 ≤ x`, `result < x`) | `required.rt` | **REQUIRED** | `result ≤ x/2 < x` for `x ≥ 1`. Builds. |
| `shrinks_one_to_zero` (`shrink(1) ≡ 0`) | `required.rt` | **REQUIRED** | `result ≤ 1/2 = 0`. Builds. |
| `shrinks_four_to_zero` (`shrink(4) ≡ 0`) | `not_required.rt` | **NOT REQUIRED** | Permitted output `2` (this implementation's, `≤ 4/2`) or `1`. `0` is also permitted, so not prohibited. |
| `shrinks_four_to_two` (`shrink(4) ≡ 2`) | `not_required_but_true_here.rt` | **NOT REQUIRED** | True of this implementation, but the verified body `0` returns `0 ≠ 2` at `4`. A tool might say "NOT SHOWN: it tells apart two verified implementations". That is weaker but consistent; NOT REQUIRED is the truth. |
| `shrinks_four_to_three` (`shrink(4) ≡ 3`) | `prohibited.rt` | **PROHIBITED** | `result ≤ 2 < 3`. Checked: `result ≢ 3` builds. |

Note: the requirements are at `x = 4`, outside the tool's default inputs (0–3 and 255). They name their input
themselves, so the tool needs no `--inputs` for them.
