# LOG (OptimizerReplacer)

Start: 19:14:16. Plan: binary search lower_bound; find via lower_bound.

- 19:14:38 `bazel run //build/agents/optimizer/search:search.dev` — passed trial (no open goals) for binary search lower_bound + find via lower_bound
- 19:14:42 `bazel build //build/agents/optimizer/search:search` — passed (exit 0), all goals closed by default tactic
- 19:14:49 `bazel build` with planted bug (`items[mid] <= key`) — 1 error, loop-lo-preserved open (expected; proofs bite)
- 19:14:58 `bazel build` with `items[at] <= key` in find — passed (exit 0); not actually a bug, since NoneBelow gives key ≤ items[at]
- 19:15:04 `bazel build` with planted bug (`items[at] > key` in find) — 1 error: find returns-clause-hit and returns-clause-miss open (expected)
- 19:15:30 `bazel run //build/agents/optimizer/search:search.dev` — switched lower_bound to branchless bisection (base/size, select); passed trial
- 19:15:34 `bazel build //build/agents/optimizer/search:search` — passed (exit 0)
- 19:15:41 `bazel build` with planted bug (`items[base] <= key` in final step) — 1 error: lower_bound returns-clause-below open (expected); reverted
- 19:15:49 `bazel build //build/agents/optimizer/search:search` — passed (exit 0), final state

## Summary
- Total build attempts: 9 (2 `.dev` runs, 7 `bazel build`). 3 of the builds had deliberately planted bugs to check that the proofs catch them: `items[mid] <= key`, `items[at] > key` in find, and `items[base] <= key` in the final step. All 3 failed as they should. One more "planted bug" build (`items[at] <= key` in find) passed, and that was correct: it isn't a bug, because NoneBelow gives key ≤ items[at].
- Wall time: 19:14:16 to 19:15:50, about 1.5 minutes.
- Algorithm: `lower_bound` is now a branchless bisection on (base, size), the same shape as core's `partition_point`. It runs in O(log n) instead of an O(n) scan, and the select `base = if items[middle] < key { middle } else { base }` lets the compiler emit a cmov. `find` now calls `lower_bound` and checks `items[at] == key` (O(log n); before, it was a linear scan). `contains` is unchanged but gets faster through `lower_bound`.
- Hardest goals: none. The default tactic `(auto, at_bound)` closed every goal once the loop invariant was in place: `1 ≤ size`, `base + size ≤ len`, `AllBelow base` and `NoneBelow (base + size)`, with measure `size`. The tactic used `IsSorted` to extend AllBelow/NoneBelow from the probed element without help.
- Human-style lemmas: none needed.
- Contract changes I was tempted to make: none. The contracts fit the faster algorithm as they are. `find` may return any position of `key`, so the first one from lower_bound is fine.
- Not measured: there is no benchmark. Adding a timing binary would mean editing BUILD.bazel, which the rules forbid. The speedup (O(n) → O(log n)) is from asymptotic reasoning. I did not inspect the disassembly for cmov.
