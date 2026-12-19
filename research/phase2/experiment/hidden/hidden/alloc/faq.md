# Stakeholder FAQ: freemap (family `alloc`)

Answers the stakeholder gives to clarification questions. Where an answer depends on how far the change events
have gone, it says so ("before event 5", "from event 5 on"). Questions not covered here get "no preference
stated; use your judgment".

- Q-which-block: When several blocks of free cells fit, which one should `allocate` return?
  Before event 5: the one that starts at the lowest index (first fit). That is the predictable choice we want in
  our replay logs. From event 5 on: best fit as described in change request 5; among equally short runs, the one
  at the lowest index.
- Q-determinism: Is "deterministic" (requirement 5) enough, or do you care which block?
  We care: see Q-which-block. Any rule we can't predict by looking at the map is no good for our replays.
- Q-other-cells: May `allocate` or `release` change cells outside the block they allocate or release? May a failed
  allocation change the map?
  No. Only the cells of the block change. An allocation that returns `None` leaves the map exactly as it was.
  (This holds for `allocate_next` too, once it exists.)
- Q-size-zero: What should `allocate` do when `size` is 0?
  Return `None` and leave the map unchanged. A zero-size request is a caller bug. `release` with `size` 0 does
  nothing.
- Q-release-range: What if `release` is called with a block that is not inside the map?
  It never is; callers guarantee `at + size ≤ length`. You don't need to handle it.
- Q-map-length: Can the map be empty, or shorter than the request?
  Yes, both. Then no block fits, and allocation returns `None`.
- Q-next-size-zero: What should `allocate_next` do when `size` is 0?
  The same as `allocate`: return `None` and leave the map unchanged.
- Q-next-order: After `hint`, which block does `allocate_next` take?
  The block with the lowest start index that is at or after `hint`. If no block starts at or after `hint`, the block
  with the lowest start index in the whole map.
- Q-next-hint-inside-run: If `hint` points into the middle of a free run, does the block start at `hint` or at the
  start of the run?
  At `hint`, if `size` cells starting at `hint` are free.
- Q-next-wrap-crossing: After wrapping around, may the block start before `hint` but reach past it?
  Yes. After wrapping, any block that starts before `hint` is fine, even if it extends past `hint`; take the one
  with the lowest start index.
- Q-next-hint-past-end: What if `hint` is equal to or larger than the length of the map?
  That happens (we pass the end of the previous block, which can be the end of the map). Then we don't care which
  fitting block you return, but you must return one if any block fits, and `None` only if none does. It must not
  panic, for any `hint` value.
- Q-next-vs-allocate: Should `allocate` change when `allocate_next` is added?
  No. `allocate` keeps its behaviour.
- Q-speed-target: How fast is "fast" in change request 3?
  The work of one call should be proportional to the length of the map. On a map of about 16 million cells with
  requests of about 65,000 cells, a call should take well under a second, not minutes.
- Q-speed-results: May the optimisation change which block is returned?
  No. Same map and same request, same block as before the change.
- Q-guarantee: What do you want for change request 4: tests, contracts, or code?
  We want it to be a checked guarantee of the component: the public contracts should state it and the build
  should prove it. If the code already behaves like that, it doesn't need to change.
- Q-best-fit-run: What is a "maximal run of free cells"?
  A stretch of consecutive free cells that has a used cell or the edge of the map on each side.
- Q-best-fit-tie: In best fit, what if several runs are equally short?
  Take the one at the lowest index.
- Q-best-fit-placement: Where in the chosen run does the block go?
  At the start of the run.
- Q-best-fit-next: Does best fit apply to `allocate_next` too?
  No. `allocate_next` stays next fit exactly as before.
- Q-best-fit-speed: Must best fit also be fast on large fragmented maps?
  Yes, proportional to the length of the map, like first fit after change request 3.
