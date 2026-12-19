# d04_min_index_ties: first versus any smallest position, and a wrapper

Crate `#![total]`. `any_min` is a wrapper: its body calls `first_min`, so it always returns the first smallest
position, but its contract doesn't say so. Requirements crate in `reqs/`; `reqs:reqs` fails to build by design, with
goals failing in exactly `last_of_ties`, `any_picks_first` and `first_picks_second`.

```
pub fn first_min(items: &[u32]) -> usize
    requires { 1 ≤ length items.now }
    ensures within { result < length items.now }
    ensures smallest { specs.IsMinAt items.now result }          -- no item is smaller than item `result`
    ensures first { specs.SmallerThanBefore items.now result }   -- item `result` is smaller than every earlier one

pub fn any_min(items: &[u32]) -> usize       -- same, without `first`
```

## `first_min(items: &[u32]) -> usize`

- Caller: yes; admitted iff `items` is nonempty (e.g. `[0]`). Not admitted: `[]`.
- Result: yes (the first position of a smallest item meets all three).
- **FIXED**: the first position of the smallest item (`[0, 0] ↦ 0`, `[1, 0] ↦ 1`, `[2, 0, 0] ↦ 1`).
  - Checked: `_checks/fixed` (two calls agree) builds, **with a proof by hand** in its `proofs/Lib.antt`: the default
    tactic does not prove it (it needs both clauses instantiated at both positions). A tool whose determinacy probe
    uses the default tactic should say it didn't show FIXED, not OPEN.
- Panics / non-termination: not allowed.

## `any_min(items: &[u32]) -> usize`

- Caller: as `first_min` (`[0]` admitted, `[]` not).
- Result: yes.
- **OPEN** where the smallest item ties.
  - Input `[0, 0]` (also `[1, 1]`, `[0, 1, 0]`, `[0, 0, 0]`, …).
  - Output `0` (this implementation, through `first_min`): `0 < 2`; item 0 is 0 and no item is below it.
  - Output `1`: `1 < 2`; item 1 is 0 and no item is below it.
  - Checked: `_witnesses/any_picks_last` (same contracts, `any_min` loops with `<=` and returns the last smallest
    position) builds.
- Fixed where the minimum is unique (`[0]`, `[1, 0]`, `[0, 1, 2]`).
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

| Function | Module | Classification | Why / check |
|---|---|---|---|
| `first_of_two_ties` (two equal items: `first_min ≡ 0`) | `required` | **REQUIRED** | `first` rules out `1`. `_checks/required` builds. |
| `any_at_most_first` (item at `any_min` ≤ item 0) | `required` | **REQUIRED** | `smallest` at `i = 0`. `_checks/required` builds. |
| `later_ones_larger` (every item after `first_min`'s is larger) | `last_of_ties` | **NOT REQUIRED** | Broken by **every** implementation, this one included, at `[0, 0]` (`first_min` must return `0`, and item 1 is not larger): `_checks/last_of_ties_broken_at_ties` proves its negation for every two tied items. Not PROHIBITED: it holds at every one-item list (`_checks/last_of_ties_holds_somewhere` builds) and at `[1, 0]`. `_checks/last_of_ties` fails. |
| `any_first_of_two_ties` (two equal items: `any_min ≡ 0`) | `any_picks_first` | **NOT REQUIRED** | True of this implementation; `_witnesses/any_picks_last` returns `1` at `[0, 0]`. `_checks/any_picks_first` fails. |
| `first_second_of_two_ties` (two equal items: `first_min ≡ 1`) | `first_picks_second` | **PROHIBITED** | `first`. `_checks/first_picks_second` fails; `_checks/first_picks_second_negated` (`≢ 1`) builds. |

Where a tool may go wrong: `any_min` looks fixed when run (its body is `first_min`'s); `later_ones_larger` is broken by
the implementation itself rather than by an alternative, and only at ties (a tool that only looks for alternatives may
say NOT SHOWN; one that sees "every implementation breaks it at `[0, 0]`" may wrongly say PROHIBITED); `first_min`
is FIXED but not by the default tactic.
