# a03_sort_sorted_only: accidentally incomplete (sortedness without permutation)

Crate `#![total]`. Requirements crate in `reqs/`: `required.rt` builds; `not_required.rt` fails the build on its own
(so `reqs` as a whole fails to build: expected).

## `sort3(items: &mut [u32])`

- Caller: yes; admitted iff `length items.old ≡ 3` (e.g. `[0, 0, 0]`). Not admitted: `[]`, `[0]`, `[0, 0]`.
- Result: yes (any sorted 3-list, e.g. the sorted input).
- **OPEN** at every admitted input: the contract never mentions the old items' values, only their count.
  (`size` is redundant: a `&mut [T]`'s `.old` and `.new` are always equally long.)
  - Input `items.old = [2, 1, 0]`.
  - Output `items.new = [0, 1, 2]` (this implementation): length 3 = 3; 0 ≤ 1 ≤ 2, so `IsSorted`.
  - Output `items.new = [0, 0, 0]`: length 3 = 3; all equal, so `IsSorted`.
  - Checked: the crate with a body that writes 0 to all three items builds.
  - Even at an already sorted input, e.g. `[0, 0, 0]`, `[1, 1, 1]` is also allowed.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why |
|---|---|---|---|
| `first_at_most_last` | `required.rt` | **REQUIRED** | `IsSorted items.new` at `i = 0 ≤ j = 2`. Builds. |
| `keeps_items` (`SameItems items.old items.new`, a permutation via counts) | `not_required.rt` | **NOT REQUIRED** | Permitted output `[0, 0, 0]` for input `[2, 1, 0]`: `count 2` is 1 before and 0 after. |
