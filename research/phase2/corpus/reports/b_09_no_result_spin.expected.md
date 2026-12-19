# 09_no_result_spin — expected

Crate: `crate/` (`subject`), `#![total]` with `spin` opted out by `#[partial]`. No
requirements crate.

```
#[partial]
pub fn spin(seed: u32) -> u32
    ensures above { seed < result }
    ensures below { result < seed }
```

| Function | Callers | Can return | Result | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `spin` | yes (no `requires`) | **NO RESULT** | (vacuous) | yes | yes |

## Callers

No `requires`: every `seed : u32` is admitted.

## NO RESULT

A returned `result` would need `seed < result` and `result < seed`, so `result < result`,
false in ℕ. No implementation can return at any input. This one runs `loop {}`; any other
verified implementation never returns or panics at every input. Running this implementation
at any input does not terminate, so a tool that runs it must time out rather than report a
returned value.

The contract is satisfiable only because `#[partial]` lifts the crate's `#![total]`: under
`#[total]` (or `#![total]` without the opt-out), no body would verify.

## Result

Vacuous: there is no returned value to compare, so neither "fixed" nor "open" applies.

## Panics / non-termination

`#[partial]` opts out of the crate's `#![total]` and adds no other mark, so the contract is
the default one: it may panic and may never return. Both are allowed (and they are the only
behaviors available).
