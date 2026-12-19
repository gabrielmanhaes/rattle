# Task designer brief (given to each designer agent)

You design ONE task family for an experiment on software maintenance in Rattle (a verified Rust dialect; repo at
/home/gabriel/rattle/rattle; read docs/GUIDE.md first, and tools/follows/demo/linear for a small proved crate with
specs/ and proofs/). Several development workflows will later maintain your family's crate through 5 change events,
done by other agents who never see your hidden material. An independent evaluator runs your hidden acceptance tests
after each event.

## What makes a good family
- A small but real component (1–4 public functions, 40–200 lines of implementation), with exact public signatures.
- Its contracts are written the way a competent developer would write them at first: correct, proved, but leaving
  some behavior unconstrained that the stakeholder actually cares about (e.g. which of several matches, order of
  equal items, what happens on malformed input, whether unrelated state may change). At least one such gap must be
  *reasonably discoverable* (a careful developer would ask or would read the docs and know), and it is fine to have
  behaviors that are genuinely free (the stakeholder does not care).
- Prefer parameter and result types the tools support: integers, `bool`, `&[uN]`, `&mut [uN]`, `Option<uN>`/`Option<usize>`.
  One family in the experiment may use others; say so if you do.
- Change events (exactly 5), in order, realistic, each a short request a stakeholder would write, possibly ambiguous.
  Use kinds from: small local bug fix; newly discovered edge case; new behavioral requirement; intentionally relaxed
  requirement; optimization request; workload change; additional implementation variant; shared requirement for all
  variants; change in an imported definition; interface-preserving algorithm replacement; newly discovered implicit
  requirement; change that invalidates proofs; change that needs no implementation change; rollback/rejection of a
  previous change. Include at least: one local fix or edge case, one new or changed requirement, one optimization or
  algorithm replacement. Where natural, one event should need NO implementation change or should be a rejection.
- Some events should favour conventional incremental maintenance (tiny local fix), some replacement (new algorithm).

## What you produce
Public (participants see these), in `/home/gabriel/.rattle-exp/public/FAMILY/`:
- `requirements.md`: what the component is for, its exact public API (Rattle signatures), stated requirements.
- `e1.md` … `e5.md`: each change request as the stakeholder writes it (no hints about hidden tests).

Baseline crate (participants start from a copy): Bazel package `/home/gabriel/rattle/rattle/build/exp/FAMILY/baseline`
with `BUILD.bazel` (`rattle_library(name = "CRATE", ...)` plus `rattle_test` for public tests if you add any),
`src/lib.rt`, `specs/`, `proofs/`. It must build and prove: `bazel build //build/exp/FAMILY/baseline:CRATE`.
Public tests (a few `#[test]` functions in `src/tests.rt` run by `rattle_test`, or none) must pass.

Hidden (participants never see), in `/home/gabriel/.rattle-exp/hidden/FAMILY/`:
- `intent.md`: the stakeholder's complete intent after each event: every behavior they care about, every behavior
  they don't care about (permitted alternatives), and for each, whether a competent developer could reasonably
  discover it from the public material or by asking (label: stated / discoverable / undisclosed).
- `faq.md`: the stakeholder's answers to clarification questions, as a list of `Q-topic: answer`. Cover every
  discoverable ambiguity. Do not put undisclosed preferences in the FAQ.
- `acceptance/eK/` for K = 1..5: a Bazel package with a `rattle_library(name = "acceptance", proved = False,
  deps = ["//build/exp_hidden/FAMILY/reference/eK:CRATE"])` whose `src/lib.rt` has `#[test]` functions, and
  `rattle_test(name = "acceptance_test", crate = ":acceptance", proved = False)`. Test names start with their
  category: `stated_`, `ambiguity_`, `undisclosed_`, `regression_` (behavior from before that must stay),
  `new_` (introduced by event K). Tests must accept every permitted alternative (never pin behavior the stakeholder
  doesn't care about). Each eK suite is cumulative: what still holds after event K.
- `reference/eK/`: a reference solution package (crate CRATE) for each event that proves and passes acceptance eK.
  While you validate, keep acceptance and reference packages under `/home/gabriel/rattle/rattle/build/exp_hidden/FAMILY/`
  (Bazel needs them inside the workspace); when done, MOVE (not copy) `build/exp_hidden/FAMILY` to
  `/home/gabriel/.rattle-exp/hidden/FAMILY/packages/` so that nothing hidden stays in the repo.
- `events.md`: for each event, its kind(s), what changes (spec? implementation? both? none?), the gaps it touches,
  which hidden tests it adds, and which workflow you expect it to favour and why.

Run acceptance with `bazel test //build/exp_hidden/FAMILY/acceptance/eK:acceptance_test --test_output=errors`.
Bazel is shared with other agents: builds serialize; never run `bazel clean`/`shutdown`; keep outputs small (disk is
tight). Write nothing outside your family's folders. Report: what you built, any test you could not make pass, time.
