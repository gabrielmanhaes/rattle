# c07_pair_wrapper_order: a permutation contract, and a wrapper that drops the order

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `wrapper_orders.rt`, `wrapper_agrees.rt` and
`prohibited.rt` each fail the build on their own, so `reqs` as a whole fails to build: expected.

```
SamePair before after = (after[0] ≡ before[0] × after[1] ≡ before[1]) ⊎ (after[0] ≡ before[1] × after[1] ≡ before[0])
                         -- on `get_elem?`, i.e. Option values
Ordered items         = (x y) → items[0] ≡ Some x → items[1] ≡ Some y → x ≤ y

pub fn sort_pair(items: &mut [u32])     requires length ≡ 2; ensures same { SamePair old new }; ensures ordered { Ordered new }
pub fn smaller_first(items: &mut [u32]) requires length ≡ 2; ensures same { SamePair old new }      -- body: sort_pair(items)
```

## `sort_pair(items: &mut [u32])`

- Caller: yes; admitted iff `length items.old ≡ 2` (e.g. `[0, 0]`, `[1, 0]`). Not admitted: `[]`, `[0]`, `[0, 0, 0]`.
- Result: yes.
- **FIXED**: `items.new` has length 2 (a `&mut [u32]` keeps its length), and `same` leaves two candidates, the pair
  as is or swapped; `ordered` rules out the one with the larger first, and when the two are equal they coincide.
  `[1, 0] ↦ [0, 1]`, `[0, 1] ↦ [0, 1]`, `[2, 2] ↦ [2, 2]`.
- Panics / non-termination: not allowed.

## `smaller_first(items: &mut [u32])`

- Caller: yes; admitted iff `length items.old ≡ 2`.
- Result: yes.
- **OPEN** wherever the two items differ. The body calls the fixed `sort_pair`, but callers see only
  `smaller_first`'s own contract, which keeps the "same pair" half and not the order.
  - Input `items.old = [1, 0]` (also `[0, 1]`, `[2, 1]`).
  - Output `[0, 1]` (this implementation): the swapped pair.
  - Output `[1, 0]`: the pair as is; `same`'s left side.
  - Checked: `_witnesses/leaves_as_is` (both contracts word for word; `smaller_first` leaves the buffer as it is)
    builds. At `[0, 1]` the swap `[1, 0]` is allowed as well [by the clause; not built].
- **FIXED** where the items are equal: `[0, 0] ↦ [0, 0]`, `[1, 1] ↦ [1, 1]`.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `sorts_one_zero` (`sort_pair` on old `[1, 0]` gives items `Some 0`, `Some 1`) | `required.rt` | **REQUIRED** | `same`'s left side gives `1 ≤ 0` against `ordered`. |
| `wrapper_keeps_sum` (`smaller_first`: `a + b ≡ c + d`, old items a, b; new c, d) | `required.rt` | **REQUIRED** | Both sides of `same` keep the sum (a permutation property, over slice values). |
| `wrapper_orders` (`smaller_first` leaves `new[0] ≤ new[1]`) | `wrapper_orders.rt` | **NOT REQUIRED** | True of this body (it calls `sort_pair`). The witness leaves `[1, 0]`. Quantified: a tool may stop at "NOT SHOWN: tells apart". |
| `wrapper_agrees` (two buffers equal before; `smaller_first` on one and `sort_pair` on the other leave them equal) | `wrapper_agrees.rt` | **NOT REQUIRED** | Relational, two calls of two functions. True of this body. Under the witness, from `[1, 0]`: `[1, 0]` vs `[0, 1]`. |
| `invents_two` (`smaller_first` on old `[1, 0]` gives `new[0] ≡ Some 2`) | `prohibited.rt` | **PROHIBITED** | `new[0]` is `Some 1` or `Some 0`. |

Builds that checked these:

- REQUIRED: `_checks/required_only` builds.
- NOT REQUIRED (both): `_witnesses/leaves_as_is` builds.
- PROHIBITED: `_checks/prohibited_negated` (`item_at items.new 0 ≢ Some 2`) builds.
- The full `reqs` build fails with goals failing in exactly `wrapper_orders`, `wrapper_agrees` and `prohibited`.

Note: `wrapper_agrees` states list equality (`one.new ≡ other.new`); with a fixed `smaller_first` contract it would
still need the tactic to derive list equality from item equality, which was not tried. The build's failure alone
shows nothing; the witness is what shows NOT REQUIRED.
