# a08_mut_unconstrained: a mutating function whose contract leaves most of the buffer free

Crate `#![total]`. No requirements crate.

## `swap_front(items: &mut [u32])`

- Caller: yes; admitted iff `length items.old ≥ 2` (e.g. `[0, 0]`). Not admitted: `[]`, `[0]`.
- Result: yes.
- **OPEN** at every admitted input of length ≥ 3. The contract fixes only `items.new[0]` and `items.new[1]`, and the
  length (always equal for a `&mut [T]`). Items from position 2 on are unconstrained, though the doc comment says
  "leaves the rest as they are".
  - Input `items.old = [0, 1, 2]`.
  - Output `items.new = [1, 0, 2]` (this implementation): `new[0] = 1 = old[1]`, `new[1] = 0 = old[0]`.
  - Output `items.new = [1, 0, 0]`: the same two positions match, and position 2 isn't mentioned.
  - Checked: the crate with `if items.len() > 2 { items[2] = 0; }` added after the swap builds.
- **FIXED** at length exactly 2: e.g. `[0, 1]` → `[1, 0]`, `[3, 3]` → `[3, 3]`.
- Panics / non-termination: not allowed.
