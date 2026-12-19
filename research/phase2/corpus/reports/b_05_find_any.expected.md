# 05_find_any — expected

Crate: `crate/` (`subject`), `#![never_panics]` (no `#![total]`), x86_64. No requirements crate.

```
pub fn find_any(items: &[u32], key: u32) -> Option<usize>
    ensures hit  { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }
    ensures miss { result ≡ None → ¬ specs.Has items.now key }
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `find_any` | yes (no `requires`) | yes | **OPEN** | no | **yes** |

## OPEN

Witness input `items = [0, 0]`, `key = 0`.

- `Some 1` (this implementation scans from the back): `item_at [0, 0] 1 ≡ Some 0` (`hit`);
  `miss` holds vacuously.
- `Some 0` (a forward scan): `item_at [0, 0] 0 ≡ Some 0`; `miss` vacuous.

`None` is not allowed there (`miss`: `0` is present), nor is `Some 2` (`hit`: no item 2).

The result is fixed where `key` occurs at most once: absent ⇒ `None`
(e.g. `([], 0)`, `([1], 0)`); exactly once at `i` ⇒ `Some i`.

## Can return

A position of `key`, or `None`, always exists and fits a `usize`; the implementation returns
at every input.

## Panics / non-termination

The crate default `#![never_panics]`: no panics. Termination is not promised, so another
verified implementation may loop forever at any input (e.g. `loop {}` meets the contract:
it never returns, so the `ensures` is never asked for).
