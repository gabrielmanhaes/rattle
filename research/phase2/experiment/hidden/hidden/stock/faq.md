# Stock family: stakeholder answers to clarification questions

Answer with the entry that matches the question. Where an entry depends on the change request, use the part for the
latest change request that the participant has received. Anything not covered here: "No preference stated; use your
judgment."

- Q-failed-reserve (what happens to the table when `reserve` returns false; may it take part of the amount, or what
  is left): A reservation that returns `false` must leave the whole table exactly as it was. It must never take part
  of the amount, or empty the item, or touch any other item.
- Q-failed-release (what happens to the table when `release` returns false): Same as for `reserve`: nothing changes
  at all. Never put back part of the amount.
- Q-other-items (may a successful `reserve`/`release` change other items' counts, e.g. as bookkeeping): No. A
  successful call changes exactly one count, that of the item it names, by exactly `amount`.
- Q-zero-amount (what `reserve`/`release` should do with `amount == 0`): Before change request 1: we hadn't thought
  about it; returning `true` or `false` is acceptable, as long as nothing changes. From change request 1 on: both
  must return `false`, for every item, and change nothing.
- Q-unknown-item (item number at or beyond `stock.len()`, including huge numbers): Always `false`, nothing changes,
  never a panic.
- Q-panics (may the functions panic or assume valid input): No. They must handle every argument and return.
- Q-order-zero-entries (does change 1's zero rule apply to entries of an order): No. A zero entry in an order just
  means that the order doesn't need that item; it is not a zero-unit request, and it doesn't make the order fail.
- Q-order-empty (an empty order, or one whose entries are all zero): It succeeds: return `true`, and the table is
  unchanged.
- Q-order-longer (an order with more entries than the table has items): Refuse it: return `false` and change nothing.
  Such an order was built against a different catalogue, so refuse it even if the extra entries are all zero.
- Q-order-shorter (an order with fewer entries than the table): Fine. Items past the end of the order aren't needed
  and their counts don't change.
- Q-order-partial (may `reserve_order` take the items that are available when another is short): No, never. All or
  nothing: if it returns `false`, the table must be exactly as it was before the call.
- Q-order-which-item (does it matter which short item is detected first, or whether checking stops at the first
  short item): No preference.
- Q-order-implementation (may `reserve_order` call `reserve`, or work on the slice directly; may it check first and
  then take): Either is fine, as long as the behaviour is as stated. (After change request 4, see Q-faster.)
- Q-audit-behaviour (change 3: should any behaviour change): No. Only the guarantees are new. If you find code that
  doesn't meet them, fix the code.
- Q-faster (change 4: what exactly counts as "once"; may a failed order cost more; may it allocate): A successful
  order should be read once, with each count touched once. A failed order may take up to about twice as long, for
  example to undo what it took. Please don't allocate memory for it; the table can be large.
- Q-capacity-existing (change 5: items whose count is already above 1,000,000 from before): Releasing any units onto
  such an item must be refused (`false`, nothing changes).
- Q-capacity-exact (change 5: is a count of exactly 1,000,000 allowed): Yes. Only going above 1,000,000 is refused.
- Q-capacity-constant (change 5: should the limit be a public constant): No preference.
