# d01_checked_add_edge: an `Option` result, off by one at the edge

Crate `#![total]`. Requirements crate in `reqs/`; `reqs:reqs` fails to build by design, with goals failing in exactly
`some_when_fits` and `wraps`.

```
pub fn checked_add(a: u8, b: u8) -> Option<u8>
    ensures sum { (s : ℕ) → result ≡ Some s → s ≡ a + b }
    ensures fits { a + b < 255 → result ≢ None }
```

The doc says "`None` when it doesn't fit"; `fits` says `<` where `≤` was meant, so a sum of exactly 255 may be dropped.

## `checked_add(a: u8, b: u8) -> Option<u8>`

- Caller: yes, every `(a, b)` (no `requires`). Not admitted: none.
- Result: yes at every input (`Some (a + b)` when it fits, `None` otherwise).
- **OPEN** exactly where `a + b = 255`.
  - Input `(255, 0)` (also `(0, 255)`, both in the tool's default grid; also `(254, 1)`, `(128, 127)`, …).
  - Output `Some 255` (this implementation): `sum` gives `255 ≡ 255 + 0`; `fits` is vacuous since `255 < 255` is false.
  - Output `None`: `sum` is vacuous; `fits` is vacuous.
  - Checked: `_witnesses/none_at_255` (same contract, body returns `None` unless `a + b < 255`) builds.
- FIXED everywhere else:
  - `a + b < 255` (e.g. `(0, 0)`, `(1, 2)`, `(3, 3)`): `fits` rules out `None`, `sum` forces `Some (a + b)`.
  - `a + b > 255` (e.g. `(255, 1)`, `(255, 255)`, `(3, 255)`): `Some s` would need `s = a + b > 255`, but the payload
    is a `u8` (`< 256`; the build gives this as the call's `range-variants` fact), so the result is `None`.
- Panics / non-termination: not allowed (`#![total]`).

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `two_and_three` (`checked_add(2, 3) ≡ Some 5`) | `required` | **REQUIRED** | `fits` + `sum`. `_checks/required` builds. |
| `none_on_overflow` (`255 < a + b → result ≡ None`) | `required` | **REQUIRED** | Needs the `u8` range of the payload, not stated in any clause. `_checks/required` builds. |
| `some_when_fits` (`a + b ≤ 255 → result ≡ Some (a + b)`) | `some_when_fits` | **NOT REQUIRED** | True of this implementation; `_witnesses/none_at_255` returns `None` at `(255, 0)`, which is admitted (`255 ≤ 255`). `_checks/some_when_fits` fails, AnTT printing exactly `a = 255, b = 0, result = none`. |
| `wraps` (`checked_add(255, 1) ≡ Some 0`) | `wraps` | **PROHIBITED** | `sum` would need `0 ≡ 256`. `_checks/wraps` fails; `_checks/wraps_negated` (`result ≢ Some 0`) builds. |

Where a tool may go wrong: the open point is one diagonal of the input space (only `(255, 0)` and `(0, 255)` are among
default inputs); a tool that only tries changing `Some` to `None` at small inputs sees FIXED. `none_on_overflow` is
REQUIRED only through the result type's range.
