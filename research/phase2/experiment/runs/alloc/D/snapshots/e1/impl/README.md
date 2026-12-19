# freemap: what the contracts don't say

The contracts in `src/lib.rt` and the definitions in `specs/Lib.antt` are the specification. This file only adds
what a contract can't state.

## Decisions behind the contracts

- **First fit.** `allocate` returns the free block that starts at the lowest index (`ensures first`). Allocation
  decisions are logged and replayed (requirement 5), so the contract fixes the result, and the map after the call,
  for every map and request: any accepted implementation, including a later replacement, answers the same request
  the same way.
- **Zero-size requests (change request 1).** A request for 0 cells is always a caller's mistake. `allocate(free, 0)`
  returns `None` and leaves the map unchanged, even though an empty block trivially "fits" anywhere. `release` with
  `size` 0 changes nothing; its `requires` still asks for `at ≤ length free`, as for any block inside the map.
- **The map is the only record.** `allocate` changes only the cells of the block it returns, and nothing when it
  returns `None`; `release` changes only the cells it frees.

## Not stated anywhere, and not required

- There is no requirement on time or memory use. A straightforward scan of the map is acceptable.
- The functions keep no state between calls (none is needed: the contracts fix every result).
