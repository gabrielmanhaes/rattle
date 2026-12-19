# a05_partial_impossible: ensures that no result meets for some inputs, under `#[partial]`

Crate `#![total]`, both functions `#[partial]`: each may panic or run forever at any input. No requirements crate.

## `double(x: u8) -> u8`

- Caller: yes, every `x`.
- Result: yes for `x < 128` (`2 * x ≤ 254` is a `u8`). **No result for `x ≥ 128`**: `2 * x ≥ 256`, and a `u8`
  result is `< 256`. Among the simplest inputs, `255` has
  no result. There every implementation must panic (this one does) or run forever.
- **FIXED** where it returns: `2 * x`. E.g. `3` → `6`.
- Panics: allowed (forced at `x ≥ 128`, possible anywhere). Non-termination: allowed.
- Note: the impossibility rests on the result's type range, which the clause doesn't state. A tool that treats
  `result` as an unbounded natural number would wrongly think `510` is a result at `255`. Truth: no `u8` result exists.

## `predecessor(x: u8) -> u8`

- Caller: yes, every `x`.
- Result: yes for `x ≥ 1`. **No result at `x = 0`**: `result + 1 ≡ 0` has no natural solution. This needs no type
  range. At `0` every implementation must panic (this one does) or run forever.
- **FIXED** where it returns: `x - 1` (`result + 1 ≡ x` has exactly one solution). E.g. `3` → `2`, `255` → `254`.
- Panics: allowed (forced at 0). Non-termination: allowed.
- Not NO RESULT overall: it returns at `1`, `2`, `3`, `255`.
