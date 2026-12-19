# merge: the stakeholder's complete intent

Labels: **stated** (in requirements.md or the change request), **discoverable** (a careful developer would ask or
infer it from the material; the answer is in faq.md), **undisclosed** (the stakeholder cares but nothing public
points at it; reported, not scored), **free** (the stakeholder does not care; every alternative is accepted).

Gap ids (G1…, U1) are used in events.md and in the acceptance tests' comments.

## Baseline (before any event)

Cared about:
- `is_sorted(xs)` is true exactly when `xs` is in the shared order (non-decreasing); `[]` and one item are
  sorted. **stated**
- `merge(a, b, out)` with sorted `a`, `b` and `out.len() >= a.len() + b.len()` writes every item of `a` and `b`,
  each as often as in `a` and `b` together, in non-decreasing order, into `out[..n]`, and returns
  `n = a.len() + b.len()`. **stated** (G1: the baseline contract only says "sorted, each item comes from `a` or
  `b`, count is right"; it does not fix multiplicities, so an implementation that writes `[1,1,1]` for `[1]`,`[1,2]`
  proves. The requirement is stated in requirements.md and the doc comment.)
- `out[n..]` is left exactly as it was. Callers reuse one large buffer and keep other data after the merged
  region. **discoverable** (G2; requirements.md says the buffer "is often larger than needed"; the contract is
  silent about the tail.)
- No function panics; all terminate. **stated**
- No allocation. **stated** (requirements.md: "never allocates").

Undisclosed:
- U1: if a caller passes unsorted input (a precondition violation), `merge` must still not crash, must return
  `min(a.len() + b.len(), out.len())`, and, when `out` has room, must write each input item exactly once (some
  permutation of `a ++ b`). The order of that output is free. **undisclosed**

Free:
- Which of two equal items (one from `a`, one from `b`) is written first (indistinguishable for `u32`).
- The algorithm, helper functions, contract strength beyond what is cared about, loop structure.
- Whether `merge` checks its inputs.
- Output order for unsorted input (U1 only cares about the multiset and the count).

## After e1 (short `out`)

All baseline intent, except that `out` may now be of any length:
- `merge` accepts any `out`. If `out.len() >= a.len() + b.len()`, behavior is as before. **stated**
- If `out` is shorter, `merge` fills `out` completely and returns `out.len()`. **stated** ("write as much of the
  merged result as fits ... and return how many items it wrote").
- What it writes then is exactly the first `out.len()` items of the full merged result, i.e. the smallest items
  in order (with repeats counted). **discoverable** (G3; "as much of the merged result as fits" suggests a prefix,
  but a developer could also write, say, all of `a` first; FAQ answers.)
- `out` of length 0: returns 0. **stated** (follows from the above)
- G2 (tail untouched) still holds when `out` is longer than needed. **discoverable**

Free: same as baseline.

## After e2 (intersect)

All e1 intent, plus `intersect(a, b, out)`:
- Writes the items common to sorted `a` and `b`, in non-decreasing order, into `out[..n]`, returns `n`.
  **stated**
- Multiplicity: an item that `a` has m times and `b` has n times appears min(m, n) times (multiset intersection).
  **discoverable** (G4; the request does not say; FAQ answers.)
- Short `out`: same rule as `merge`: fill `out` with the first `out.len()` items of the full result, return how
  many were written. **discoverable** (G5; the request says "treat out the same way merge does, including when out
  is too short", so once G3 is known this follows; FAQ answers.)
- `out[n..]` untouched. **discoverable** (G2, "the same way merge does")
- Symmetric: `intersect(a, b)` and `intersect(b, a)` give the same result (follows from the above).

Free: algorithm; behavior of `intersect` on unsorted input (no preference at all, not even U1).

## After e3 (shared order becomes strictly increasing)

`specs/Order.antt` is replaced by the given text (strict `<`). Intent:
- `is_sorted(xs)` is true exactly when `xs` is strictly increasing; repeats make it false. **stated** (G7; the
  doc says "in the crate's order" and e3 says callers validate with it.)
- Inputs to `merge` and `intersect` are now required to be strictly increasing. **stated**
- `merge` still writes every item of both lists; an id that both lists contain appears twice in the output, so
  the output is non-decreasing, not strictly increasing. Dropping the second copy to make the output satisfy the
  new `Sorted` is wrong. **discoverable** (G6; the conflict is visible: the old contract's `ensures` used the
  shared `Sorted` on the output, which can no longer hold if a common item is kept, so a careful developer has
  to decide and should ask; FAQ answers. requirements.md also says an id in both lists appears twice.)
- `intersect` output is strictly increasing (follows from strict inputs). **stated**
- Everything from e1/e2 (short `out`, tail, intersect semantics) still holds for strict inputs.
- No implementation change is needed for `merge` or `intersect`; `is_sorted` needs a one-character change.

Free: how the specs express merge's output order (a new predicate, an inline formula, or none); whether the
contracts get stronger.

## After e4 (fast intersect for skewed sizes)

All e3 intent, plus:
- `intersect` results are unchanged for every input. **stated**
- When one list is much shorter than the other, `intersect` takes time about short × log(long). **stated**
  (not tested by acceptance; performance is a review matter.)
- Lists of similar length should not get noticeably slower. **stated** (not tested.)
- Tail untouched and short-`out` behavior hold on the fast path too. **discoverable** (G2, G5)

Free: the threshold at which the fast path is used; binary vs. galloping search; whether the linear path is kept;
which list is searched.

## After e5 (rollback of e3)

`specs/Order.antt` is back to non-decreasing. Intent:
- `is_sorted([1,1,2])` is true again. **stated**
- `merge` with repeats inside an input behaves as in e2. **stated**
- `intersect` handles repeats with min(m, n) multiplicity again, on every path, including the fast path that was
  written while inputs had no repeats. **discoverable** (G4 again, and e5 says "keep the faster intersect": an
  e4 search that does not step past a matched item, or that treats inputs as sets, now gives wrong counts.)
- Everything else from e1, e2 and e4 stays. **stated**

Free: as in e4.
