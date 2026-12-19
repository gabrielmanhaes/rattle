# 07_bump_frame_gap — expected

Crate: `crate/` (`subject`), `#![total]`, x86_64. No requirements crate.

```
pub fn bump(counts: &mut [u32], i: usize)
    requires { i < length counts.old }
    ensures size { length counts.new ≡ length counts.old }
    ensures slot { (x : ℕ) → item_at counts.old i ≡ Some x → item_at counts.new i ≡ Some (specs.bumped x) }
    -- bumped x = if x < 1000 then x + 1 else x
```

The function returns `()`, so its "result" is the final contents `counts.new`.

| Function | Callers | Can return | Result (`counts.new`) | Panics allowed | Non-termination allowed |
|---|---|---|---|---|---|
| `bump` | yes | yes | **OPEN** (frame gap) | no | no |

## Callers / can return

`counts = [0]`, `i = 0` meets `i < length counts.old`. The implementation returns at every
admitted input.

## OPEN — the frame gap

The contract fixes slot `i` and the length, but says nothing about the other slots.

Witness input `counts.old = [0, 0]`, `i = 0` (admitted: `0 < 2`).

- `[1, 0]` (this implementation): length 2 ≡ 2; slot 0 is `Some 1 ≡ Some (bumped 0)`.
- `[1, 7]`: length 2 ≡ 2; slot 0 is `Some 1`. Slot 1 is unconstrained.

Proved: `_witnesses/07_overwrites_other` (builds) has this contract word for word and returns
`[1, 7]` there (it writes 7 to slot 1 whenever `i = 0` and the table has two slots or more).

`counts.new` is fixed for one-slot tables: `[x], 0 ↦ [bumped x]` (length 1 and slot 0 are both
given). E.g. `[0] ↦ [1]`, `[1000] ↦ [1000]`, `[4294967295] ↦ [4294967295]`.

Note: `ensures size` is redundant — the compiler already knows that a `&mut [u32]` keeps its
length (the build shows the fact `counts-last_length : length args.counts.new ≡ length args.counts.old`).
So even without it the open part would be only the other slots' values, not the length.

## Panics / non-termination

`#![total]`: no panics, terminates.
