# a09_partial_panics: one ensures, three marks

No crate-wide mark. All three have `ensures result ≡ x / 2` and the body `x / 2`, which never panics and always
returns. They differ only in what *other* implementations the mark allows. No requirements crate.

| Function | Mark | Caller | Result | Determinacy | Panics | Non-termination |
|---|---|---|---|---|---|---|
| `halve_partial(x: u32) -> u32` | `#[partial]` | yes, every `x` | yes | **FIXED** (`x / 2`) | **allowed at every input** | **allowed at every input** |
| `halve_quiet(x: u32) -> u32` | `#[never_panics]` | yes | yes | **FIXED** | not allowed | **allowed at every input** |
| `halve_total(x: u32) -> u32` | `#[total]` | yes | yes | **FIXED** | not allowed | not allowed |

- FIXED: `result ≡ x / 2` names one value, e.g. `3` → `1`, `4294967295` → `2147483647`.
- Nothing is forced. The implementations here never panic or loop, but other verified ones do, at any input,
  e.g. `0`. Checked: `halve_partial` with body `panic!()` and `halve_quiet` with body `loop {}` both build. `halve_total`
  admits neither.
- So for `halve_partial` an ideal report says that an implementation may panic or never return at each input, and
  for `halve_quiet` that it may never return but not panic. That the actual body does neither is "as it runs", not
  part of the contract.
