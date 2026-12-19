# freemap: what the contracts don't say

The contracts in `src/lib.rt` and the definitions in `specs/Lib.antt` are the specification. This file only adds
what a contract can't state.

## Decisions behind the contracts

- **First fit.** `allocate` returns the free block that starts at the lowest index (`ensures first`). Allocation
  decisions are logged and replayed (requirement 5), so the contract fixes the result, and the map after the call,
  for every map and request: any accepted implementation, including a later replacement, answers the same request
  the same way.
- **Zero-size requests (change request 1).** A request for 0 cells is always a caller's mistake. `allocate(free, 0)`
  and `allocate_next(free, 0, hint)` return `None` and leave the map unchanged, even though an empty block
  trivially "fits" anywhere. `release` with `size` 0 changes nothing; its `requires` still asks for `at ≤ length free`, as for any block inside the map.
- **Next fit (change request 2).** `allocate_next(free, size, hint)` returns the first fitting block that starts at
  or after `hint` (`ensures onward`); only when there is none does it wrap around and return the first fitting
  block of the whole map, which then starts before `hint` (`ensures wraps`). A block is always a run inside the
  map: the search wraps, blocks don't. `hint` has no precondition; at or past the end of the map, the search just
  wraps. In every other way it behaves like `allocate`: size 0 gives `None` with the map unchanged, `None` only
  when no block fits, only the returned block changes. Its contract also fixes the result and the map after.
- **`allocate` is unchanged by change request 2,** word for word, since callers still use it.
- **Other cells never change (change request 4; stated since change request 1).** Clauses `keeps` and `unchanged`. `allocate` and `allocate_next` change only the cells of the block they return, and nothing when they
  return `None`; `release` changes only the cells it frees.

## Performance (change request 3): required, though no contract states it

Production maps have tens of millions of cells, are badly fragmented (many free runs a little shorter than the
typical request), and requests are tens of thousands of cells long. On such maps a call must take time linear in the
length of the map, not in the length of the map times the size of the request.

Let `n` be the length of the map. Then:

- **`allocate(free, size)`:** at most a constant times `n` steps, whatever `size` is. The constant must not depend
  on `size` or on how fragmented the map is. In particular the search must not re-examine a cell once for each
  candidate start that covers it. A search that checks each candidate start by reading up to `size` cells from it
  takes `n × size` steps, which is what this change request rules out. One pass that counts the length of the
  current free run, and restarts the count after a used cell, meets the bound.
- **`allocate_next(free, size, hint)`:** the same bound, `O(n)` steps, whatever `size` and `hint` are. That includes
  a `hint` far past the end of the map (`hint` may be any `usize`): the work may not grow with `hint`. The search
  from `hint` to the end, and then the wrapped search from the start, together read each cell a constant number of
  times.
- Marking the chosen block used costs `size ≤ n` steps, which is within the bound. `release` takes `O(size)` steps.
- **Memory:** a constant amount of extra memory, with no heap allocation, and no recursion whose depth grows with
  `n` or `size` (on these maps it would overflow the stack).

The results don't change. The contracts of `allocate`, `allocate_next` and `release` are the same, word for word, as
before this change request, and they fix every result and the map after each call. So a faster implementation returns
the same block for the same map and request.

## Not stated anywhere, and not required

- The functions keep no state between calls (none is needed: the contracts fix every result).
