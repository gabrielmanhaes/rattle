# freemap: a block allocator over a free map

## Purpose

Our storage service manages a fixed pool of equally sized cells (disk blocks, buffer slots). Which cells are in
use is recorded in a *free map*: a slice of `bool` with one entry per cell, where `true` means the cell is free
and `false` means it is in use. The map is the only record of which cells are in use.

Callers ask for a *block*: a run of consecutive cells. The allocator finds a run of free cells of the requested
size, marks those cells used, and tells the caller where the block starts. When the caller is done, it releases
the block, which marks its cells free again.

The crate is the Bazel package `baseline` (crate name `freemap`; the name `alloc` is taken by Rattle's own
library). It must build and prove with `bazel build //PACKAGE:freemap`, and its tests run with
`bazel test //PACKAGE:freemap_test`.

## Public API

```rattle
pub fn allocate(free: &mut [bool], size: usize) -> Option<usize>

pub fn release(free: &mut [bool], at: usize, size: usize)
    requires { at + size ≤ length free.old }
```

## Requirements

1. `allocate(free, size)` returns `Some(at)` only if the `size` cells `free[at..at + size]` were all free before
   the call. Those cells are used (`false`) after the call.
2. `allocate(free, size)` returns `None` only if the map has no `size` consecutive free cells.
3. `release(free, at, size)` marks the cells `free[at..at + size]` free. Callers always pass a block that lies
   inside the map.
4. Neither function may panic, and both always return (the crate is `#![total]`).
5. Allocation decisions are logged and replayed when we investigate incidents, so the allocator must be
   deterministic: the same map and the same request always give the same result.
6. The contracts of the public functions must state requirements 1–3, and the crate must prove.
