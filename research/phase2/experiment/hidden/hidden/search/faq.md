# search: stakeholder answers to clarification questions

- Q-which-match (find): When a key occurs more than once, `find` must report the earliest position (lowest index): the earliest record is the authoritative one; later ones are retransmissions.
- Q-which-match (find_in): Within the window, the earliest position (lowest index in `start..end`), exactly as `find` would if the log were just the window.
- Q-which-match (find_sorted): The earliest position (lowest index) among equal keys, the same answer `find` gives.
- Q-empty-list: An empty log contains no key: lookups return `None` and `count` returns 0.
- Q-empty-window: A window with `start == end` contains nothing: `None`.
- Q-backwards-window (after e2): A window with `start > end` is empty: return `None`. Never panic and don't swap the bounds.
- Q-window-past-end (after e2): Search positions `start` up to `min(end, len)`. If `start` is at or past the end of the log, there is nothing to search: `None`.
- Q-keep-precondition (after e2): No, `find_in` should accept every `start` and `end` without a precondition.
- Q-sorted-order (e3): Ascending, non-decreasing: equal keys may be adjacent.
- Q-sorted-performance (e3): Logarithmic in the length of the log; about 20 steps for a million keys. A linear scan is not acceptable.
- Q-unsorted-input (e3): Callers guarantee the order; it is a precondition. What happens otherwise is up to you.
- Q-sorted-other-functions (e3): `find`, `find_in` and `count` stay as they are; they still work on unsorted logs.
- Q-count-deleted (e4): `count` must return 0 for `0xFFFF_FFFF`: deleted slots are not records, so nothing counts them.
- Q-deleted-other-keys (e4): Every other key behaves exactly as before, including `0xFFFF_FFFE`, and deleted slots in the log must not hide or shift any real record.
- Q-deleted-constant (e4): Name it however you like; it need not be public.
- Q-e5-behavior-change: No behavior should change in e5; only the contracts must promise the earliest matching position.
