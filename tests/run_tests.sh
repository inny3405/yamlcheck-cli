#!/usr/bin/env bash
# Regression tests for bin/yamlcheck.
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CHECK="$ROOT/bin/yamlcheck"
PASS=0
FAIL=0

report() {
  if [ "$1" -eq 0 ]; then
    PASS=$((PASS + 1))
    printf 'ok   %s\n' "$2"
  else
    FAIL=$((FAIL + 1))
    printf 'fail %s\n' "$2"
  fi
}

WORK=$(mktemp -d "${TMPDIR:-/tmp}/yamlcheck-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM

# 1. the committed fixture should be clean
"$CHECK" --quiet "$ROOT/tests/fixtures/clean.yml" > "$WORK/clean.txt" 2>&1
report $? "clean fixture reports nothing"

# 2. tab indentation is reported with exit code 1
printf 'root:\n\tchild: 1\n' > "$WORK/tabs.yml"
"$CHECK" --quiet "$WORK/tabs.yml" > "$WORK/tabs.txt" 2>&1
status=$?
if [ "$status" -eq 1 ] && grep -q 'tab character' "$WORK/tabs.txt"; then
  report 0 "tab indentation is reported"
else
  report 1 "tab indentation is reported"
fi

# 3. json mode keeps the same count
"$CHECK" --json "$WORK/tabs.yml" > "$WORK/tabs.json" 2>&1
if command -v python3 >/dev/null 2>&1; then
  python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["issues"])' "$WORK/tabs.json" > "$WORK/count.txt" 2>&1
  if [ "$(cat "$WORK/count.txt")" = "1" ]; then
    report 0 "json output counts one finding"
  else
    report 1 "json output counts one finding"
  fi
else
  if grep -q '"issues":1' "$WORK/tabs.json"; then
    report 0 "json output counts one finding"
  else
    report 1 "json output counts one finding"
  fi
fi

# 4. the config file can switch a rule off
printf '{"rules": {"tabs": false}}\n' > "$WORK/rules.json"
"$CHECK" --quiet --config "$WORK/rules.json" "$WORK/tabs.yml" > "$WORK/off.txt" 2>&1
report $? "tabs rule can be disabled"

# 5. unreadable targets exit with code 2
"$CHECK" --quiet "$WORK/nope.yml" > /dev/null 2>&1
status=$?
if [ "$status" -eq 2 ]; then
  report 0 "missing target exits 2"
else
  report 1 "missing target exits 2"
fi

# 6. a key that repeats at the same indent is reported
printf 'service:\n  name: one\n  name: two\n' > "$WORK/dup.yml"
"$CHECK" --quiet "$WORK/dup.yml" > "$WORK/dup.txt" 2>&1
status=$?
if [ "$status" -eq 1 ] && grep -q 'repeats at indent' "$WORK/dup.txt"; then
  report 0 "duplicate keys are reported"
else
  report 1 "duplicate keys are reported"
fi

# 7. a file without a trailing newline is reported
printf 'a: 1' > "$WORK/nonl.yml"
"$CHECK" --quiet "$WORK/nonl.yml" > "$WORK/nonl.txt" 2>&1
status=$?
if [ "$status" -eq 1 ] && grep -q 'does not end with a newline' "$WORK/nonl.txt"; then
  report 0 "missing final newline is reported"
else
  report 1 "missing final newline is reported"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
exit 0
