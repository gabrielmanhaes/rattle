# a02_any_max_index: intentionally nondeterministic

Crate `#![total]`. No requirements crate.

## `argmax(items: &[u32]) -> usize`

- Caller: yes; admitted iff `items` is nonempty (e.g. `[0]`). Not admitted: `[]`.
- Result: yes (the position of any largest item meets both clauses).
- **OPEN**, intentionally (the doc comment says any position will do).
  - Input `items = [1, 1]` (also `[0, 0]`, `[3, 3, 3]`, …: any list where the maximum ties).
  - Output `0` (this implementation: it keeps the first largest because it moves only on `>`): `0 < 2` (`within`);
    item 0 is 1, and every item is ≤ 1 (`largest`).
  - Output `1`: `1 < 2`; item 1 is 1, every item ≤ 1. Both satisfy `requires`/`ensures`.
  - Checked: the same crate with `>=` in place of `>` (returns the last largest position) builds.
- Where the maximum is unique (e.g. `[0]`, `[1, 0]`, `[0, 2, 1]`) the result is fixed to its position.
- Panics / non-termination: not allowed.
