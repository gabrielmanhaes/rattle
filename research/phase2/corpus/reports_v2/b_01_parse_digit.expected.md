# 01_parse_digit — expected

Crate: `crate/` (`subject`). No requirements crate. No crate default and no mark on the
function, so its contract allows panics and non-termination everywhere.

```
pub fn parse_digit(c: u8) -> Option<u8>
    ensures { specs.IsDigit c → result ≡ Some (c - 48) }      -- IsDigit c = 48 ≤ c × c ≤ 57
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `parse_digit` | yes (no `requires`) | yes | **OPEN** | yes | yes |

## Callers / can return

No `requires`, so every `c : u8` is admitted. The implementation returns at every input
(`None` at `c = 0`, which satisfies the `ensures` vacuously), so the contract can be met.

## OPEN

Witness input `c = 0` (also any of 1, 2, 3, 255 — the tool's simplest inputs are all
non-digits).

- `None` (this implementation): `IsDigit 0` needs `48 ≤ 0`, false, so the implication holds
  vacuously.
- `Some 0` (or `Some 7`, `Some 255`, any `Option<u8>`): same reason; the `ensures` says nothing
  when `c` is not a digit.

Both are allowed; the function body `if c == 0 { Some(0) } else { <this body> }` is another
verified implementation that differs only at `c = 0`.

Where the result IS fixed: at a digit, e.g. `c = 48`, the `ensures` forces `Some 0`
(and `c = 57` forces `Some 9`) whenever the function returns. Since panics and
non-termination are allowed, another implementation may also panic or loop there.

## Panics / non-termination

No `#[total]`, `#[never_panics]` and no crate default (`#![total]`/`#![never_panics]`), so the
contract is the default one: "may panic or never return". Both allowed at every input.
