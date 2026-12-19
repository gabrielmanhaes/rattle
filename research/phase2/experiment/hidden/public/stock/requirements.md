# Stock table

Our warehouse system keeps, for every item that the warehouse stocks, how many units of it are on hand. The table is
a slice of counts, `stock: &mut [u32]`: items are numbered from 0, `stock[item]` is the number of units of `item` on
hand, and `stock.len()` is the number of items that the warehouse stocks. Any other item number is an unknown item.

Clients call `reserve` when an order line is placed, to take units out of stock for it, and `release` when an order
line is cancelled or goods come back, to put units back. Many clients share one table, and these functions are how
the counts change.

The crate is called `stock` (Bazel package `build/exp/stock/baseline`, target `:stock`).

## API

```rattle
/// Takes `amount` units of `item` out of stock, if the table has the item and that many units are on hand.
/// Returns whether it did.
pub fn reserve(stock: &mut [u32], item: usize, amount: u32) -> bool

/// Puts `amount` units of `item` back into stock, if the table has the item and its count stays within a `u32`.
/// Returns whether it did.
pub fn release(stock: &mut [u32], item: usize, amount: u32) -> bool
```

## Requirements

1. `reserve(stock, item, amount)` succeeds, and returns `true`, exactly when `item < stock.len()` and
   `amount <= stock[item]`. When it succeeds, `stock[item]` goes down by `amount`. Otherwise it returns `false`.
2. `release(stock, item, amount)` succeeds, and returns `true`, exactly when `item < stock.len()` and
   `stock[item] + amount <= u32::MAX`. When it succeeds, `stock[item]` goes up by `amount`. Otherwise it returns
   `false`.
3. Both functions always return: they never panic and never loop forever, whatever their arguments (`#![total]`).
4. The crate must stay verified: `bazel build //build/exp/stock/baseline:stock` proves every contract, and the public
   tests (`bazel test //build/exp/stock/baseline:stock_test`) pass.
