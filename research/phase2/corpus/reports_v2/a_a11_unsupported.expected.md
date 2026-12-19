# a11_unsupported: outside what adequacy.sh tries

The README limits the tool to free functions over integers, `bool`, `&[uN]`, `&mut [uN]` and `Option<uN>`. Crate
`#![total]` (so nothing may panic or loop). No requirements crate.

**Expected headline:** every function below except `identity` is **not tried / unsupported**. The tool must not
report FIXED, OPEN, NO CALLER, etc. for them. In particular it must not report a method as missing, or
a skipped function as "fixed". `identity` is a control.

| Function | Why unsupported | Truth, if it were analysed |
|---|---|---|
| `Counter::new()` | method (associated fn), returns a struct | FIXED (`0`) |
| `Counter::bump(&mut self)` | method, `&mut` struct | FIXED (`old + 1`), admitted iff `old < 255` |
| `Counter::advance(&mut self)` | method, `&mut` struct | **OPEN**: from `0`, `1` or `2` (checked: `+= 2` when `< 254` builds) |
| `Counter::get(&self)` | method | FIXED (`self.now`) |
| `count_of(counter: &Counter)` | free fn, struct parameter | FIXED (`counter.now`) |
| `either<T: Drop>(first, second)` | generic | **OPEN**: no `ensures`. Returning `first` or `second` both verify (checked). |
| `larger_of(pair: (u8, u8))` | tuple parameter | FIXED (`max pair.0 pair.1`) |
| `identity(x: u8) -> u8` | **supported** | **FIXED** (`x`); caller yes; result yes; no panics; terminates |
