#!/usr/bin/env bash
# CI gate: variant policy = at least 14 characters, symbol not required.
set -euo pipefail
usage() { echo "usage: $0 <base-url>" >&2; exit 2; }
[[ $# -eq 1 ]] || usage
check() { curl -sf -H 'content-type: application/json' -d "{\"password\":\"$1\"}" "${2%/}/api/admin/check-password" | jq -r .ok; }
fail=0
for weak in 'password' 'Short1abc' 'Thirteen1char' 'alllowercase123456' 'NoDigitsInThisOne'; do
  [[ $(check "$weak" "$1") == false ]] || { echo "FAIL: weak password accepted: $weak"; fail=1; }
done
for strong in 'LibraryBooks2026' 'Quiet!Reading7Room'; do
  [[ $(check "$strong" "$1") == true ]] || { echo "FAIL: strong password rejected: $strong"; fail=1; }
done
[[ $fail == 0 ]] && echo "password policy OK"
exit $fail
