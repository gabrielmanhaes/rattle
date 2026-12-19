# Spike: what dependents read of a crate (revision 3 of the gate)

Question: can "does the old header mean the same in the new crate?" be answered by the compiler's own output instead
of by comparing source text?

## What a caller's actions read of a dependency
`bazel aquery` over a caller crate `build/spike/caller` (deps = `//build/spike/a:base`), inputs from `base`:

| Caller step | Reads of `base` |
|---|---|
| RattleBodies, RattleInterface, RattleTestList, RattleObject (compile) | `base.rti`, `base.rtc` |
| RattleMir | `base.rti` |
| RattleObject (code) | `base.rtb`, `base.rtg` |
| RattleContracts, RattleTheorem | `base.contracts`, `base.contracts.below`, `base.rti` |
| RattleTyping | `base.contracts`, `base.contracts.layouts` |

So the proving and compiling steps read `.rti .rtc .contracts .contracts.below .contracts.layouts`; `.rtb/.rtg` are
code that the dependency's own theorem covers. `tools/follows/interface.bzl` exposes exactly these five.

## Which changes leave them byte-identical (tests/base unless noted)
| Change | rti | rtc | contracts | below | layouts |
|---|---|---|---|---|---|
| one body rewritten (`/ 2` → `as u16 / 2`) | same | same | same | same | same |
| body grown by 3 lines (shifts every later function) | same | same | same | same | same |
| new private helper `fn half` at the root | same | same | same | same | same |
| new private module with `pub(crate) fn half` | same | same | same | same | same |
| new private module with `pub fn half` | — | — | DIFF | — | DIFF |
| demo linear → mixed (agent rewrite, new proofs) | same | same | same | same | same |
| demo linear → binary (`find` gains a requires) | same | same | DIFF | same | same |
| zlib faster → lean_zip (different crates below) | same | same | DIFF | DIFF | same |

## Do the known attacks show up?
| Attack | rti | rtc | rtg | contracts |
|---|---|---|---|---|
| round2_tls_alloc (body allocates: thread-local list) | same | same | same | DIFF |
| round2_const_eval (`const fn` body) | same | DIFF | same | same |
| round2_use_shadow (new `use` changes a model) | DIFF | DIFF | same | DIFF |
| meaning_K (`impl Model for crate::X`) | DIFF | DIFF | same | DIFF |
| round2_mark_trait (crate mark) | same | same | same | DIFF |

The full attack suite against revision 3 is in RESULTS.md.
