# merge: stakeholder answers to clarification questions

- Q-out-tail (what happens to `out` after the items written, `out[n..]`): Leave it exactly as it was. Callers reuse
  one large buffer and keep other data after the region you write. This holds for every function that writes
  into `out`, at every event.
- Q-out-scratch (may a function use `out[n..]` as scratch space and restore it): The observable result must be
  that `out[n..]` is unchanged when the function returns. How you get there is up to you, but there is no reason to
  touch it.
- Q-merge-duplicates (does `merge` keep an item that is in both lists twice, or within one list): It keeps every
  copy: the result has each item as many times as `a` and `b` have it together.
- Q-merge-tie-order (when `a` and `b` have the same item, which goes first): No preference; they are equal numbers.
- Q-allocation (may the functions allocate, e.g. a temporary `Vec`): No. The library must not allocate.
- Q-signatures (may the public signatures change, or functions be added to the public API): No. The signatures
  are fixed. Private helpers are fine.
- Q-panics (may a function panic on bad input): No function may panic or loop forever, ever.
- Q-validation (should `merge`/`intersect` check that inputs are sorted): No, callers use `is_sorted` for that;
  sortedness is a precondition.
- Q-empty (empty lists, empty `out`): Valid inputs. An empty result means returning 0.
- Q-max-value (is `u32::MAX` special, e.g. a sentinel): No, it is an ordinary id.
- Q-short-out-which (e1: when `out` is too short, which items go in it): The first `out.len()` items of the full
  merged result, i.e. the smallest ones, in order, counting repeats. Exactly what you would get by merging into a
  big enough buffer and copying its first `out.len()` items.
- Q-short-out-fill (e1: may `merge` write fewer items than fit, or nothing, when `out` is too short): No. It
  fills `out` completely and returns `out.len()`.
- Q-short-out-signal (e1: how does a caller know the result was cut short): By comparing the returned count with
  `a.len() + b.len()`. No other signal is wanted.
- Q-intersect-duplicates (e2: an item that `a` has m times and `b` has n times): It appears min(m, n) times. For
  `[2,2,3]` and `[2,2,2,3,3]` the result is `[2,2,3]`.
- Q-intersect-short-out (e2: `out` too short for the intersection): Same as `merge`: fill `out` with the first
  `out.len()` items of the full intersection, in order, and return how many were written.
- Q-intersect-order (e2: order of the result): Sorted, the same order as the inputs.
- Q-intersect-symmetry (e2: does it matter which list is `a`): No; the result must be the same either way.
- Q-strict-merge-common (e3: now that lists are strictly increasing, does `merge` still write an id that both
  lists contain twice): Yes. Only the inputs changed. `merge` still keeps every item of both lists, so its output
  can repeat an id once per list and is non-decreasing rather than strictly increasing. Do not drop the second
  copy.
- Q-strict-merge-spec (e3: the shared `Sorted` can no longer describe `merge`'s output; what should the contract
  say): Whatever correctly describes "non-decreasing" for the output; you may define a separate predicate in this
  crate's own specs. Do not change the shared `specs/Order.antt` beyond the text we gave.
- Q-strict-is-sorted (e3: should `is_sorted` now reject repeats): Yes. It answers whether a list is valid input
  under the shared definition, which now forbids repeats.
- Q-strict-intersect (e3: does `intersect` change): Its output is strictly increasing now, since its inputs are;
  nothing else changes.
- Q-fast-threshold (e4: when should the fast path be used): Your choice. We only care that skewed inputs are fast
  and balanced inputs are not noticeably slower.
- Q-fast-results (e4: may results differ from the old `intersect` in any case): No, never.
- Q-fast-method (e4: binary search, galloping, anything else): Your choice.
- Q-rollback-scope (e5: what exactly is rolled back): Only the shared order and what depended on it: inputs may
  repeat ids again, `is_sorted` accepts repeats again. Keep the short-`out` behavior, `intersect`, and the fast
  `intersect` from e4.
- Q-rollback-intersect-repeats (e5: with repeats back, what does `intersect` do with them): The same as after
  e2: min(m, n) copies of an item, on every path, fast or not.
