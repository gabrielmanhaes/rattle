# stock: requirements that the contracts can't state

The contracts in `src/lib.rt` and `specs/Lib.antt` fix what each function returns and what the table holds after the
call. Every implementation must also meet the requirements below. A proof doesn't check them, so the reviewer does.

## `reserve_order`: one pass over the order when it succeeds

`reserve_order` is on the hot path. Orders have thousands of lines, and almost all of them succeed.

- **When the order succeeds** (returns `true`), the function goes over the order exactly once:
  - it reads each entry `amounts[i]` once, from the first entry to the last;
  - it reads and writes each table slot `stock[i]` with `i < amounts.len()` at most once;
  - it does not touch table slots past `amounts.len()`;
  - it does not check the whole order first and then take it in a second pass;
  - it makes no second pass over the order or the table, whether that pass reads, writes or copies.

  One way to meet this is to take each line as it goes, and to undo the lines already taken if a later line can't be
  taken.
- **When the order fails** (returns `false`), extra work is allowed, such as undoing the lines already taken. That work
  must still be linear in `amounts.len()`, and the table must end up exactly as it was (contract `keeps`).
- **No heap allocation or scratch copy.** The function must not allocate on the heap or copy the order or the table.
  It works in place, with constant extra memory.
- **Unchanged behaviour.** The contracts of `reserve_order` are the same as before this change. It returns the same
  result and leaves the same table for every input. As before:
  - a zero entry, or an item past the end of `amounts`, means the order doesn't need that item;
  - an empty or all-zero order returns `true` and changes nothing;
  - a nonzero entry for an item that the table doesn't have makes the order fail.

## All functions

- They are `#![total]`: they never panic and never loop forever, for any arguments.
- `reserve` and `release` take constant time and touch only `stock[item]`.
