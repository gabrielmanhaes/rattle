# Architecture crossover: one shared sort vs workload-specialized sorts

Question (H5): when implementations are cheap to generate and prove, do specialized implementations per workload beat
one shared abstraction, on runtime or on the cost of change, at equal correctness?

Setup: `build/crossover/WORKLOADS.md` (W1 1M random u32; W2 1M values < 256; W3 1M nearly sorted; W4 many 8-item
slices). One spec (`spec`, no dependencies; `spec_std` allows `//library/std`), `sort(items: &mut [u32])` with
`permutes` and `ascending`. Each implementation was written by a fresh agent from the spec and its workload alone
(claude-opus-5-5, harness default effort; the later change agents reported low or medium effort).

## Implementations (all proved)

| Package | Writer | Algorithm | follows vs spec | Agent time | Reported timing (agent's own harness) |
|---|---|---|---|---|---|
| impl_w1 | XW1 | LSD radix (std `Vec` buffer) | UNKNOWN (Vec imports allocator types into contracts) | — | 4.3 ms vs library 10.8 ms (W1) |
| impl_w1_nostd | XW1 | MSD radix, no deps | exit 0 | — | ~9.6 ms (W1) |
| impl_w2 | XW2 | counting sort, 256 buckets, 4-at-a-time scan | exit 0 | ~50 min | — |
| impl_w3 | XW3 | adaptive (runs + insertion), all inlined to pass follows | exit 0 | ~2.5 h | 1.25 ms vs 12 ms (W3) |
| impl_w4 | XW4 | 19-exchange sorting network for 8 items | exit 0 | ~25 min | ~6–7× library on 8 items |
| impl_shared | XShared | per input: insertion ≤20, counting if all < 256, library < 2048, else LSD radix | UNKNOWN (Vec) | ~70–75 min | W1 ~5, W2 ~0.4, W3 ~3.7, W4 ~8 ms |
| impl_shared_nostd | XShared | same without radix | exit 0 | (same) | W1 ~11, W2 ~0.4, W3 ~12.5, W4 ~8 ms |
| impl_dummy | (baseline) | library `sort_unstable` | exit 0 | first build | W1 ~11, W2 ~3.8, W3 ~12.8, W4 ~9.4 ms |

The timings above are the agents' own, from throwaway harnesses on a loaded machine; they are re-measured with one
harness (`build/crossover/run_bench.sh`, `-c opt`, median of 5) in the table below once the campaign stops loading
the machine.

## Changes (cost of change)

Global change G: sort into descending order (`spec_desc`, `spec_std_desc`). Local change L: W2's values are now below
4096.

| Change | Package | Agent (effort) | Builds | follows runs | Minutes | follows result | Approach |
|---|---|---|---|---|---|---|---|
| G | impl_shared_desc | XGShared (low) | 8 (5 failed) | 3 | ~35 | UNKNOWN (Vec) | old sort kept private, then `reverse()`; ordering restated inline to keep contracts identical; hand proof for the dispatch |
| G | impl_w1_desc | XGW1 (low) | 1 | 1 | ~6 | UNKNOWN (Vec) | radix on complemented digits; proofs unchanged but renames |
| G | impl_w2_desc | XGW2 (low) | 7 | 1 | ~15 | exit 0 | count at slot 255−x; fallback sort+reverse with two new lemmas |
| G | impl_w3_desc | XGW3 (low) | ~14 | 4 | ~45 | exit 0 | comparisons flipped in run detection and merge; fallback = private sort then hand-written in-place reversal with 5 new lemmas; three failed attempts to get past follows (public `Ascending` in specs, crate ghost import, private module with ghost import) |
| G | impl_w4_desc | XGW4 (low) | 3 | 2 | ~15 | exit 0 | exchange flipped; proof tables reused under a reversed order; ghost import moved into private module to pass follows |
| L | impl_shared_4096 | XLShared (medium) | 1 | 1 | ~5 | UNKNOWN (Vec) | bucket constant 256→4096 (code, invariants, proof name) |
| L | impl_w2_4096 | XLW2 (medium) | 1 | 1 | ~3–4 | exit 0 | same constant change |

## Runtime, one harness (`build/crossover/run_bench.sh`)

`bazel build -c opt`; each cell is the median of 5 whole-process runs minus the median of the same process that only
generates the data (`genN`), in ms for 10 rounds of 1M items (W1–W3, W5) or 2M calls on 8 items (W4). W5 is W2 after
the local change L (values below 4096). Every run's checksum agreed across all implementations and every result was
checked ascending. Measured 2026-12-19 on a 24-core machine shared with another user's GPU inference job (load ~4);
single-threaded, so absolute numbers are noisy at roughly ±10% [INFERENCE from the spread of the 5 runs, not
recorded]. Raw output: `research/phase2/experiment/crossover_bench.txt`.

| impl | W1 | W2 | W3 | W4 | W5 |
|---|---|---|---|---|---|
| dummy (library `sort_unstable`) | 159 | 51 | 163 | 88 | 74 |
| shared | 54 | 17 | 66 | 87 | 49 |
| shared_nostd | 161 | 14 | 162 | 87 | 75 |
| w1 | 63 | 58 | 131 | 111 | 60 |
| w1_nostd | 131 | 97 | 74 | 111 | 120 |
| w2 | 159 | **10** | 162 | 100 | 74 |
| w3 | 185 | 74 | **23** | 6707 | 100 |
| w4 | 162 | 50 | 162 | **18** | 76 |
| shared_4096 (after L) | **51** | 16 | 63 | 89 | 14 |
| w2_4096 (after L) | 160 | 11 | 160 | 481 | **11** |

## Reading

- **Specialized variants win on three of four workloads, at equal correctness** (all proved, same outputs): W2 10 vs
  17 ms for the shared dispatcher (1.7x), W3 23 vs 66 (2.9x), W4 18 vs 87 (4.8x). On W1 the shared one (54) beats the
  W1 specialist (63): its dispatcher picks the same algorithm, and the specialist adds nothing.
- **Specialists are fragile off their workload.** The W3 adaptive sort takes 6,707 ms on W4 (370x the W4 specialist);
  `w2_4096` takes 481 ms on W4. A shared implementation never loses badly anywhere (worst: 87 ms on W4, 1x library).
  Using a specialist where its workload assumption doesn't hold is a performance bug no contract here states.
- **Cost of change.** A global change (descending order) had to be made four times for the four specialists (~81
  agent minutes, ~25 builds) versus once for the shared one (~35 minutes, 8 builds); one specialist rewrite (XGW3)
  needed three failed attempts to get past follows. A local change (W2's range) cost the same either way (~3–5 minutes),
  and only the W2 specialist and the shared dispatcher needed it.
- **Tool friction specific to Rattle today:** follows compares what dependents read byte for byte, so `Vec` in a body
  (allocator types), a crate-level ghost import or a public spec helper gives UNKNOWN even with identical headers.
  Three of seven change outputs got UNKNOWN for this reason; agents inlined code to get exit 0.

H5 (specialized generated implementations beat a shared abstraction for some distributions): **supported within
scope** for runtime (3 of 4 workloads, 1.7–4.8x); the price is the global-change cost (~2.3x the agent minutes here)
and off-workload fragility, which the workload choice must guard.
