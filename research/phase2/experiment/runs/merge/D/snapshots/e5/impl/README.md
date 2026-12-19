# merge: what the contracts can't say

- `merge` and `intersect` never allocate: they write only into the caller's `out`. They use constant stack,
  whatever the lengths: no recursion over the lists.
- `is_sorted` takes time linear in `xs.len()`.
- `merge` takes time linear in `a.len() + b.len()`.
- `intersect` must be fast when one list is much shorter than the other (tens of ids against millions). Let `s`
  be the length of the shorter of `a` and `b`, and `l` that of the longer. `intersect` takes time
  O(s · (1 + log₂(1 + l / s))) at most, which is both:
  - O(s · log l) for skewed inputs: it must not walk the whole long list, for example by searching it (with a
    galloping or binary search) for each item of the short one, from where the last search ended; and
  - O(s + l) for lists of similar length, with a constant factor that is not noticeably worse than a plain
    linear walk of both lists.

  This holds whether or not ids repeat within a list.

  Which list is the shorter one must not matter: `intersect(a, b, ..)` and `intersect(b, a, ..)` are equally fast.
  The time does not depend on `out.len()` beyond the items written.
