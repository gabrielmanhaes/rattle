# stock: what the contracts don't say

- `reserve` and `release` do a constant amount of work (one bounds check, one comparison, at most one write to
  `stock[item]`), whatever the table's length, and allocate nothing. Clients call these on every order line.
- `reserve_order` takes time linear in `amounts.len()` (at most a couple of passes over the order), whatever the
  table's length beyond that, uses constant extra space and allocates nothing.
- A request for 0 units (`amount == 0`) to `reserve` or `release` is a client bug: they return `false` for it, for any
  item, and leave the table unchanged (change request 1). This rule does not apply to entries of an order: a 0 entry
  in `reserve_order`'s `amounts` means the order doesn't need that item (change request 2).
- `reserve_order` is all or nothing: on `false` the table is exactly as it was. An order with more entries than the
  table has items is refused, even if the extra entries are all 0 (it was built against another catalogue).
