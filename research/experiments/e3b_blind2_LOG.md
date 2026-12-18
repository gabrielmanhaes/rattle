# Log

Started 19:36:28.

- 19:36:55 `bazel run //build/agents/blind2/search:search.dev`: passes its trial (no open goals).
- 19:36:59 `bazel build //build/agents/blind2/search:search`: exit 0.
- 19:37:08 `bazel build ...:search` with a planted bug in `contains` (`!=` for `==`): exit 1, goal `contains-returns` refused, as expected.
- 19:37:16 `bazel build ...:search` with a planted bug in `lower_bound` (`<=` for `<`): exit 1, goal `loop-low-preserved` refused, as expected.
- 19:37:19 `bazel build ...:search` with a planted bug in `find` (`!=` for `==`): exit 1, goals `returns-then-items-key-clause-hit` and `loop-i-preserved` refused, as expected.
- 19:37:22 `bazel build //build/agents/blind2/search:search` on the restored source: exit 0.

## Summary

- Attempts: 6 build invocations (1 `.dev`, 5 `bazel build`); the first real build passed, and 3 were deliberate bug plants that each failed.
- Hardest goals: none needed a handwritten answer. The default tactic (`auto, at_bound`) closed every goal once the loop invariants were given:
  `lower_bound` keeps `low ≤ high ≤ length`, `AllBelow key low` and `NoneBelow key high`, with measure `high - low`;
  `find` keeps `i ≤ length` and that no position below `i` holds `key`, with measure `length - i`.
- Algorithms: `lower_bound` is a binary search (O(log n)); `contains` is `lower_bound` plus one comparison (O(log n));
  `find` is a linear scan (O(n)). Its spec says the items needn't be sorted, so no algorithm can beat O(n) in the worst case,
  and making it O(log n) would require adding `requires IsSorted`, a stronger precondition, which I did not do.
- Changes to headers or specs: none. Only function bodies, `proofs/Invariants.antt` (new) and this log were written.
