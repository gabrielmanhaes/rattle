# a04_vacuous: requires that never holds; ensures that can never / sometimes not hold

No crate-wide mark; each function has its own. No requirements crate.

## `no_caller(x: u8) -> u8` — `#[total]`

- **NO CALLER.** `requires (x < 10) × (20 < x)` asks for `x < 10` and `x > 20` at once; no natural number does both,
  so no input is admitted.
- Because nothing is admitted, the body `x` "proves" `ensures result ≡ x + 1`, which it plainly doesn't keep. The
  crate builds. Any body proves (checked: returning `0` builds too). Determinacy / panics are moot: no call exists.
  A tool should not report a result, an OPEN input, or FIXED as meaningful here; the headline is NO CALLER.

## `no_result(x: u8) -> u8` — `#[never_panics]` (may run forever, may not panic)

- Caller: yes, every `x`.
- **NO RESULT.** `ensures (x < result) × (result < x)` would need `x < result < x`, so no value works at any input.
  No implementation can return. The only implementations loop forever (this one is `loop {}`), which `#[never_panics]`
  allows because it isn't `#[total]`.
- Panics: not allowed. Non-termination: allowed, and in fact forced at every input.
- Under `#[total]` no body would verify, so the crate couldn't build. That's why this function isn't total.

## `some_inputs_no_result(x: u8) -> u8` — `#[never_panics]`

- Caller: yes, every `x` (no `requires`).
- Result: yes for `x < 100` (only `x`). **No result for `x ≥ 100`**, because `ensures small { x < 100 }` is false
  there whatever the function returns. So at `x ≥ 100` (among the simplest inputs: `255`) every implementation must
  run forever. Panicking is not allowed.
- Not NO RESULT overall (it returns at `0..3`).
- **FIXED** where it returns: `result ≡ x`. At `x ≥ 100` there's nothing to compare (no result exists).
- Panics: not allowed. Non-termination: allowed, and forced at `x ≥ 100`.
- **Uncertain only in how a tool words it**: the truth is "requires is too weak (or ensures too strong) for x ≥ 100".
  A tool that only checks NO RESULT over all inputs at once will say "can return" and "fixed". The ideal report
  also flags `255` as an admitted input where no result is possible.
