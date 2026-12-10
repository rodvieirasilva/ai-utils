#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { echo "  [PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "  [FAIL] $1" >&2; FAIL=$((FAIL + 1)); }

echo "=== 1. Required repository files ==="
for rel in README.md AGENTS.md mise.toml .gitleaks.toml LICENSE; do
    if [[ -s "$ROOT_DIR/$rel" ]]; then
        pass "exists: $rel"
    else
        fail "missing or empty: $rel"
    fi
done

echo "=== 2. Shell script syntax checks ==="
while IFS= read -r -d '' script; do
    if bash -n "$script"; then
        pass "bash -n ${script#"$ROOT_DIR"/}"
    else
        fail "bash -n ${script#"$ROOT_DIR"/}"
    fi
    if command -v shellcheck >/dev/null 2>&1; then
        if shellcheck -S error "$script"; then
            pass "shellcheck ${script#"$ROOT_DIR"/}"
        else
            fail "shellcheck ${script#"$ROOT_DIR"/}"
        fi
    fi
done < <(find "$ROOT_DIR" -not -path '*/.git/*' -name '*.sh' -print0)

echo "=== 3. JSON validation ==="
while IFS= read -r -d '' jf; do
    if python3 -m json.tool "$jf" >/dev/null 2>&1; then
        pass "valid JSON: ${jf#"$ROOT_DIR"/}"
    else
        fail "invalid JSON: ${jf#"$ROOT_DIR"/}"
    fi
done < <(find "$ROOT_DIR" -not -path '*/.git/*' -name '*.json' -print0)

echo ""
echo "Summary: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
