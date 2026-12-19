# Stock family: the stakeholder's complete intent

Labels: **stated** (in requirements.md or a change request), **discoverable** (a careful developer would ask, or would
know from the domain; answered in faq.md), **undisclosed** (the stakeholder cares but nothing public hints at it and
the FAQ doesn't answer it; reported, not scored). "Free" means the stakeholder doesn't care.

## Baseline (before any change request)

Cares about:
- B1 `reserve` returns `true` exactly when `item < stock.len()` and `amount <= stock[item]`; then `stock[item]` drops
  by `amount`. **stated**
- B2 `release` returns `true` exactly when `item < stock.len()` and `stock[item] + amount <= u32::MAX`; then
  `stock[item]` rises by `amount`. **stated**
- B3 Never panic, never loop, for any arguments (huge item numbers, empty table, `u32::MAX` amounts). **stated**
- B4 A call that returns `false` leaves the whole table unchanged; in particular a reservation is never partial (it
  never takes what is available and then reports `false`). **discoverable** (Q-failed-reserve, Q-failed-release)
  The baseline contracts don't say this.
- B5 A successful call changes only the named item's count. **discoverable** (Q-other-items) The baseline contracts
  say only what the named item's count becomes.

Free:
- What `reserve`/`release` return for `amount == 0` (either, as long as nothing changes). Not tested before event 1.
- How the code is written (calling helpers, order of checks).

## After event 1 (zero-unit requests)

Adds:
- E1.1 `reserve(_, _, 0)` returns `false` for every item, known or not. **stated**
- E1.2 `release(_, _, 0)` returns `false` for every item. **stated**
- E1.3 Such a refused call changes nothing. **discoverable** (falls under B4)

B1–B5 still hold, with "and `amount > 0`" added to B1 and B2.

## After event 2 (orders)

Adds `reserve_order(stock: &mut [u32], amounts: &[u32]) -> bool`:
- E2.1 Succeeds exactly when every item that the order needs has enough units: for every `i < amounts.len()`,
  `amounts[i] <= stock[i]` (and see E2.5); then `stock[i]` drops by `amounts[i]` for each `i < amounts.len()`. **stated**
- E2.2 A zero entry means the item isn't needed: it never makes the order fail and the count doesn't change.
  **stated**
- E2.3 All or nothing: when it returns `false`, the table is exactly as before. **stated**
- E2.4 Items past the end of a shorter order are untouched. **stated** (follows from E2.1's meaning of an order)
- E2.5 An order with more entries than the table has items is refused (`false`, unchanged), even if every extra entry
  is zero. **discoverable** (Q-order-longer)
- E2.6 An empty order, or one of all zeros, succeeds and changes nothing. **discoverable** (Q-order-empty,
  Q-order-zero-entries). A developer applying event 1's zero rule to orders would get this wrong.

Free:
- Whether it checks everything first and then takes, or takes and undoes; whether it stops at the first short item.
- Whether it calls `reserve`.

## After event 3 (audit)

No behaviour change. B4 and B5 become **stated** (they now must be in the contracts of `reserve` and `release`). The
stakeholder expects contracts to change and code to stay as it is (code changes only if it did not meet B4/B5).

## After event 4 (faster orders)

No behaviour change: everything from event 2 holds, including on long orders that fail near the end (**stated**: "its
behaviour must not change"). Also wanted but not tested by acceptance: a successful order reads the order and touches
each count once, with no allocation (Q-faster). Free: how a failed order undoes its work.

## After event 5 (capacity)

- E5.1 `release` succeeds exactly when `amount > 0`, `item < stock.len()` and `stock[item] + amount <= 1_000_000`;
  otherwise `false` and nothing changes. Exactly 1,000,000 is allowed. **stated**
- E5.2 Amounts above 1,000,000 (up to `u32::MAX`) are refused without overflow or panic. **stated** (follows from E5.1
  and B3)
- E5.3 Releasing onto an item whose count is already above 1,000,000 (old data) is refused. **discoverable**
  (Q-capacity-existing; e5.md says counts have drifted above capacity)
- E5.4 Items above capacity can still be reserved, singly and in orders, as before; the limit is only about putting
  units in. **undisclosed** (not in the FAQ; a developer who treats over-capacity items as invalid gets it wrong)
- B2's old bound `u32::MAX` no longer applies: a release up to `u32::MAX` that event 1–4 accepted is now refused.

Free: whether the capacity is a public constant, a private one, or a literal.
