# merge: merging sorted lists of numbers

## Purpose

`merge` is a small library that our indexing service uses to combine posting lists: sorted lists of 32-bit
document ids. A caller hands it two sorted lists and an output buffer of its own, which is often larger than needed; the library writes the
combined list into the front of that buffer and says how many items it wrote. The library never allocates.

The crate is the Bazel package `build/exp/merge/baseline` (crate name `merge`). Its specs live in `specs/`;
`specs/Order.antt` holds the definition of "sorted" that our whole team shares, and every list that this library
takes or produces is in that order.

## Public API

```rattle
/// Whether `xs` is in the crate's order, so that it may be passed to `merge`.
pub fn is_sorted(xs: &[u32]) -> bool

/// Merges the sorted lists `a` and `b` into the front of `out`, and returns how many items it wrote.
pub fn merge(a: &[u32], b: &[u32], out: &mut [u32]) -> usize
```

The signatures are fixed: callers in other crates depend on them.

## Requirements

1. `is_sorted(xs)` returns `true` exactly when `xs` is sorted in the sense of `specs/Order.antt` (today:
   every item is at most every later one). The empty list and a single item are sorted.
2. `merge(a, b, out)` requires that `a` and `b` are sorted and that `out` has room for all of their items
   (`out.len() >= a.len() + b.len()`).
3. It writes every item of `a` and every item of `b` into `out`, each as often as it occurs in `a` and `b`
   together (so an id that occurs in both lists appears twice), in sorted order, starting at `out[0]`.
4. It returns the number of items written, `a.len() + b.len()`.
5. All functions are total: they never panic and always return.
6. The crate must build and prove (`bazel build //build/exp/merge/baseline:merge`) and its tests must pass
   (`bazel test //build/exp/merge/baseline:merge_test`).

## Example

```rattle
let mut out = [0u32; 6];
let n = merge(&[1, 3, 5], &[2, 3], &mut out);
// n == 5, out[..5] == [1, 2, 3, 3, 5]
```
