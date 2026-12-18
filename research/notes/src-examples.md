# Verified examples, implementation variants, and demo candidates

Scope: how the repo expresses "one spec, many implementations" today, what does and does not check that variants keep the same contract, the friction involved, and which in-repo functions make good demos for (A) semantic diff and (B) disposable implementations. All paths are relative to `/home/gabriel/rattle`. Upstream: `3237c1496 Initial release`. I built and ran nothing. Every claim about a failure mode comes from the repo's own negative tests (`variants.sh`), or is marked [INFERENCE].

Sizes are `cat | wc -l` over `src/*.rt`, `specs/*.antt` and `proofs/*.antt`, following symlinks. They include comments and blank lines.

---

## 1. zlib: three variants of one codec

### 1.1 Layout and selection

- `rattle/examples/zlib/BUILD.bazel:8-36` defines `choice(name = "variant", values = ["faster","lean-zip","assembly"])`, two `config_setting`s (`lean_zip`, `assembly`), and `alias(name = "codec", actual = select({...}))`. The default is `variants/faster:codec`.
  - `rattle/bazel/choice.bzl:13`: "The first value is the default". An unknown value fails at analysis (`choice.bzl:8-9`).
- Each variant is a separate `rattle_library(name = "codec", ...)`, so all three crates are named `codec`:
  - `variants/faster/BUILD.bazel` and `variants/assembly/BUILD.bazel` depend on `common`, `deflate`, `inflate` and `std`.
  - `variants/lean_zip/BUILD.bazel` depends on `common`, `std`, `third_party/lean-zip/lean_deflate` and `lean_inflate`.
- The only consumers of `//examples/zlib:codec` are `zip/BUILD.bazel:9` and `benchmark/drivers/rattle/BUILD.bazel:14`. `zip/src/lib.rt:9,12` does `use codec::{deflate, inflate}`.
- The `assembly` variant also flips `PROCESSOR` (`examples/zlib/processor.bzl:6-9`) for every crate that loads it: blocks, deflate, compress, decompress, the driver, and `third_party/adler2/checksum/BUILD.bazel:10`. Choosing a variant is therefore a whole-configuration switch, not a single-crate swap.
- No test or CI target builds all three variants. The only loop over them is `examples/zlib/benchmark/run.sh:13-17` (`for variant in lean-zip faster assembly; do bazel build --define=variant=$variant ...`). The repo has no CI config. Without `--define`, only `faster` is ever proved.

### 1.2 Where the contract lives: shared predicates, duplicated text

`common/specs/Claims.antt:15-33` defines the shared predicates once: `Deflates`, `deflate_bound`, `Deflated` and `Inflates` (all `abbrev pub`). They are re-exported by:
- `deflate/specs/Lib.antt:11` and `third_party/lean-zip/lean_deflate/specs/Lib.antt:4`: `pub from Rattle.common.specs.Claims use Deflated, Deflates, deflate_bound`.
- `inflate/specs/Lib.antt:9` and `lean_inflate/specs/Lib.antt:9`: `... use Inflates`.

The clause text, however, is copied into seven places:

| Where | Header |
|---|---|
| `variants/{faster,assembly}/src/lib.rt:13-15`, `variants/lean_zip/src/lib.rt:12-14` | `pub fn deflate(data: &[u8], level: u8, out: &mut [u8]) -> usize requires { deflate_bound (length data.now) ≤ length out.old } ensures { Deflated data.now out.new result }` |
| same files, `:20-21` / `:19-20` | `pub fn inflate(input: &[u8], out: &mut [u8]) -> Result<(usize, usize), Error> ensures { Inflates input.now out.new result }` |
| `deflate/src/lib.rt:161-163` | same, with an extra `kernels: Kernels` parameter and `specs.` prefixes |
| `third_party/lean-zip/lean_deflate/src/lib.rt:113-115` | same as the variant (`specs.` prefixes) |
| `inflate/src/lib.rt:92-93`, `third_party/lean-zip/lean_inflate/src/lib.rt:87-88` | same `Inflates` ensures |

- Each variant imports the predicates with `ghost { from Rattle.common.specs.Claims use Deflated, Inflates, deflate_bound };` (`variants/faster/src/lib.rt:11`).
- The variant bodies are one-line delegations. `faster` and `assembly` differ only in `Kernels::None` vs `Kernels::Avx512` (`variants/faster/src/lib.rt:17` vs `variants/assembly/src/lib.rt:17`).
- Each variant has its own `proofs/Lib.antt`, and the three files are byte-identical (15 lines). They answer the refinement goals between the variant's contract and its callee's:
  ```antt
  pub deflate-deflate-requires : needs.deflate-deflate-requires-goal
  deflate-deflate-requires known = known.requires
  pub deflate-returns : needs.deflate-returns-goal
  deflate-returns known = rw known.end-out known.deflate.ensures.value
  pub inflate-returns : needs.inflate-returns-goal
  inflate-returns known = rw known.end-out known.inflate.ensures.value
  ```
  (`variants/faster/proofs/Lib.antt:8-15`). The variant's `requires` is passed through literally to discharge the callee's, and the callee's `ensures` is rewritten into the variant's.
- The README claims these contracts are "defined once in `common/specs/Claims.antt`" and that "Each implementation declares these two functions with the same contracts" (`examples/zlib/README.md`, section "Three Implementations"). Only the predicates are defined once. Nothing compares the headers.

### 1.3 What enforces "same contract"? Only the consumer's proofs

