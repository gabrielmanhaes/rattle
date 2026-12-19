# stock: what the contracts don't say

- Every call does a constant amount of work (one bounds check, one comparison, at most one write to `stock[item]`),
  whatever the table's length, and allocates nothing. Clients call these on every order line.
- A request for 0 units (`amount == 0`) is a client bug: `reserve` and `release` return `false` for it, for any item,
  and leave the table unchanged (change request 1). The contracts state this; it is repeated here for implementers.
