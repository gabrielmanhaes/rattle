# freemap: what the contracts can't say

The contracts in `src/lib.rt` fix every function's result and the map it leaves behind. This file states the
remaining requirements, which an implementation must also meet.

## Performance

Production maps have tens of millions of cells. They are badly fragmented, with many free runs just shorter than
the typical request, and requests are tens of thousands of cells long.

Let `n` be the length of the map and `size` the length of the request.

- `allocate` and `allocate_next` must do work proportional to `n` per call (O(n), plus O(size) to mark the block
  used, and `size ≤ n` whenever a block is found). The work must not grow with `n × size`. A search that starts a
  fresh `size`-cell check at every position, or restarts one cell after a used cell, is too slow.
  - One way: scan forward while counting the length of the current run of free cells. When a used cell ends the
    run, carry on from the cell after it. Every cell is then looked at a bounded number of times.
  - `allocate` is best fit, so it can't stop at the first run that is long enough. One pass over the map can
    measure every maximal free run and keep the best so far: the shortest that is long enough, and on a tie the
    earlier one. It may stop early once it finds a run exactly `size` long, because no later run can beat that.
  - `allocate_next` looks at the cells from `hint` to the end, then from the start of the map. Each cell is
    looked at a bounded number of times in total, not once per pass.
  - A `hint` past the end of the map costs no more than `hint` 0.
- `release` does work proportional to `size`.
- No function may allocate memory proportional to `n` or `size`; a bounded amount of extra memory is enough.

These bounds apply on every map, not just typical ones. The functions must not be made faster by changing their
results: the block returned for a given map and request is fixed by the contracts.
