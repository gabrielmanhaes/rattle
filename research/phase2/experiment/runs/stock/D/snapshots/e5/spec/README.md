# stock: what the contracts don't say

- `release` never takes a count above 1,000,000 (the bin capacity, change request 5). Counts already above it (from
  earlier drift) are left alone: `reserve` can still take from them, and any `release` of them fails.
- `reserve` and `release` do a constant amount of work (one bounds check, one comparison, at most one write to
  `stock[item]`), whatever the table's length, and allocate nothing. Clients call these on every order line.
- `reserve_order` is on the hot path (orders of thousands of lines, almost all of which succeed; change request 4):
  - It first compares `amounts.len()` with `stock.len()` (constant time) and refuses a longer order without reading it.
  - An order that succeeds is read in exactly ONE pass: each `amounts[item]` and each `stock[item]` is read once, and
    each `stock[item]` is written at most once. It must not first check the whole order and
    then take it in a second pass. Taking each line as it goes, checking it as it is taken, is the intended shape.
  - An order that fails may do extra work: e.g. on finding a line it can't take, it puts back the lines already taken,
    in a second pass over that prefix only, so the table ends exactly as it was (the `unchanged` contract).
  - Time is linear in `amounts.len()` and independent of `stock.len()`; extra space is constant; nothing is allocated.
  - Behaviour is fixed by the contracts and must not change: same result and same final table for every input.
- A request for 0 units (`amount == 0`) to `reserve` or `release` is a client bug: they return `false` for it, for any
  item, and leave the table unchanged (change request 1). This rule does not apply to entries of an order: a 0 entry
  in `reserve_order`'s `amounts` means the order doesn't need that item (change request 2).
- `reserve_order` is all or nothing: on `false` the table is exactly as it was. An order with more entries than the
  table has items is refused, even if the extra entries are all 0 (it was built against another catalogue).
