# E3 blind replacer log (search)

Start: 19:14:16. Algorithm: binary search (lower_bound); contains and find call lower_bound and test the item at the returned position.

## Build attempts
- 19:14:34 `bazel run //build/agents/blind/search:search.dev` — 1 error (Scope: ◌×◌ import in Invariants.antt)
- 19:14:38 `bazel run //build/agents/blind/search:search.dev` — passed trial (no open goals)
- 19:14:42 `bazel build //build/agents/blind/search:search` — passed (exit 0)
- 19:14:48 `bazel build //build/agents/blind/search:search` with a deliberate bug (`items[mid] <= key`) — 1 error, as expected: `lower_bound` goal `loop-lo-preserved` open (mutation check, reverted)
- 19:14:54 `bazel build //build/agents/blind/search:search` with a deliberate bug in `contains` (`items[at] != key`) — 1 error, as expected: `contains` goal `returns` open (mutation check, reverted)
- 19:14:55 `bazel build //build/agents/blind/search:search` on the real code — passed (exit 0)

## Summary
- Total attempts: 6 (2 `.dev` runs, 4 `bazel build`; 2 of the builds were deliberate mutation checks). Real failures: 1 (an import error in my own Invariants.antt).
- Wall time: 19:14:16 → 19:14:57, under 1 minute.
- Algorithm: `lower_bound` is a half-open binary search (`lo`, `hi`, `mid = lo + (hi - lo) / 2`) with the invariant
  `lo ≤ hi ≤ length items × AllBelow items key lo × NoneBelow items key hi` and measure `hi - lo`.
  `contains` and `find` call `lower_bound` and test the item at the returned position (O(log n)).
- Hardest goals: none. With the invariant above, the default tactic (`auto, at_bound`) closed every goal, including
  `contains`'s `↔` and `find`'s `miss`, which need sortedness to show that the lower bound's item equals `key` when `key` is present.
- Human-style lemmas written: none. Only `proofs/Invariants.antt` (one loop invariant and measure) was added.
- Contracts: not tempted to change any; they were adequate as written. Mutation checks confirmed the contracts reject a wrong comparison in `lower_bound` and a wrong test in `contains`.
