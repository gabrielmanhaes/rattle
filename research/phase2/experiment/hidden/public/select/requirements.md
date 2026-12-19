# `select`: picking items out of a list of numbers

Our warehouse software keeps lists of numbers, such as the sizes of the boxes in stock or a day's sensor readings, as
`&[u32]`. This crate answers three questions about such a list: where its largest item is, where the best box for an
order is, and what the k-th smallest item is (for medians and percentiles). Several of our services call it, so its
behavior has to stay stable from one change to the next.

The crate is a Rattle library named `select`, in Bazel package `//build/exp/select/baseline` (your copy may live
elsewhere). It is `#![total]`: no function may panic, and each must return.

## Public API

```rattle
/// The position of a largest item, or `None` if there are no items.
pub fn max_index(items: &[u32]) -> Option<usize>

/// The position of the largest item that fits within `limit`, or `None` if no item fits.
pub fn best_fit(items: &[u32], limit: u32) -> Option<usize>

/// The k-th smallest item, counting from 0 and counting repeated values: the item that sorting would put at
/// position `k`. `None` if there are `k` items or fewer.
pub fn kth_smallest(items: &[u32], k: usize) -> Option<u32>
```

These names and signatures are fixed: callers depend on them.

## Requirements

1. `max_index(items)` returns `None` exactly when `items` is empty. Otherwise it returns `Some(i)` where `items[i]`
   is a largest item: no item is greater.
2. `best_fit(items, limit)` is for choosing a box for an order of size `limit`: the largest box that fits. It returns
   `None` if no item fits within `limit`. Otherwise it returns `Some(i)` where `items[i]` fits, and no item that fits
   is larger. The list is in no particular order.
3. `kth_smallest(items, k)` returns the item that would be at position `k` (counting from 0) if `items` were sorted
   from the smallest up, with repeated values counted separately. So `kth_smallest(&[5, 1, 4, 1], 1)` is `Some(1)`
   and `kth_smallest(&[5, 1, 4, 1], 2)` is `Some(4)`. It returns `None` if `k` is at least the number of items.
4. No function changes anything, and none may panic, for any input (including empty lists, `0` and `u32::MAX`).
5. The crate must build and prove (`bazel build`), and its public tests (`src/tests.rt`) must pass.

Lists are usually a few hundred to a few thousand items.