The compiler pipeline makes callers see only callee contracts:
- Per crate, the steps are `interface` → `codegen-interface` → `contracts` → `theorem` → `typing` → `verdict`. The `theorem` step reads the dependencies' `--contracts` files plus the crate's own proofs (`rattle/tests/programs/variants.sh:93-113`, `build_crate`).
- So `zip`'s proofs consume whatever contract the selected `codec` crate declares. `zip/proofs/Lib.antt:14-56` uses `known.deflate-len.ensures.value.0` (the `Deflates` half of `Deflated`) and `known.inflate-len.ensures.value`.
- `zip/proofs/Streams.antt:7` imports `Deflates` and `Inflates` from `Claims` directly. The default tactic discharges the rest (for example `compress`'s `ensures short` uses the `n ≤ deflate_bound` half) [INFERENCE: there is no hand answer for `compress-returns-clause-short` in `zip/proofs/Lib.antt`, so the tactic must close it].

What happens if a variant edits its contract (all [INFERENCE] unless cited; derived from the pipeline above and the repo's analogous negative tests):

| Edit in `variants/X/src/lib.rt` | Variant crate | Where the failure appears |
|---|---|---|
| Weakens `ensures`, e.g. drops `Deflated`'s bound or replaces it with `⊤` | Still proves: a weaker post is implied by the callee's | `zip`'s `theorem` step, at the zip goal that used the dropped part (for example the `compress-returns-clause-short` goal or `compress-returns-clause-decodes`), with "the goal fails". Analogue: `variants.sh:520` `fails separate/c "weakening best's contract" separate/b/proofs 'the goal fails' score-ensures-as-written`. The failure is reported in the **caller's** proofs directory. |
| Weakens a part that **no consumer uses** (e.g. `n.1 ≤ length input` in `Inflates`, if zip never needs it) | Proves | **Nothing fails.** The weakening is invisible to the build. zip does slice `&body[used..]` (`zip/src/lib.rt:59`), so this particular bound is probably needed, but nothing guarantees that every conjunct is consumed. |
| Strengthens `requires`, e.g. `deflate_bound n + 1 ≤ length out.old` | `deflate-deflate-requires` still proves (stronger implies weaker) | `zip`'s call-site requires goal for `deflate` in `compress`. |
| Weakens `requires` (accepts more inputs) | Fails in the variant's own proof `deflate-deflate-requires`, because `known.requires` no longer implies the callee's requires | The variant crate. |
| Strengthens `ensures` beyond the callee's | Fails at the variant's `deflate-returns` | The variant crate. |
| Drops `#![total]` | Proves | `zip` (`#![total]`, `zip/src/lib.rt:7`) cannot discharge the callee's termination. Analogue: `variants.sh:241` `fails quadratic "claiming to end, when its callees' contracts don't" 'missing field' root-ends`. |
| Edits `Claims.antt` (e.g. `deflate_bound`) | Changes every variant, `deflate`, `inflate`, `lean_*` and zip's view at once | Only where a proof breaks. A change that keeps every proof valid (e.g. a weaker `Deflated` that zip doesn't need) passes silently. |
| Variant-only change while another variant is selected | Not built | **Nothing.** Only the selected variant is analysed (`select`). |

Conclusions:
- There is no "interface" artifact. The contract of `codec` is whatever the selected crate says. Equality across variants is a convention.
- The only checks are **Liskov-style uses by consumers** (zip → compress/decompress/round_trip), and only for the selected variant.
- Top-level claims are pinned by `proofs/Guarantee.antt` in `compress`, `decompress` and `round_trip` (e.g. `examples/zlib/compress/proofs/Guarantee.antt`: `its_claim : main-guarantee ≡ λ _. record {...}` with `its_claim = refl`). They pin **the shape of `main`'s claim**, which names `decode` and `stored_size` by reference. [INFERENCE] Because `refl` compares the same constants on both sides, a redefinition of `Rattle.format.specs.Zlib.decode` would not break `its_claim`; it would break only the proofs that relate code to `decode`.

### 1.4 Sizes (lines)

| Crate | src .rt | specs .antt | proofs .antt |
|---|---|---|---|
| `examples/zlib/format` (reference decoder, twins) | 555 | 488 | 2160 |
| `examples/zlib/lemmas` | 4 | 4391 | 279 |
| `examples/zlib/common` | 647 | 588 | 989 |
| `examples/zlib/bytes` | 178 | 17 | 293 |
| `examples/zlib/blocks` | 2329 | 479 | 5045 |
| `examples/zlib/deflate` (faster encoder, asm kernels) | 2286 | 145 | 1750 |
| `examples/zlib/inflate` (faster decoder) | 1015 | 314 | 2307 |
| `examples/zlib/zip` (top theorem) | 90 | 0 | 178 |
| `examples/zlib/variants/{faster,assembly,lean_zip}` | 24 / 24 / 23 | 0 | 15 each |
| `examples/zlib/compress`, `decompress`, `cli`, `round_trip` | 43, 58, 65, 45 | 16, 0, 68, 0 | 55, 77, 225, 55 |
| `third_party/lean-zip/lean_deflate` / `lean_inflate` / `lean_matches` / `lean_blocks` / `lean_optimal` | 358 / 679 / 322 / 1391 / 466 | — | 48 / 1331 / 76 / (2421 antt total) / (96 antt total) |
| `third_party/adler2/checksum` (blocked + AVX-512 Adler-32) | 156 | 38 | 494 |
| All of `examples/zlib` | 7493 .rt | | 19976 .antt total |
| All of `third_party/lean-zip` | 3216 .rt | | 4255 .antt total |

So a variant swap is about 40 lines of glue over thousands of lines of implementation proof. The proof that the glue is right is three one-liners.

---

## 2. The other examples

### 2.1 `examples/exprc`: a compiler with twins

- The semantics is an interpreter in Rattle (`src/expr.rt`, `src/lib.rt`). Contracts reference AnTT **twins** in `specs/Twins.antt`, e.g. `pub fn eval(&self) -> u64 ensures { word result ≡ twin.eval self.now }`. The top theorem is `pub fn compile(expr: Expr) -> Vec<u8> ensures { Prints result (twin.interpret expr) }` (`examples/exprc/README.md`, "The Top-Level Theorem").
- How twins are checked: the twin is not trusted. `interpret`'s contract `result ≡ twin.interpret expr.now` forces Rattle and the twin to agree, so a twin that disagrees fails `interpret`'s proof (README, "Connecting Rattle to AnTT"). The README admits that "this duplication is a little ugly".
- Decomposition is purely contract-based: `evaluate` (`ensures { Computes result (twin.eval expr) }`) and `link` (`ensures { (value : U64) → Computes body.now value → Prints result (line value) }`). "A caller only sees the contracts of the functions it calls" (README, "Structure of the Proof").
- There is no reference/optimized pair.
- Sizes: src 712, specs 513, proofs 3573, plus a `logic/` AnTT library of 3430 lines.
- Trusted reading list: `src/lib.rt`, `src/expr.rt`, `specs/Process.antt` (README, "What is Trusted").
- Relevance to A: a twin change must be co-checked with the Rattle function it mirrors. A twin is a spec helper whose meaning is pinned **only** by the `≡ twin.x` contract of the Rattle reference.

### 2.2 `examples/ray_tracer`: two implementations with **different** contracts

- `plain/src/lib.rt:37-41`: `pub fn render<level l>(scene: &Scene) -> Vec<Color> ... ensures { result ∈ picture (1 ÷ 1_000_000_000) lines scene.now }`, with crate `#![total]` (`plain/src/lib.rt:11`).
- `fast/src/lib.rt:54-59`: `ensures { result ∈ picture (3 ÷ 100_000) net scene.now }` plus `total_if { 100 < this-call.lock_limit }`, also `#![total]` (`fast/src/lib.rt:11`).
- The tolerance differs and so does the sampling `Pattern`:
  - `lines` is a **crate-local spec** (`ghost { from Rattle.plain.specs.Lines use lines }`, `plain/src/lib.rt:26`).
  - `net` is `Rattle.fast.specs.Net` (`fast/src/lib.rt:44`).
  - `picture` is defined at `optics/specs/Picture.antt:51` (`unfoldable pub picture : (tolerance : ℝ) → Pattern → Scene → May (List Color)`).
- These two contracts are **not textually comparable**. Neither implies the other without a theorem about `picture`'s monotonicity in tolerance and pattern [INFERENCE]. This is the canonical "unknown / incomparable" case for A.
- They also differ in termination conditions: `fast` adds `total_if`, a liveness precondition (lock limit) that `plain` lacks.
- Selection: `--define=kernel=avx2|avx512` selects `width`/`machine` crates (`examples/ray_tracer/BUILD.bazel:6-40`), the same `choice`+`select` pattern as zlib. `demo` depends on both `fast` and `plain`, and `claim` only on `fast` (`claim/BUILD.bazel:15`, `claim/src/main.rt:31`).
- `kernel/src/reference.rt:1-4`: "The same steps in Rattle. An unproved build runs these in place of the machine code." So each `asm fn` has a Rattle body plus machine code, both proved against one twin (zlib README, "Inline Assembly").
- Spec-validation practice: `theorems/` (specs 186, proofs 958) proves properties **of the spec** (e.g. that ray-sphere intersection at ε = 0 is the textbook formula) "to build trust in the specification" (README, "Checking the Specification"). This is a precedent for checking that a spec is not vacuous.
- Sizes: `fast` 3486 / 2227 / 8221; `plain` 609 / 268 / 1138; `equation` 26 / 338 / 7219; `lemmas` specs 2048; `kernel` 653 / 325 / 397; `optics` 68 / 339 / 0. This example is far too expensive for a demo.

### 2.3 `examples/rounding`

- Seventeen correctly-rounded `f32` functions. The claim is in `specs/Lib.antt`, the code in `src/lib.rt`, and the proofs in many files (`README.md`).
- Proving runs a search in AnTT ("two or three minutes of processor time", `examples/rounding/README.md:19`).
- "A change to one of core's `f64` models reruns the searches, and may change the misses" (README:22). This is a spec dependency **outside the crate** (core's float models) that silently changes what the proof must establish.
- There is no variant pair. Not a demo candidate (expensive, floats).

### 2.4 `examples/chunks`

- `each_chunk<T, F>(items: &mut [T], size: usize, work: &F)` has `requires has_size { 0 < size }`, `requires is_ready { specs.AllReady (F-Fn.pre work.now) 0 size items.old }`, `ensures { specs.AllDone (λ it. F-Fn.post work.now it tt) 0 size items }` and a `panics_only_if` clause (`examples/chunks/src/lib.rt:10-17`). It is implemented by divide-and-conquer over `thread::join` (`between`, lines 26-52).
- `number_rows(pixels, width)` (`#[never_panics]`, `requires { 0 < width }`, `ensures { (i : ℕ) → i < length pixels.old → specs.get_or pixels.new i 0 ≡ i / width }`, lines 55-64) is a client. Its contract does not mention parallelism, so a **sequential rewrite of `number_rows` under the same contract** is a natural B demo.
- Not proved to end (`examples/chunks/README.md`). Small crate.

---

## 3. Traits as the authoritative spec for many implementations

### 3.1 The rule: impls cannot add or change clauses

- `rattle/compiler/proving/statements/README.md:195`: "A method's clauses are its trait's, and an impl adds only when it ends and what it does."
- The error is `rattle/compiler/proving/statements/src/error.rt:201`: "an impl's method takes its `ghost`, `requires` and `ensures` clauses from its trait".
- `skills/rattle/SKILL.md:218`: "An impl can't add clauses. Put them on the trait, over a `ghost` member."

So a trait **is** a frozen spec in the sense B needs. Every impl is checked against the trait's `requires`/`ensures`, and the goals are named `...-ensures-as-written`, e.g. `score-ensures-as-written` in `variants.sh:520`.

What an impl **does** choose (the degrees of freedom left to the implementer, which a replacement checker must surface):
1. **Ghost members (abstraction functions).** For example `tests/programs/orders/sorted/src/lib.rt:12-26`:
   ```rattle
   pub trait Key { ghost key_of: { Self → ℕ }; fn key(&self) -> u8 ensures { result ≡ key_of self.now }; }
   impl Key for Point { ghost key_of = { λ _. 0 }; fn key(&self) -> u8 { 0 } }
   ```
   The default impl picks the degenerate model `λ _. 0` and satisfies the trait trivially. **Ghost choice can make a trait contract vacuous for that impl.**
2. **Termination and panics.** An impl's method may add `total_if` / `panics_only_if` / marks. Examples: `tests/programs/separate/b/src/lib.rt` (`impl<T: Score> Score for Pair<T>`, `total_if {...}`, `panics_only_if {...}`) and README:195 ("when it ends and what it does"). `#[unconfined]` "belongs on the impl's method that needs it" (statements/README.md:200).
3. **Law ghost members (proof obligations).** E.g. `core`'s `PartialEq` has `ghost laws: { specs.cmp.IsPartialEquivalence eq }`, and `Ord` has `ghost total: { specs.cmp.IsTotalOrder cmp }` plus `matches_partial_cmp` and `matches_eq` (`rattle/library/core/src/cmp.rt:124,158,164,225-227`; the module doc at `cmp.rt:3` reads "Each impl owes the function that its method computes, and that function's laws").
   - Impls discharge laws in `proofs/Impls.antt`, e.g. `rattle/tests/dialect/earliest/proofs/Impls.antt:9-30` (`impl-Ord-for-Job-total = laws.total_on ...`).
   - The model functions go in `specs/Impls.antt` (`earliest/specs/Impls.antt`: `abbrev pub impl-Ord-for-Job-cmp : Job → Job → cmp.Ordering`).
   - Laws are the mechanism for making ghost-member choices non-vacuous: the trait can demand properties of the abstraction function.

### 3.2 Named impls (several impls of one trait for one type)

- `rattle/tests/programs/orders/README.md`: `pub impl Ord for Point as ByX { .. }`. Any module of any crate may add named impls.
- A type opts into holding its impl with `#[keyed_by(Ord)]` (e.g. `Pair<T: Key>` in `orders/sorted/src/lib.rt:29-34`), which makes `Pair<ByX>` and `Pair<Point>` different types.
- `orders/app/src/main.rt` builds three orders from three crates (`across::ByX`, `Reversed<up::ByY>`, default). `orders/up/src/lib.rt:8-22` shows `pub impl<T: Key> Key for T as Reversed { ghost key_of = { λ it. 255 - T-Key.key_of it }; ... }`.
- Negative tests: `orders/errors/*.rt` + `*.stderr`, driven by `errors_test` (`orders/errors/BUILD.bazel`).
- `Pair::new` and `gap` (`sorted/src/lib.rt:36-55`) are "proved once for any order". Generic code over a trait bound is verified once against the trait's contract and reused for every impl.

### 3.3 Hidden implementations behind `impl Trait`

- `tests/programs/impl_trait/cards/src/lib.rt:45-49`: `pub fn worth(rank: u8) -> impl Score + Drop ensures { result-Score.value result ≡ rank } { Card { rank } }`.
- The README index (`rattle/tests/programs/README.md`): "`impl_trait` shows that a caller's proof needs no edit when the type behind an `impl Trait` changes."
- Negative tests (`variants.sh:1148-1158`, `check_impl_trait`):

  | Edit | Result |
  |---|---|
  | Swap `Card { rank }` → `(0u64, rank)` | proves ("returning another type") |
  | Delete the `ensures` | fails in `impl_trait/game` ("relying on the hidden type") |
  | A false claim about the hidden impl (`result-Suit.size ≡ 14`) | fails in `impl_trait/cards` |

  This is the cleanest existing "replace the implementation, the spec stays" mechanism.

### 3.4 Trait-spec weakening is caught by callers

`variants.sh:597-598`: edit `ensures { result ≤ 8 }` → `≤ 9` in `trait Shape::sides` (`tests/programs/shapes/shape/src/lib.rt:7-8`). The result is `fails shapes/app "claiming more of a clone than its trait ensures" twin_sides`, because `twin_sides` (`lib.rt:16-17`) relies on the bound.

### 3.5 Limits of traits as a "spec authority"

- An impl may still differ in termination, panics and `#[unconfined]`, so these must be diffed per impl.
- Ghost members chosen per impl can make the contract vacuous unless the trait adds `laws`.
- `THREAT_MODEL_DETAILS.md:126`: "A trait's clauses use the trait's names for the parameters, even if an impl swaps them."
- `THREAT_MODEL_DETAILS.md:129`: "A mark on a trait's default body doesn't bind an impl that overrides it."
- An impl for `str` or `[T]` "needn't meet its trait's supertraits ..." (THREAT_MODEL_DETAILS.md, same list).
- A trait method's contract is per method. There is no "module signature" covering free functions such as zlib's `deflate`/`inflate`. To use a trait for zlib-style codecs, one would write `trait Codec { fn deflate(...) requires ... ensures ...; }` with a unit-struct impl per variant [INFERENCE: no example in the repo does this for free functions; zlib uses crate-name aliasing instead].
- An `asm fn` is another built-in "two implementations, one contract" form: the machine code and the Rattle body are both checked against the one contract or twin (zlib README "Inline Assembly"; `third_party/adler2/checksum/src/lib.rt:51-141`).

---

## 4. Demo candidates

Cost notes:
- Each crate depends on `//library/std`, whose proof is done once and cached. "The first build checks the logic and standard library, which takes about 5 minutes on 12 cores" (`rattle/README.md:38`).
- For a small crate, `.dev` "takes seconds" (`skills/rattle/SKILL.md:16`).
- The estimates below are [INFERENCE] from line counts.

### (a) A complete algorithm rewrite under a fixed spec

**A1. Adler-32: reference loop vs. blocked + AVX-512 (best fit).**

The reference is `rattle/examples/zlib/format/src/adler32.rt:8-17`:
```rattle
pub fn adler32(bytes: &[u8]) -> u32
    ensures { result ≡ twin.adler32 bytes.now }
{ let (mut s1, mut s2) = (1, 0); for &byte in bytes { s1 = (s1 + byte as u32) % 65521; s2 = (s2 + s1) % 65521; } s2 * 65536 + s1 }
```
- Spec: `format/specs/Adler32.antt` (`abbrev pub step`, `unfoldable pub adler32 bytes = let sums = foldl step (1, 0) bytes in sums.1 * 2 ^ 16 + sums.0`).
- Proof: `format/proofs/Adler32.antt` (15 lines) plus `format/proofs/Invariants/Adler32.antt` (18 lines, loop invariant `foldl step (now.s1, now.s2) now.byte-iterator ≡ foldl step (1, 0) now.bytes.now`).

The rewrite is `rattle/third_party/adler2/checksum/src/lib.rt:143-156`, with the same contract: `pub fn adler32(bytes: &[u8]) -> u32 ensures { result ≡ specs.adler32 bytes.now }`, where `specs.adler32` is re-exported from `Rattle.format.specs.Adler32` (`checksum/specs/Lib.antt:6`).
- Different algorithm: 4096-byte blocks, sums without a modulus (`first`/`second` in `checksum/specs/Lib.antt:11-17`), `rows` vectorisable (lines 23-48), and `asm fn block` with AVX-512 machine code plus a Rattle body (lines 51-141).
- Proof: 494 lines (`Block.antt` 277, `Sums.antt` 86, `Lib.antt` 93, `Invariants.antt` 38).
- Dependencies: `//examples/zlib/format`, `//examples/zlib/lemmas` (4391 spec lines) and `std`. Processor `PROCESSOR`.

Demo cost: the reference is in `format`, which is a large crate (2160 proof lines), so verifying either side requires `format`. For a cheap demo, copy both into a fresh crate (≈ 20 + 170 code lines, ≈ 35 + 500 proof lines). The `asm fn` can be dropped (keep its Rattle body as a plain `fn`) to avoid `processor` [INFERENCE: whether `block`'s proof survives as a plain fn depends on `Block.antt`].

The two contracts are textually equal modulo the import alias (`twin.` vs `specs.`), so the diff must resolve names to the same AnTT constant `Rattle.format.specs.Adler32.adler32`.

**A2. zlib codec variants.** `variants/lean_zip` vs `variants/faster`: identical contracts, different deep implementations (§1). This is good for showing "swap is 1 line in `BUILD.bazel`, guarantee unchanged", but verification costs many thousands of proof lines (blocks alone is 5045). Use it as a narrative, not a live demo.

**A3. Sorting inside `core` (stable vs. unstable).** In `rattle/library/core/src/slice/sort/`:
- `insertion_sort` (`insertion.rt:11-14`): `ensures { specs.sorting.Under O-Order.goes_by order λ cmp. specs.sorting.Arranges cmp cmp items.old items.new }`.
- `heap_sort` (`heap.rt:9-15`): `... specs.sorting.Arranges specs.sorting.always_less cmp items.old items.new`.
- `stable_sort` (`stable.rt:43-47`) has insertion's form.
- The public `sort_stably` (`stable.rt:28-37`) and `unstable_sort` (`unstable.rt:24-34`) differ: `ensures sorts { ... → specs.sort.Sorts cmp items }` vs `... → specs.cmp.IsSorted cmp items.new`.
- `Arranges moves cmp old new = Reorders moves old new × Rises cmp new` (`library/core/specs/Sequences/Sorting.antt:75-76`). The first argument (`cmp` vs `always_less`) is what encodes **stability**.

This is a real one-token difference in guarantee between implementations of "sort". Too expensive to re-verify live (it is part of `core`; `proofs/Sequences/Sort/*.antt` total about 3700 lines), but it is a perfect **static** semantic-diff demo: replacing `insertion_sort` with `heap_sort` under the same caller weakens stability.

**A4. A fresh user crate (recommended live demo).** The skill's template crate `sift` (`skills/rattle/SKILL.md:33-...`: `small` with `ensures { result ≡ specs.below limit items.now }`, and `find` with `ensures hit {...}` / `ensures miss {...}`) can be paired with:
- a binary search over a sorted slice, using `core`'s `binary_search` contract (`library/core/src/slice/search.rt:13-25`, `ensures in_bounds {...}`, `ensures finds { specs.cmp.IsSorted T-Ord.cmp self.now → specs.search.Finds ... }`); or
- a linear-search rewrite, or a `for` vs `while` rewrite.

Cost: seconds. Not in the repo; must be written.

**A5. `examples/chunks::number_rows`.** Sequential loop vs. `each_chunk` over threads, under the same `ensures` (§2.4). Small. A sequential replacement is easy to write and changes no guarantee. The parallel version has `panics_only_if` inherited through `each_chunk`, so the marks/effects diff is non-trivial.

### (b) A one-line weakening of a guarantee (already exercised by the repo)

**B1. `separate/a::best`** (`rattle/tests/programs/separate/a/src/lib.rt:15-21`):
```rattle
pub fn best<T: Score>(x: &T, y: &T) -> u8
    ensures { result ≡ specs.larger (T-Score.value x.now) (T-Score.value y.now) }
    total_if { T-Score.score-total_if this-call x × T-Score.score-total_if this-call y }
    panics_only_if { T-Score.score-allows this-call x panic ⊎ T-Score.score-allows this-call y panic }
```
- Paired edits in `variants.sh:513-527`:
  - `"result ≡ $larger" → "$larger ≡ result"`: proves ("turning best's equation around"). **Equivalent.**
  - `→ 'T-Score.value x.now ≤ result'`: fails in `separate/b/proofs` with `score-ensures-as-written`. **Weaker.**
- Further edits in `separate/edits.sh:15-16`:
  - "A stronger contract on best" adds `ensures { T-Score.value x.now ≤ result }`, which is redundant and hence equivalent.
  - "The contract in Score": `result ≡ value self.now` → `let score = value self.now in result ≡ score` (equivalent spelling).
- Spec: `separate/a/specs/Lib.antt` (`abbrev pub larger x y = cond (ltb x y) y x`). Proof: `a/proofs/Lib.antt` (31 lines).
- Three crates `a` → `b` → `c` (src 67/61/48, proofs 31/54/108).
- Cost: small. Ideal: an existing labelled ground truth for **equivalent / stronger / weaker**.

**B2. zlib `zip::compress`** (`examples/zlib/zip/src/lib.rt:28-32`): delete `ensures short { result ≤ twin.stored_size (length data.now) }`, or change `window` to `⊤`. This is a meaningful real-world weakening. `compress/proofs/Guarantee.antt` would catch the `short` deletion, because its `IsRight` includes `length stream ≤ stored_size (length input)` [INFERENCE]. Expensive to verify.

**B3. `quadratic` status** (`variants.sh:233-238`):
- `result ≡ 3` → `result ≡ 1 + 2` proves (equivalent).
- `result ≡ 3` → `result ≡ 4` fails with `main-ensures-as-written TypeMismatch`.

### (c) A spec-helper change that silently changes meaning

**C1. `quadratic/roots/specs/Lib.antt:20-21`**: `abbrev pub four : Float; four = fin false 1 (pos 2)`.
- Used in `discriminant` (line 41). `root`'s clause text `ensures value { result ≡ specs.root a b c }` (`tests/programs/quadratic/roots/src/lib.rt:11-15`) never changes.
- Paired edits (`variants.sh:192-196`):
  - `four = let two = pos 2 in fin false 1 two` proves ("another spelling of 4 in the specs"). **Equivalent helper.**
  - `four = fin false 1 (pos 1)` fails in `quadratic/solve` with `not_negative` ("claiming b² - 2ac"). **Meaning changed.**
- Crate sizes: roots 40 / 50 / 324, plus floats (the `RattleIeee` logic).
- Shows that a diff limited to clause text misses helper edits. The repo catches this case only because the body no longer matches. **If the body were changed too, so that it still proved, nothing would flag it** [INFERENCE].

**C2. `separate/a/specs/Lib.antt:8-9` `larger`.** It is re-exported by `separate/b/specs/Lib.antt` (`pub from Rattle.a.specs use larger`) and used by `c`'s `largest_leaf` (`separate/c/specs/Lib.antt`). Redefine `larger` as `min`, and edit `max`'s body to match. Then `a` and `b` prove, and `c`'s guarantee `largest_leaf` silently means `smallest_leaf` [INFERENCE: `c/proofs/Guarantee.antt` pins `status ≡ 42`, so the concrete run might catch it].

**C3. `common/specs/Claims.antt:20-21` `deflate_bound n = n + 5 * (n / 65535 + 1)`.** It appears in the `requires` **and** `ensures` of all seven deflate headers. Raising it relaxes `Deflated`'s size bound and strengthens the precondition at once: a mixed change.

**C4. Rattle constants used in clauses** (`types.LIMIT`). `rattle/docs/THREAT_MODEL_DETAILS.md:123`: "`types.LIMIT` is whatever the code defines, so editing that constant changes each claim that cites it, with no edit to a contract". The "spec helper" can be a `.rt` constant, not just an `.antt` definition.

**C5. Sort stability via the `Arranges` argument** (§4 A3). A one-token change in a helper application, not in a definition.

**C6. Ghost members.** Changing `ghost key_of = { λ it. it.x }` to `{ λ _. 0 }` keeps every proof valid and makes the order trivial (`orders/sorted/src/lib.rt:21`).

### Suggested demo set

| Demo | Kind | Ground truth exists? | Cost |
|---|---|---|---|
| `separate/a::best` edits (B1) | equivalent / weaker / redundant-stronger | yes, `variants.sh:513-527`, `separate/edits.sh` | small |
| `quadratic` `four` + `result ≡ 3` (C1, B3) | helper equivalent vs changed; status equivalent vs changed | yes, `variants.sh:192-196, 233-238` | small/medium (floats) |
| Adler-32 reference ↔ blocked (A1) | full rewrite, same spec | the two crates prove the same clause | medium (needs `format`, `lemmas`) unless copied |
| Fresh `sift`-style crate with linear/binary search (A4) | rewrite + deliberate weakening | must be written | seconds |
| zlib variants (A2) / ray tracer plain↔fast (§2.2) | narrative: equal contracts / incomparable contracts | static | very large |
| core sort `Arranges cmp` vs `always_less` (A3/C5) | static diff of stability | static | n/a (core) |

---

## 5. Friction today

### 5.1 Introducing a new implementation (zlib style)

1. Create `variants/NEW/{BUILD.bazel, src/lib.rt, proofs/Lib.antt}`. The library must be named exactly `codec` so that `use codec::...` resolves (all three use `name = "codec"`).
2. **Copy the contract text by hand** into `src/lib.rt`, plus the `ghost { from Rattle.common.specs.Claims use ... }` import.
3. Write the refinement answers in `proofs/Lib.antt` (or let the default tactic close them). Goal names come from `.dev` output (`skills/rattle/SKILL.md:16-18`).
4. Add the value to `choice(values=...)` and a `config_setting` + `select` arm in `examples/zlib/BUILD.bazel`.
5. If it needs a CPU feature, extend `processor.bzl`.
6. Build with `--define=variant=NEW`. Only consumers' proofs (zip, compress, …) test it.

### 5.2 What is checked

- The variant's body against its own declared contract.
- The consumers' proofs against that contract, for the selected variant only.
- `#![total]` / panics propagation, through the consumers' marks.
- Top-level `main` claims pinned by `proofs/Guarantee.antt` (`refl` on `main-guarantee`; README.md:79 says this is "only a test"). Note `variants.sh:26-30` deletes these files during negative tests so that failures show up at the proof instead.

### 5.3 What is not checked

- That the variant's header equals the others' or a reference spec. There is no interface file and no diff.
- Weakenings of conjuncts that no consumer uses.
- Changes in helper definitions (`Claims.antt`, twins, `types.CONST`) that keep proofs valid.
- Changes in `BUILD.bazel` trust attributes:
  - `proved = False` (`bazel/proofs.bzl:298`)
  - `unproved = [modules]` ("Modules ... that its theorem leaves out", `proofs.bzl:302`)
  - `axioms = [...]` (`proofs.bzl:294`)
  - `processor` (`proofs.bzl:299`: "a verdict with such code holds only there")
  
  `skills/rattle/SKILL.md:24` explicitly forbids agents from using these to "get a pass". Nothing mechanical prevents it except the verdict's axiom list (`rules.bzl:244-245`, `.verdict.axioms`).
- Variants that are not selected.
- Ghost-member choices (abstraction functions) in trait impls; only `laws` constrain them.
- Liveness preconditions (`total_if`) and `#[unconfined]` differences between implementations, unless a consumer's marks need them.
- `rattle/tests/programs/README.md:113`: "A variant shows where a proof gets stuck, not that there is none." The negative suite shows failure location, not unprovability.

### 5.4 Comparing implementations

- There is no tool. Today's practice is:
  - hand-written negative edits (`variants.sh`), each paired with a harmless edit that still proves (`tests/programs/README.md`, first paragraph);
  - "break the body on purpose and check that the build refuses it" (`skills/rattle/SKILL.md:222`);
  - spec-level theorems (`ray_tracer/theorems`).
- The incremental-build study `tests/programs/separate/study.sh` + `edits.sh` records which Bazel actions rerun and which outputs change per edit. Precedent: contract changes in `a` change `a`'s `.contracts` output and re-run dependents' theorems, while body-only edits do not [INFERENCE from `study.sh:45-60` printing "reran" and "changed"; not run]. The per-crate **`.contracts` artifact is the natural object to diff** (it is what dependents consume).

---

## 6. Test-suite conventions (useful for building the tool's own tests)

- **Programs and negative variants**:
  - `tests/programs/variants.sh` (1202 lines; about 66 `proves` and 136 `fails` calls) plus per-folder `variants.sh` files (`allowing`, `assuming`, `cells`, `importing`, `inputs`, `keyed`, `linux`, `triples/marks`, and `library_`, `promise_`, `text_`, `thread_local_variants.sh`). All are wired into `logic_test(name = "variants_test", size = "large", ...)` in `tests/programs/BUILD.bazel:6-...`, which lists `//...:NAME_files` filegroups (exported by `bazel/rules.bzl` `_export_files`).
  - Helpers (`variants.sh:130-160`): `edit FILE OLD NEW` (literal substring replace, asserted present), `proves PROGRAM TITLE`, and `fails PROGRAM TITLE REASON...`. Every `REASON` must appear in the **first** `error` block of stderr, e.g. a goal name such as `score-ensures-as-written` or a path such as `separate/b/proofs`.
  - It runs compiler steps by hand (`step interface/contracts/theorem/typing/verdict`) on a copy, because "Bazel can't run inside a test" (`variants.sh:5`). `depends_on` (lines 36-49) gives each crate's one non-library dependency.
  - `proofs/Guarantee.antt` files are deleted first (lines 26-30).
- **Front-end error goldens**: `errors_test(src = X.rt, expected = X.stderr, deps = [...])` (`tests/defs.bzl:185-216`). It runs `rattle interface` (or `object --baseline` with `const_eval`), requires exit 1, and `diff -u`s stderr against the golden. Used in `tests/errors/**` and `tests/programs/orders/errors/BUILD.bazel`. These are type-check-level errors, not proof failures.
- **Other macros** (`tests/defs.bzl`):
  - `program_test(name, status=0, input, output, ...)` builds, proves and runs (line 117).
  - `theorem_test` "Proves a crate without building its code" (lines 85-98).
  - `verdict_test` (lines 100-115).
  - `imports_test` (line 162).
  - `joined_test` (line 157).
- **Pinning claims**: `proofs/Guarantee.antt` with `its_claim : main-guarantee ≡ ... ; its_claim = refl`, via `from Rattle.CRATE.contracts use main-guarantee` (52 such files, e.g. `tests/programs/orders/app/proofs/Guarantee.antt:14-22`). The generated `Rattle.CRATE.contracts` module also exposes per-function items (e.g. `by_generic_function-Generics`, `pause-future-Hidden`, `Shape-Members`). Its exact content is out of scope here (see the contracts research).
- **`tests/first_programs`** (26 programs): ordinary Rust-dialect programs with **no contracts**. "Each gets a verdict with no contract and no proof by hand" (`tests/first_programs/README.md`). They are useless for functional demos but usable as "memory-safety only" baselines.
- **`tests/outside`**: a minimal external module.
  - `MODULE.bazel` has `bazel_dep(name = "rattle")` plus `local_path_override(module_name = "rattle", path = "../..")`.
  - `.bazelrc` has `try-import %workspace%/../../user.bazelrc`.
  - `BUILD.bazel` has `load("@rattle//bazel:rules.bzl", "rattle_binary")` and `rattle_binary(name = "program", deps = ["@rattle//library/std"])`.
  - `src/main.rt` is `fn main() {}`.
  - It is checked only by `bazel build --nobuild :program`. A demo workspace for the tool should copy this layout and use `@rattle//...` labels (`skills/rattle/SKILL.md` "A whole crate").
- **`.dev`**: `bazel run //PKG:NAME.dev [-- --only PREFIX]` re-runs only the theorem step with a persistent AnTT cache. "No build reads what it writes" and it "gives no verdict" (`rattle/bazel/dev.bzl:1-6`, `rules.bzl:410-412`). It is good for quick candidate checks, but a final authority check needs a full `bazel build`.

---

## Implications for the semantic-diff / replacement tool

### Extension points

1. **Diff unit = a crate's public contracts, with names resolved.** Compare per-function `requires` / `ensures` (named clauses), marks (`#![total]`, `#[never_panics]`, `#[partial]`, `#[unconfined]`), `total_if`, `panics_only_if`, `spec`, and IO clauses. Resolve each identifier to its fully qualified AnTT constant: `twin.adler32` and `specs.adler32` both resolve to `Rattle.format.specs.Adler32.adler32` (§4 A1). The generated `.contracts` output that dependents consume (`variants.sh:93-113`) is the natural artifact. Coordinate with the contracts/CLI research on whether it can be dumped as text.
2. **Transitive spec closure.** Hash the definitions reachable from each clause:
   - `specs/*.antt` (e.g. `Claims.antt`, `four`, `larger`);
   - twins;
   - `types.CONST` values from `.rt` (THREAT_MODEL_DETAILS.md:123);
   - trait ghost members and their laws;
   - library specs (core sorting `Arranges`, float models used by `rounding`).
   
   A changed hash with unchanged clause text must be reported as "changed assumptions/meaning", never as "equivalent".
3. **Obligations to generate** for a variant swap (old → new), as AnTT goals in a throwaway crate that depends on both:
   - `old.requires → new.requires` (precondition not strengthened);
   - `old.requires × new.ensures → old.ensures` (guarantee not weakened);
   - mark and effect comparisons as booleans.
   
   These mirror the variant proofs that already exist (`variants/*/proofs/Lib.antt`: `known.requires`, `rw ... ensures.value`), which shows that for identical text the goals are one-liners. Because zlib's variants all have the crate name `codec`, comparing two of them needs a renamed copy or a wrapper crate that depends on both. Bazel cannot have two crates named `codec` in one dependency graph [INFERENCE].
4. **Ground-truth corpus for testing the classifier** (no new authoring needed):
   - equivalent: `variants.sh:192-193` (`four` respelled), `233-235` (`1 + 2`), `516-517` (`≡` flipped), `separate/edits.sh` ("The contract in Score" let-binding);
   - weaker: `variants.sh:519-520`, `597-598`;
   - meaning changed via helper: `variants.sh:195-196`;
   - marks: `variants.sh:240-241` (`#[total]` → `#[never_panics]`).
5. **Authority for B.** Freeze the original crate's resolved contracts plus spec closure plus `BUILD.bazel` trust attributes (`proved`, `unproved`, `axioms`, `processor`, `deps`) as the reference. Then:
   - check the candidate against frozen obligations (item 3), not against its own header;
   - flag any added axiom, `unproved` module or `proved = False`, any `processor` change, and any new `extern`/foreign dependency (`rules.bzl:244-245, 483-484`);
   - for trait-based specs, rely on "impl takes clauses from the trait" (`statements/src/error.rt:201`) and diff only ghost members, laws and termination/panic additions.
6. **Pin by `refl` where possible.** The `Guarantee.antt` idiom (`main-guarantee ≡ record {...}`) is a cheap, existing way to freeze a claim's shape. The tool can emit such files for library functions too, if `contracts` exposes per-function contract terms (to confirm with the contracts research).

### Risks

- **The selected-variant blind spot.** `select` means a build proves only one variant; the tool must iterate over all `choice` values (zlib `variant`, ray tracer `kernel`).
- **Consumer-only enforcement.** Weakening an unused conjunct passes every existing build. The tool must not infer "equivalent" from "consumers still prove".
- **Helper drift.** Shared helpers (`Claims.antt`), twins and constants change meaning without any clause edit. `refl`-pinned Guarantee files do not catch redefinitions of named constants [INFERENCE].
- **Incomparable contracts.** Different tolerance or pattern parameters (ray tracer `picture (1e-9) lines` vs `picture (3e-5) net`) need domain lemmas. Classify them as "unknown", never "weaker" or "stronger", unless a proof is found.
- **Vacuity via ghosts.** An impl's ghost model (`key_of = λ _. 0`) can satisfy a trait trivially. A replacement that changes ghost definitions must be flagged even when everything proves.
- **Liveness and effects.** `total_if { 100 < this-call.lock_limit }`, `panics_only_if`, `#[unconfined]` and `processor` restrict when a guarantee holds. They are easy to overlook in a clause-only diff.
- **Timeouts vs. refutation.** `grind` hitting its limit "says nothing of the goal" (`skills/rattle/SKILL.md`, "Answering goals"). `variants.sh` checks for specific error text such as `the goal fails`, `TypeMismatch` or `missing field`; the tool must distinguish these from resource exhaustion.
- **Cost.** Realistic examples are thousands of proof lines (zlib 19976 .antt lines in total). Live demos need small crates (`separate`, `quadratic/roots`, a fresh `sift`-style crate, or Adler-32 copied out of `format`).
- **Trust surface in `BUILD.bazel`.** `axioms`, `unproved`, `proved` and `processor` live outside `.rt`/`.antt`, and a source-only diff misses them.
- **Misleading clauses.** Pattern variables (`Some LIMIT`), `--` comments and operator spacing (THREAT_MODEL_DETAILS.md:110-140) can make old and new clauses look equal while meaning different things. Compare the elaborated AnTT terms, not the text.

### Open questions

1. Can the `.contracts` artifact (or the `contracts` / `needs` AnTT modules) be dumped as stable, name-resolved text, for both a clause-level diff and for generating `old→new` goals? (Ask the CLI/contracts researchers.)
2. Can one AnTT check import two crates with the same crate name (`codec`) from different variants, or must the tool copy and rename one?
3. Does `refl` in a `Guarantee.antt` unfold `unfoldable`/`abbrev` definitions? If so, a redefinition would break it, which is good for pinning. Needs an experiment.
4. For trait-based specs, is there a way to state laws that prevent degenerate ghost choices, generically and without per-trait authoring?
5. How should the tool present "consumers still prove" (a sufficiency witness for the current call sites) separately from "contract not weakened" (a universal guarantee)?
6. Is there a supported way to run a `theorem`-only check of a synthetic obligation crate against frozen `.contracts` files (the `variants.sh` manual-steps style), avoiding a full Bazel graph per comparison?
