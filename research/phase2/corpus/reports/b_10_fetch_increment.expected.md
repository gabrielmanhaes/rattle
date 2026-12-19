# 10_fetch_increment — expected

Crate: `crate/` (`subject`), `#![total]`, x86_64. No requirements crate.

```
pub fn fetch_increment(counts: &mut [u32], i: usize) -> u32
    requires index { i < length counts.old }
    requires room  { (x : ℕ) → item_at counts.old i ≡ Some x → x < 4294967295 }
    ensures before { item_at counts.old i ≡ Some result }
    ensures after  { counts.new ≡ set counts.old i (result + 1) }
```

The observable outcome is the pair `(result, counts.new)`. The result depends on the state
that `counts` points to, not only on `i`.

| Function | Callers | Can return | Result and `counts.new` | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `fetch_increment` | yes | yes | **FIXED (determinate)** | no | no |

## Callers / can return

`counts = [0]`, `i = 0`: `0 < 1`, and the cell `0 < 4294967295`. Inputs whose slot `i` holds
`4294967295` are not admitted (`room`). The implementation returns at every admitted input.

## Fixed

- `result`: `before` says `item_at counts.old i ≡ Some result`. `item_at` is a function and
  `Some` is injective, so two allowed results equal the old value of slot `i`.
- `counts.new`: `after` is an equation in `result` and `counts.old`, so it is fixed once
  `result` is.

Examples: `([0], 0) ↦ (0, [1])`, `([3, 1, 2], 1) ↦ (1, [3, 2, 2])`,
`([0, 4294967294], 1) ↦ (4294967294, [0, 4294967295])`.

State dependence is not openness: a second call on the table that the first left returns
`result + 1`, which the contract fixes too (determinate in the old state).

## Panics / non-termination

`#![total]`: no panics, terminates.
