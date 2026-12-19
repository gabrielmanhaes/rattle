# dedup: removing repeated ids from a buffer, in place

## Purpose

Our ingestion service collects batches of item ids (`u32`) into a reusable buffer. Before a batch is handed on,
repeated ids have to be removed, without allocating: the distinct ids are moved to the front of the buffer and the
function returns how many there are. Callers then read `items[..n]`.

Two entry points exist:

- `dedup` works on any batch.
- `dedup_sorted` is a cheaper version for batches that the producer has already sorted in increasing order.

The crate is the Bazel package `build/exp/dedup/baseline`, crate name `dedup` (`bazel build
//build/exp/dedup/baseline:dedup`, public tests in `:dedup_test`).

## Public API

```rattle
pub fn dedup(items: &mut [u32]) -> usize
pub fn dedup_sorted(items: &mut [u32]) -> usize
```

The signatures must stay as they are: other crates call them.

## Requirements

1. `dedup(items)` returns `n` with `n <= items.len()`. `items[..n]` holds each distinct value of the original
   `items` exactly once, and nothing else. It keeps the first occurrence of each value and drops the later
   occurrences.
2. `dedup_sorted(items)` is called with items sorted in increasing order (repeats allowed). It returns `n` such
   that `items[..n]` holds each distinct value exactly once, in increasing order.
3. Neither function allocates, panics, or fails to terminate, on any input, including an empty slice.
4. The crate stays verified: `bazel build` proves every contract.
5. Batches are small today (a few hundred ids), so simplicity matters more than speed.
