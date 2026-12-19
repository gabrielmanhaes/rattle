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

## Reading (provisional, completed after the benchmark)
