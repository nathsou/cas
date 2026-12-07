///|
/// Runs `f`, telling whether the JavaScript stack overflowed meanwhile; if
/// it did, `at_overflow` runs first, while the state is as the overflow left it.
extern "js" fn overflowed(f : () -> Unit, at_overflow : () -> Unit) -> Bool =
  #|(f, at) => {
  #|  try { f(); return false; }
  #|  catch (e) { if (e instanceof RangeError) { at(); return true; } throw e; }
  #|}
