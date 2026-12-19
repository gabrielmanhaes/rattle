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
- **The map is the only record.** `allocate` and `allocate_next` change only the cells of the block they return, and nothing when they
  return `None`; `release` changes only the cells it frees.

## Not stated anywhere, and not required

- There is no requirement on time or memory use. A straightforward scan of the map is acceptable.
- The functions keep no state between calls (none is needed: the contracts fix every result).
