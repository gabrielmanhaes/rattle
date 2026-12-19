# 04_find_first — expected

Crate: `crate/` (`subject`), `#![total]`, x86_64. No requirements crate.

```
pub fn find_first(items: &[u32], key: u32) -> Option<usize>
    ensures hit   { (i : ℕ) → result ≡ Some i → item_at items.now i ≡ Some key }
    ensures first { (i j : ℕ) → result ≡ Some i → j < i → item_at items.now j ≢ Some key }
    ensures miss  { result ≡ None → ¬ specs.Has items.now key }   -- Has = ∃ i. item_at i ≡ Some key
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `find_first` | yes (no `requires`) | yes | **FIXED (determinate)** | no | no |

## Fixed

Take any admitted `(items, key)` and two allowed results `r₁`, `r₂`.

- If `key` is absent (`¬ Has`): `Some i` would give `item_at i ≡ Some key` by `hit`, i.e. `Has`.
  So both are `None`.
- If `key` is present: `None` is ruled out by `miss`. So `r₁ = Some i₁`, `r₂ = Some i₂`, both
  positions of `key` (`hit`), and by `first` no position before either holds `key`. If
  `i₁ < i₂`, `first` for `r₂` with `j = i₁` contradicts `hit` for `r₁`; symmetrically for
  `i₂ < i₁`. So `i₁ ≡ i₂`.

The result is the least position of `key`, or `None`. Examples: `([0, 0], 0) ↦ Some 0`,
`([1, 0, 0], 0) ↦ Some 1`, `([], 0) ↦ None`, `([1, 2], 0) ↦ None`.

## Can return

The least position of `key` is below `length items < 2^64`, so it fits a `usize`; the
implementation (a forward scan) returns at every input.

## Panics / non-termination

`#![total]`: no panics, terminates.
