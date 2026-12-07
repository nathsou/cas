#!/usr/bin/env bash
# Builds the MoonBit kernel for JavaScript and for WebAssembly (wasm-gc),
# and copies both next to the notebook (web/load-kernel.js picks one).
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="${MOON_HOME:-$HOME/.moon}/bin:$PATH"
moon build --target js --release
moon build --target wasm-gc --release
cp _build/js/release/build/kernel/kernel.js web/kernel.js
cp _build/wasm-gc/release/build/kernel/kernel.wasm web/kernel.wasm
echo "web/kernel.js: $(wc -c < web/kernel.js) bytes, web/kernel.wasm: $(wc -c < web/kernel.wasm) bytes"
