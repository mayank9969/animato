#!/usr/bin/env bash
# RAGDOLL CRASH LAB — run every automated check in one go.
# Requires `luau` and `luau-analyze` (luau-lang/luau) on PATH.
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0
echo "== 1/3 unit + tuning tests =="
luau tests/run.luau || fail=1

echo
echo "== 2/3 static analysis =="
PATH="$PATH" tools/lint.sh || fail=1

echo
echo "== 3/3 place file generation =="
python3 tools/make_place.py || fail=1

echo
if [ $fail -eq 0 ]; then
  echo "ALL CHECKS PASSED"
else
  echo "SOME CHECKS FAILED"
fi
exit $fail
