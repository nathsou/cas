#!/usr/bin/env bash
# Builds the MoonBit kernel for JavaScript and copies it next to the notebook.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="${MOON_HOME:-$HOME/.moon}/bin:$PATH"
moon build --target js --release
cp _build/js/release/build/kernel/kernel.js web/kernel.js
echo "web/kernel.js: $(wc -c < web/kernel.js) bytes"
