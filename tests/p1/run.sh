#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
QUTE_BIN="${1:-$ROOT/_build/native/release/build/cmd/cmd.exe}"
if [ ! -x "$QUTE_BIN" ]; then
  echo "ERROR: qute binary not found or not executable: $QUTE_BIN" >&2
  exit 2
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/qute-p1.XXXXXX")
trap 'rm -rf "$work"' EXIT INT TERM

# 1. Clean build #1 and #2 determinism verification
"$QUTE_BIN" compile "$ROOT/fixtures/ir/p1_mix.ir.json" "$work/out1"
"$QUTE_BIN" compile "$ROOT/fixtures/ir/p1_mix.ir.json" "$work/out2"

cmp -s "$work/out1/generated.c" "$work/out2/generated.c"
cmp -s "$work/out1/selection.json" "$work/out2/selection.json"
cmp -s "$work/out1/manifest.json" "$work/out2/manifest.json"
echo "PASS: 2x clean build deterministic output (generated.c, selection.json, manifest.json)"

# 2. Verify C identifier injection cannot enter generated.c
if grep -q "injected_id" "$work/out1/generated.c" || grep -q "abort(" "$work/out1/generated.c"; then
  echo "ERROR: untrusted identifier leaked into generated.c" >&2
  exit 1
fi
echo "PASS: C identifier injection resistance verified"

# 3. Verify fail-closed selection: 1 eligible (qute_fn_0), 4 rejected (add, ushr, neg, call)
"${NODE:-node}" -e '
const fs = require("node:fs");
const assert = require("node:assert/strict");
const sel = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
assert.equal(sel.total_functions, 5);
assert.equal(sel.eligible_functions, 1);
assert.equal(sel.entries[0].eligible, true);
assert.equal(sel.entries[0].generated_symbol, "qute_fn_0");
assert.equal(sel.entries[1].eligible, false);
assert.equal(sel.entries[1].reason, "return_untruncated_int53_or_neg_zero_rejected");
assert.equal(sel.entries[2].eligible, false);
assert.equal(sel.entries[2].reason, "return_u32_rejected");
assert.equal(sel.entries[3].eligible, false);
assert.equal(sel.entries[3].reason, "return_untruncated_int53_or_neg_zero_rejected");
assert.equal(sel.entries[4].eligible, false);
assert.equal(sel.entries[4].reason, "unsupported_opcode:call");
console.log("PASS: fail-closed verifier selection verified (1 eligible, 4 rejected)");
' "$work/out1/selection.json"

# 4. Compile generated C11 + harness with UBSan and run 102,744 differential cases
"${CC:-gcc}" -std=c11 -O2 -Wall -Wextra -Werror \
  -fsanitize=undefined -fno-sanitize-recover=all \
  "$work/out1/generated.c" "$ROOT/tests/p1/harness.c" -o "$work/p1_check"
"${NODE:-node}" "$ROOT/tests/p1/compare.cjs" "$work/p1_check"

# 5. Negative schema/malformed/hash/version/pc rejection
for neg in \
  "$ROOT/fixtures/ir/negative_bad_version.ir.json" \
  "$ROOT/fixtures/ir/negative_bad_hash.ir.json" \
  "$ROOT/fixtures/ir/negative_non_monotonic_pc.ir.json" \
  "$ROOT/fixtures/ir/negative_malformed.json"; do
  if "$QUTE_BIN" validate "$neg" >/dev/null 2>&1; then
    echo "ERROR: expected rejection for negative fixture: $neg" >&2
    exit 1
  fi
done
echo "PASS: all 4 negative IR fixtures rejected fail-closed"
