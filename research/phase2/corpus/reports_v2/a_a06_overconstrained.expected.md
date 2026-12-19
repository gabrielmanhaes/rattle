# a06_overconstrained: the contract pins more than the doc comment asks for

The doc comment ("a position of `key` among the items, if it is there") wants any position of `key` in any slice.
The contract (a) admits only sorted, nonempty slices, though a linear search needs neither; and (b) fixes the
*first* position. Both make the contract stronger than intended. It is consistent, so the tool's verdict is an
ordinary FIXED. The overconstraint shows only in which inputs are admitted and in the result being FIXED where the
intent was OPEN. Crate `#![total]`. No requirements crate.

## `index_of(items: &[u32], key: u32) -> Option<usize>`

- Caller: yes; admitted iff `items` is sorted and nonempty, e.g. `([0], 0)`, `([0, 1], 3)`, `([1, 2, 2], 2)`.
  Not admitted: `([], 0)` (empty), `([1, 0], 0)` (unsorted), though the body would handle both.
- Result: yes.
- **FIXED.** If `key` is in `items`: `miss` excludes `None`. `hit` makes any `Some i` the first position of `key`,
  and the first position is unique. If `key` is not in `items`: `Some i` would give `item i ≡ key` (from `FirstAt`),
  contradicting absence, so the result is `None`. E.g. `([1, 2, 2], 2)` → `Some 1` (never `Some 2`), `([0], 3)` →
  `None`. Checked: a crate that calls `index_of(&[1, 2, 2], 2)` and states `result ≡ Some 1` builds.
- Panics / non-termination: not allowed.
