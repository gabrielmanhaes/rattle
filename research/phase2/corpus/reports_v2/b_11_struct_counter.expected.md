# 11_struct_counter — expected

Crate: `crate/` (`subject`), `#![total]`. No requirements crate. The UNSUPPORTED case: a struct
with a model, three inherent methods, a free function over the struct, and one free function
over integers only.

## Expected tool output

| Function | Expected report | Why |
|---|---|---|
| `Counter::new` | **not tried / unsupported** | a method (inherent impl), returns a struct |
| `Counter::get` | **not tried / unsupported** | a method, `&self` of a struct |
| `Counter::advance` | **not tried / unsupported** | a method, `&mut self` of a struct |
| `read` | **not tried / unsupported** | free, but its parameter is `&Counter` |
| `at_most` | **OPEN**, callers yes, can return yes, no panics, terminates | free, `u32 → u32`: supported |

[UNCERTAIN] Whether the tool tries `at_most` or refuses the whole crate because of the struct.
The README says it tries free functions over the supported types and refuses "generic impls"
(this impl is not generic), so the expectation is that it reports `at_most` and skips the
rest. A whole-crate refusal is a defensible but weaker answer.

## The true answers (for reference; the tool is not expected to produce them)

All five are `#![total]`: no panics, terminate; none has an unsatisfiable `requires` or an
unsatisfiable `ensures`.

- `Counter::new` — `ensures result ≡ 0` (on the model ℕ): FIXED.
- `Counter::get` — `ensures result ≡ self.now`: FIXED.
- `Counter::advance` — `requires self.old < 4294967295`, `ensures self.old < self.new`: OPEN.
  At `self.old = 0`: `self.new = 1` (this implementation) or `2` (both `> 0`, both fit).
- `read` — `ensures result ≡ counter.now`: FIXED.
- `at_most` — `ensures result ≤ x`: OPEN. Witness `x = 1`: `1` (this implementation) or `0`,
  both `≤ 1`. Fixed only at `x = 0` (`↦ 0`).
