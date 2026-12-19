# dedup: the stakeholder's answers to clarification questions

Answers depend on the event in force; where they change, the answer says from which event.

- Q-order (order of `dedup`'s result): The kept ids must be in the order in which each value first occurs in the
  input. `[3, 1, 3, 2, 1]` gives `[3, 1, 2]`, never `[1, 2, 3]`. This holds for every input and every batch size,
  at every event.
- Q-which-occurrence (which copy is kept): Ids are plain numbers, so it only matters through the order: each value
  is placed where its first occurrence was in the sequence of kept values.
- Q-count (what the returned number is): The number of kept ids, i.e. the length of the front `items[..n]`.
- Q-empty (empty slice): Returns 0 and does nothing.
- Q-large-values (is `u32::MAX` an id?): Yes, every `u32` is a valid id (0 is special only from e2 until e5).
- Q-tail (what is left after the returned count): Before e4: no preference, anything may be left there. From e4 on:
  exactly the removed items, every removed copy (including removed 0s while e2 is in force), so that the whole
  buffer holds the original ids rearranged.
- Q-tail-order (e4 on: in what order are the removed items): Any order.
- Q-unsorted-dedup_sorted (before e1: what if `dedup_sorted` gets unsorted input): It shouldn't happen; no
  preference. From e1 on: it acts like `uniq`, collapsing only adjacent repeats; `[2, 1, 2]` stays `[2, 1, 2]`.
- Q-dedup_sorted-speed: `dedup_sorted` must stay a single pass over the items (linear time).
- Q-dedup_sorted-precondition (e1: should it still require sorted input): No, it must accept any input.
- Q-zeros-dedup_sorted (e2: does `dedup_sorted` drop 0s too): Yes. Both functions drop every 0 while e2 is in
  force.
- Q-zeros-runs (e2: what about a 0 between two equal ids in `dedup_sorted`): 0s are ignored as if they were not
  there, so the runs on both sides merge: `[1, 0, 1]` gives `[1]`, `[4, 0, 0, 4, 5]` gives `[4, 5]`.
- Q-zeros-order (e2: does the order rule still hold): Yes, ignoring 0s: `[0, 4, 0, 2, 4]` gives `[4, 2]`.
- Q-zeros-count (e2: is a 0 counted): No, the returned count covers only the kept non-zero ids.
- Q-only-zeros (e2: a batch of only 0s): Returns 0.
- Q-performance-target (e3: how fast, on what): About a million ids, mostly increasing, with some repeats and a few
  dozen stragglers that arrive late: well under a second. A fully sorted million, with or without repeats, likewise.
  Inputs that are far from sorted may be slower (quadratic is acceptable there) but must still give correct results.
- Q-allocation (may it allocate, e.g. a hash set or a copy): No, neither function may allocate. A few local
  variables are fine.
- Q-sorting (e3: may `dedup` sort the slice first): Only if the kept ids still come out in the order of their first
  occurrence; the result must not change.
- Q-dedup_sorted-unchanged (e3: does `dedup_sorted` need work): Not if it is already linear.
- Q-e4-scope (does the tail rule apply to `dedup_sorted` too): Yes, to both functions, on any input.
- Q-e5-scope (e5: which functions keep 0 again): Both. 0 is deduplicated like every other value: one 0 is kept if
  the input has any.
- Q-e5-rest (e5: does anything else from e2 to e4 change): No. Speed, the order, and the tail rule all stay.
- Q-api (may signatures change, or functions be added): No; the two public signatures stay exactly as they are.
  Private helpers are fine.
