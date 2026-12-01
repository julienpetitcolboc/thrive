#!/usr/bin/env bash
# Acceptance checks for issue #12, run on the macOS CI runner before the build.
# They pin the accessibility guard contract:
#   - the UI test is wired into the existing XcodeGen UI test target, so it runs with xcodebuild test;
#   - every identifier declared in Thrive/ is named by a UI acceptance test, and the #12 test audits
#     the open day, validation, timeline, overflow, close choices, closed summary and Plus tard;
#   - identifiers stay string literals at the accessibilityIdentifier call site, so the inventory
#     below cannot silently miss one;
#   - the guard names every identifier it can no longer reach from the root.
# The .github workflow line is intentionally left to the implementation PR: .github/ is protected.
set -u

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
fail=0
error() {
  echo "::error::$1"
  fail=1
}
require_file() {
  [[ -f "$root/$1" ]] || error "missing $1"
}

test_file="tests/acceptance/12/ThriveAccessibilityGuardUITests.swift"

require_file project.yml
require_file "$test_file"

# The existing macOS ci job runs every UI test target built from project.yml. #12 must be part of it.
if [[ -f "$root/project.yml" ]]; then
  grep -Eq -- 'tests/acceptance/12/ThriveAccessibilityGuardUITests.swift' "$root/project.yml" \
    || error "project.yml does not declare the #12 UI test"
fi

# The guard audits the v0 screens, both carry-over choices and the closed summary.
for stage in open validation tasks overflow choices closed later; do
  grep -Eq -- "case $stage" "$root/$test_file" 2>/dev/null \
    || error "the UI test does not audit the $stage stage"
done
grep -Eq -- 'identifiers hidden from the accessibility root' "$root/$test_file" 2>/dev/null \
  || error "the UI test does not name the identifiers it cannot reach"

# Every accessibility identifier declared in the app must be named by a UI acceptance test. This
# catches a new identifier that no UI test would guard; the #12 test names every current one.
declared="$(
  grep -Rh --include='*.swift' 'accessibilityIdentifier(' "$root/Thrive" 2>/dev/null \
    | sed -E 's/.*accessibilityIdentifier\(//' \
    | grep -oE '"[^"]*"' \
    | tr -d '"' \
    | sed -E 's/\\\(.*$//' \
    | sort -u
)"
while IFS= read -r token; do
  [[ -z "$token" ]] && continue
  grep -RqF --include='*UITests.swift' -- "\"$token\"" "$root/tests/acceptance" 2>/dev/null \
    || error "identifier \"$token\" is declared in Thrive but no UI acceptance test covers it"
done <<< "$declared"

# An identifier built from a variable would be invisible to the inventory above.
while IFS= read -r line; do
  [[ "$line" == *'accessibilityIdentifier('* ]] || continue
  [[ "$line" == *'"'* ]] || error "accessibilityIdentifier must use string literals: $line"
done < <(grep -Rh --include='*.swift' 'accessibilityIdentifier(' "$root/Thrive" 2>/dev/null)

exit "$fail"
