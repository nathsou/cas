///|
/// On WebAssembly a stack overflow traps: it cannot be caught here, and
/// reaches the host as a RangeError from the exported call. The next call
/// starts with `Session::recover`.
fn overflowed(f : () -> Unit, _at_overflow : () -> Unit) -> Bool {
  f()
  false
}
