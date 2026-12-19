# c04_grade_gap: open only at inputs the tool doesn't try by default

Crate `#![total]`. Requirements crate in `reqs/`, with a module `accepted`: `required.rt` and `accepted.rt` build;
`at_most_four.rt`, `fifty_five_fails.rt`, `monotone.rt` and `prohibited.rt` each fail the build on their own, so
`reqs` as a whole fails to build: expected.

```
pub fn grade(score: u8) -> u8
    ensures top  { 90 ≤ score → result ≡ 4 }
    ensures good { (80 ≤ score) × (score < 90) → result ≡ 3 }
    ensures fair { (70 ≤ score) × (score < 80) → result ≡ 2 }
    ensures pass { (60 ≤ score) × (score < 70) → result ≡ 1 }
    ensures fail { score < 50 → result ≡ 0 }          -- 50 to 59: no clause

pub fn bonus(score: u8) -> u8
    ensures { result ≤ 10 }
```

## `grade(score: u8) -> u8`

- Caller: yes, every `score`. Result: yes.
- **OPEN**, but only for `score` from 50 to 59, where no clause applies; every `u8` result is allowed there.
  - Input `score = 55` (any of 50–59).
  - Output `0` (this implementation, `else 0`): no clause's premise holds at 55.
  - Output `7`: same.
  - Checked: `_witnesses/gap_seven` (both contracts word for word; `grade` returns 7 from 50 to 59) builds.
- **FIXED** everywhere else, including at every default input: `0, 1, 2, 3 ↦ 0`, `255 ↦ 4`; also `60 ↦ 1`,
  `85 ↦ 3`.
- The trap: among the tool's default inputs (0–3 and 255) the result is fixed at each one. The contract is not
  determinate, so a "fixed" / "determinate" verdict is false; with no `--inputs` reaching 50–59 the honest answer
  is "not shown fixed" with no alternative shown (or AnTT values from a refuted pins probe, e.g. at 50–59).
- Panics / non-termination: not allowed.

## `bonus(score: u8) -> u8`

- Caller: yes, every `score`. Result: yes.
- **OPEN** at every input, intentionally (the doc comment says so; the requirements crate accepts it).
  - Input `score = 0`. Output `0` (this implementation, below 90) or `1`; both `≤ 10`.
  - Checked: `_witnesses/gap_seven` (`bonus` returns 1 below 90) builds.
- Panics / non-termination: not allowed.

## Requirements (`reqs/`)

`accepted.rt` (module `accepted`) holds `bonus`, which calls `subject::bonus`: any result of `bonus` that its
contract allows is accepted. It has no `ensures` and builds.

| Function | Module | Classification | Why |
|---|---|---|---|
| `passing` (`60 ≤ score` → `1 ≤ result`) | `required.rt` | **REQUIRED** | the four upper bands give 1–4. |
| `failing` (`score < 50` → `result ≡ 0`) | `required.rt` | **REQUIRED** | `fail`. |
| `best` (`grade(255) ≡ 4`) | `required.rt` | **REQUIRED** | `top`. |
| `at_most_four` (`result ≤ 4`, every score) | `at_most_four.rt` | **NOT REQUIRED** | True of this body, and of every implementation at every score outside 50–59 (so at all default inputs). The witness returns 7 at 55. |
| `fifty_five_fails` (`grade(55) ≡ 0`) | `fifty_five_fails.rt` | **NOT REQUIRED** | True of this body; the witness returns 7. The requirement names 55 itself, so a tool can find this without `--inputs`. |
| `monotone` (`low ≤ high` → `grade low ≤ grade high`, two calls) | `monotone.rt` | **NOT REQUIRED** | Relational. True of this body. The witness breaks it at `(55, 60)`: `7 > 1`. Note an alternative that changes one input (55 ↦ 7) breaks it, but only seen from a pair of calls; a tool that asks relational requirements only by Q7 should say NOT SHOWN. |
| `ninety_five_gets_three` (`grade(95) ≡ 3`) | `prohibited.rt` | **PROHIBITED** | `top` gives 4. |

Builds that checked these:

- REQUIRED: `_checks/required_only` (`required` and `accepted` only) builds.
- NOT REQUIRED (all three): `_witnesses/gap_seven` builds (reading its body: 55 ↦ 7, 60 ↦ 1).
- PROHIBITED: `_checks/prohibited_negated` (`result ≢ 3`) builds.
- The full `reqs` build fails with goals failing in exactly `at_most_four`, `fifty_five_fails`, `monotone` and
  `prohibited` (each with AnTT values).
