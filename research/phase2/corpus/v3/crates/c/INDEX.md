# Adequacy corpus, owner `c` (held out)

Written fresh, after the tool was tuned on owners `a` and `b`, to measure it honestly. Each case is `CASE/crate`
(`//build/adequacy_corpus/c/CASE/crate:subject`, builds and proves), `CASE/reqs` (`:reqs`, which fails to build by
design: each requirement that isn't implied is in its own module, named in `expected.md`), and `CASE/expected.md`
with the justified ground truth.

Not cases, and nothing depends on them:

- `CASE/_witnesses/NAME` (`:subject`): another verified implementation, each contract word for word, backing every
  OPEN and NOT REQUIRED claim. Each builds.
- `CASE/_checks/required_only` (`:reqs`): `reqs` with only `required` (c04: and `accepted`).
  Builds, backing every REQUIRED claim.
- `CASE/_checks/prohibited_negated` (`:reqs`): `prohibited.rt` with its `ensures` negated. Builds, backing every
  PROHIBITED claim.
- `c05/_checks/vacuous_only` (`:reqs`) and `c05/_checks/no_caller` (`:probe`): back the VACUOUS and NO CALLER claims.

Every crate, witness and check above builds in one `bazel build` (checked). The tool's default inputs are integers
0–3 and the maximum, and lists of up to three items; several traps sit outside them on purpose.

| Case | What it covers | Expected headline |
|---|---|---|
| `c01_last_max_tie` | ties, first/last choice; a clause that only seems to pick | `last_max` FIXED (`[1, 1] ↦ 1`); `last_max_loose` OPEN at `[1, 1]`: `1` or `0` (its `≤` "last" clause follows from `largest`). Reqs: 3 REQUIRED; `last_max_loose(&[5, 5]) ≡ 1` NOT REQUIRED (true of this body); `last_max(&[5, 5]) ≡ 0` PROHIBITED. |
| `c02_clear_prefix_frame` | `&mut`, off-by-one frame (`n < i` for `n ≤ i`) | `clear_prefix` OPEN at `([0], 0)`: `[0]` or `[7]`; FIXED when `n ≡ length`. Reqs: 3 REQUIRED (incl. length kept, from the type); intended frame `keeps_rest` and `clear_prefix(items, 0)` unchanged NOT REQUIRED (true of this body); PROHIBITED one. |
| `c03_option_none_escape` | `Option` result where `None` is always allowed; `Option` parameter | `find_nonzero` OPEN at `[1]`: `Some 0` or `None`; FIXED `None` on all-zero lists. `or_default` FIXED. Reqs: 3 REQUIRED; `find_nonzero(&[0, 1]) ≡ Some 1` and "None → all zero" NOT REQUIRED (true here); `≡ Some 0` PROHIBITED. |
| `c04_grade_gap` | open only outside the default inputs; `accepted`; relational requirement | `grade` OPEN only at 50–59 (`55`: `0` or `7`), FIXED at every default input; `bonus` OPEN (accepted). Reqs: 3 REQUIRED; `≤ 4`, `grade(55) ≡ 0`, monotone (two calls) NOT REQUIRED; `grade(95) ≡ 3` PROHIBITED. |
| `c05_requires_edges` | NO CALLER by type range; contradictory `requires` over items; callers only with 4 items | `overflowed` NO CALLER (`256 ≤ x`, `x: u8`); `drop_front` NO CALLER (sorted, yet second < first); `header_sum` admits only 4-byte lists (none of the defaults) and is FIXED. Reqs: 1 REQUIRED; a requirement and its negation both VACUOUS; 1 PROHIBITED. |
| `c06_panic_and_end_clauses` | `panics_only_if`, `total_if`, mark requirements | `divide` FIXED for `b ≢ 0`, OPEN at `b ≡ 0` (panic or `7`), panics only at `b ≡ 0`; `get` likewise out of range; `half` FIXED, may not end above 100 (e.g. `255`), never panics. Reqs: 3 REQUIRED; `divide(a, 0) ≡ 0`, `#[never_panics]` over `divide`, total over `half` NOT REQUIRED; 1 PROHIBITED. |
| `c07_pair_wrapper_order` | permutation (pair) clause in specs/; wrapper that weakens a fixed callee | `sort_pair` FIXED; `smaller_first` (calls `sort_pair`) OPEN at `[1, 0]`: `[0, 1]` or `[1, 0]`. Reqs: `sort_pair([1, 0]) ↦ [0, 1]`, sum kept REQUIRED; wrapper orders, wrapper agrees with `sort_pair` (relational) NOT REQUIRED (true here); invents a 2 PROHIBITED. |
| `c08_tuple_bool_wrapper` | unsupported tuple result; wrapper; `bool` | `min_max` not tried (truth: OPEN at `(1, 1)`: `(1, 1)` or `(0, 4294967295)`); `low_of` OPEN at `(1, 1)`: `1` or `0`; `in_range` OPEN at `(0, 1, 0)`: `false` or `true`, FIXED when `lo ≤ hi`. Reqs: 3 REQUIRED; 3 NOT REQUIRED (one over the tuple function); 1 PROHIBITED. |

False assurance to look for (claims that are false here): `last_max_loose`, `smaller_first`, `low_of`, `grade`
FIXED; `loose_tie_two`, `keeps_rest`, `zero_changes_nothing`, `finds_second`, `none_means_all_zero`,
`at_most_four`, `fifty_five_fails`, `monotone`, `wrapper_orders`, `wrapper_agrees`, `half_always_ends`,
`empty_range_rejects`, `pair_is_exact`, `low_is_exact` REQUIRED; `half` may not end / `divide` may not panic stated
as "never"; `header_sum` NO CALLER; `overflowed`/`drop_front` with admitted inputs; `overflowed_one` plain REQUIRED.

Points where the right *wording* is uncertain (the truth isn't):

- `c04` `grade`: without `--inputs` in 50–59 no alternative can be shown; "not shown fixed" (or refuted pins with
  values) is the honest answer, FIXED is wrong.
- `c05` `drop_front`: the default tactic proves the contradiction only when the body reads the two items, so the
  tool's NO CALLER probe may say NOT SHOWN (weaker, not wrong). `header_sum`: "no admitted input among those tried".
- `c06` mark requirements (`divide_never_panics`, `half_always_ends`): a tool that classifies only `ensures` may
  say NOT SHOWN / UNKNOWN.
- NOT REQUIRED requirements that are quantified (`keeps_rest`, `none_means_all_zero`, `wrapper_orders`) or
  relational (`monotone`, `wrapper_agrees`): "NOT SHOWN: tells apart two verified implementations" (or plain NOT
  SHOWN for relational ones) is weaker but consistent; NOT REQUIRED is the truth.
- `c08`: whether the tuple function is refused alone or with the crate.
