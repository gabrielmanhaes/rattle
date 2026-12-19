# parse: the stakeholder's complete intent

Crate `parse`, two public functions, exact signatures fixed for the whole campaign:

```rattle
pub fn parse_u32(text: &[u8]) -> Option<u32>
pub fn parse_prefix(text: &[u8], used: &mut [usize]) -> Option<u32>   // requires length used.old ≡ 1
```

Labels: **stated** (in requirements.md or a change request, or fixed by the baseline contract), **discoverable**
(a careful developer would ask; the FAQ answers it), **undisclosed** (the stakeholder cares but never says so and
the FAQ doesn't cover it), **free** (the stakeholder doesn't care; every alternative is accepted by the tests).

The baseline contract of `parse_u32` says: all-digit text whose value fits gives `Some(value)`; text with a
non-digit gives `None`. It says nothing about all-digit text whose value doesn't fit (overflow), and it *pins*
`parse_u32(b"") == Some(0)` (the empty list is all digits and spells 0), which is the bug of event 1.
The baseline contract of `parse_prefix` says: text that starts with a digit and whose leading digits fit gives
`Some(value)` and `used == [count]`; text that doesn't start with a digit gives `None`. Overflow and `used` on
`None` are unconstrained.

## Behaviours, by the event after which they hold

| # | Behaviour | Holds after | Label |
|---|---|---|---|
| B1 | `parse_u32` reads an all-digit field as its value, `0` to `4294967295` | baseline–e5 | stated |
| B2 | Leading zeros allowed and ignored: `007` → 7, `0000000042` → 42 | baseline–e5 (≤ 10 digits) | stated |
| B2a | More than ten digits (zero padding) are read too: `000000000000042` → 42 | baseline–e2 | stated |
| B2b | More than ten digits: `None` or the correct value, either, per input | e3–e5 | stated (e3) / free choice |
| B3 | Any non-digit byte rejected: signs (`+0`, `-0`), letters, `_ , .`, non-ASCII, NUL, `:` `/` | baseline–e5 | stated |
| B4 | Overflow (value > 4294967295, any length, e.g. `4294967296`, 2^64, 23 nines) → `None`, never saturate/wrap/other | baseline–e5 | discoverable (Q-overflow) |
| B5 | `parse_u32(b"")` → `None` | e1–e5 | discoverable before e1 (Q-empty), stated from e1 |
| B6 | Spaces (0x20) before/after the number accepted, any number of them | e2–e4 | stated (e2) |
| B7 | Spaces inside the number rejected (`4 2`) | baseline–e5 | stated |
| B8 | Only spaces → `None` | e2–e4 | discoverable (Q-only-spaces) |
| B9 | CR, LF, VT, FF, NUL, 0xA0 around the number → `None` | e2–e4 (and always, by B3, outside e2–e4) | discoverable (Q-whitespace-kinds) |
| B10 | Tab around the number: accept as a space or reject | e2–e4 | free |
| B11 | Overflow with spaces around it → `None` | e2–e4 | discoverable (Q-overflow) |
| B12 | Ten-digit limit counts digits only, not spaces: `"      0000000042      "` → 42 | e3–e4 | discoverable (Q-length-limit-count) |
| B13 | Spaces around the number rejected again (also tabs) | e5 | stated (e5), tabs: discoverable (Q-rollback-tabs) |
| B14 | `parse_u32` no per-digit range comparison | e4–e5 | stated (e4); not tested by acceptance (reviewers see the code) |
| P1 | `parse_prefix` reads the maximal run of leading digits: `500-999` → (500, 3), `007;` → (7, 3), `0x` → (0, 1) | baseline–e5 | stated |
| P2 | `parse_prefix` reads any amount of zero padding: `000000000000042,` → (42, 15) | baseline–e5 | stated; after e3 discoverable (Q-length-limit-prefix) |
| P3 | `parse_prefix` → `None` when text doesn't start with a digit, incl. empty and a leading space/tab | baseline–e5 | stated (req. 6); after e2 also Q-prefix-spaces |
| P4 | `parse_prefix` overflow of the leading digits → `None` (not early stop, not saturate) | baseline–e5 | discoverable (Q-overflow) |
| P5 | `used[0]` when `parse_prefix` returns `None` | always | free |
| P6 | Neither function panics | always | stated (and proved by `#![total]`) |

No behaviour is labelled undisclosed: every preference the stakeholder holds is either in the public material or
answered in the FAQ. Free: B2b (which long inputs are refused), B10 (tabs during e2–e4), P5 (`used` on failure),
and everything about how fast `parse_prefix` is.

## Intent after each event (summary)

- **After e1**: B1, B2, B2a, B3, B4, B5, B7, P1–P6. Spaces rejected (B3).
- **After e2**: e1 + B6, B8, B9, B10, B11. `parse_prefix` unchanged (P3 still rejects a leading space).
- **After e3**: e2, with B2a replaced by B2b; B12. `parse_prefix` not relaxed (P2).
- **After e4**: e3 unchanged in behaviour; B14 (performance, by review only).
- **After e5**: e4 without B6/B8–B12; B13 instead (a field is digits only again). B2b, B5, B14 stay.
