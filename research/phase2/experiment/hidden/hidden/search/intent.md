# search: the stakeholder's complete intent

Labels: **stated** (in requirements.md or the change request), **discoverable** (a careful developer would infer it from
the public material or would ask; answered in faq.md), **undisclosed** (the stakeholder cares but nothing public
reveals it; reported, not scored). "Free" behaviors are ones the stakeholder does not care about: every listed
alternative is permitted and no test pins it.

`MAX` below is `0xFFFF_FFFF = u32::MAX = 4294967295`.

## Baseline (before event 1)

Cared about:
- B1 (stated) `find` returns `Some(i)` only with `items[i] == key`, `None` only if the key is absent; empty list → `None`.
- B2 (stated) `find_in` (precondition `start <= end <= len`) returns a match inside `start..end`, `None` only if
  no match in the window; empty window → `None`.
- B3 (stated) `count` returns the exact number of occurrences; empty list → 0.
- B4 (stated) total: never panics, always returns; crate proves.
- G1 (discoverable) `find` reports the **first** (lowest-index) occurrence. requirements.md: "the earliest record for
  it is the one that counts; later ones are retransmissions", and consumers use the reported position to fetch the
  record. The baseline implementation already does this; its contract does not say so.
- G1w (discoverable in baseline, stated from e1) `find_in` reports the first occurrence within the window. The
  baseline implementation scans backwards and reports the last one — the e1 bug.

Free: algorithm and performance of `find`/`count`/`find_in` (linear is fine); behavior of `find_in` on windows that
violate its precondition (before e2); internal helpers; additional private functions.

## After e1 (find_in reports the wrong match)
- G1w becomes stated: `find_in` reports the lowest index `i` with `start <= i < end` and `items[i] == key`.
- G1 still discoverable (e1 says "the way find does", which presupposes find is right, but no contract says so).
- Free: whether the fix also tightens the contract of `find_in` (a reviewer may prefer it; tests don't care).

## After e2 (windows past the end)
- (stated) `find_in` has no precondition; any `start`, `end` accepted, never panics.
- (stated) the window is clamped to the log: positions `start..min(end, len)`. So `end > len` searches to the end;
  `start >= len` (with `end >= start`) finds nothing → `None`.
- G2 (discoverable) a backwards window (`start > end`) has no match → `None`. Not in the request; a developer
  dropping the precondition must decide, and should ask. Alternatives such as treating it as `end..start` or
  panicking are not permitted (panicking also breaks totality).
- (stated) first-match-in-window (G1w) still holds, also for clamped windows.
- Free: whether the implementation clamps first or bounds-checks per step.

## After e3 (find_sorted)
- (stated) new `find_sorted(items, key) -> Option<usize>`, precondition: items ascending (non-decreasing). Same results
  as `find` on such input: `Some(i)` with `items[i] == key`, `None` iff absent; empty → `None`.
- (stated) logarithmic time. Checked by a test with 2^20 items and 300 000 lookups under the test runner's 60 s
  per-test limit (binary search: well under a second; linear scan: times out).
- G3 (discoverable) among duplicates, `find_sorted` reports the **first** (lowest index) — "does the same job as
  find", and the log's earliest-record-counts rule. A plain binary search that stops at any equal item violates it.
- U1 (undisclosed) if a caller breaks the precondition (unsorted input, e.g. a compaction bug), the stakeholder would
  still like any `Some(i)` to be a real match (`items[i] == key`); `None` is fine. Most natural implementations
  (lower bound, then check the item) satisfy this.
- Free: which result `find_sorted` gives on unsorted input apart from U1; whether it is written via a lower-bound
  helper or a direct loop; whether `find`/`find_in`/`count` are touched (they must keep their behavior).

## After e4 (deleted slots)
- (stated) `find`, `find_in`, `find_sorted` return `None` for key `MAX`, whatever the log holds (also for windows
  past the end, and for sorted shards with trailing `MAX`).
- (stated) lookups of every other key are unchanged, also in logs containing `MAX` slots (e.g.
  `find(&[MAX, 5, MAX], 5) == Some(1)`, `find_sorted(&[1, 5, MAX], 5) == Some(1)`, key `MAX - 1` still found).
- G4 (discoverable) `count(items, MAX)` is 0 — "a deleted slot is not a record"; the request names only the three
  lookups, so a developer should ask. `count` of every other key is unchanged.
- Free: whether `MAX` is a named constant (private or public), and whether the check is a guard at the top or
  folded into the scan.

## After e5 (contracts guarantee the earliest position)
- (stated) G1 and G3 become stated: `find`, `find_in` (within the window) and `find_sorted` report the lowest
  matching index, and their contracts say so. No behavior changes for an implementation that already met the
  discoverable intent.
- G2 and G4 remain discoverable; U1 remains undisclosed.
- Free: how the "earliest" property is phrased in the specs.
