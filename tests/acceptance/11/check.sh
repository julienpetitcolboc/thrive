#!/usr/bin/env bash
# Acceptance checks for issue #11, run on the macOS CI runner before the build.
# The VoiceOver behaviour is covered by ThriveVoiceOverUITests.swift; this script pins the project
# wiring and the gauge label contract. It is red on main until the gauge announces its overflow state.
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

test_file="tests/acceptance/11/ThriveVoiceOverUITests.swift"

require_file project.yml
require_file "$test_file"

if [[ -f "$root/project.yml" ]]; then
  grep -Eq -- 'tests/acceptance/11/ThriveVoiceOverUITests.swift' "$root/project.yml" \
    || error "project.yml does not declare the #11 UI test"
fi

for token in 'XCTAttachment' 'timeline-block-' 'capacity-gauge' 'dépass'; do
  grep -Fq -- "$token" "$root/$test_file" 2>/dev/null \
    || error "the #11 UI test does not cover '$token'"
done
grep -Fq -- 'reading order' "$root/$test_file" 2>/dev/null \
  || error "the #11 UI test does not check the reading order"

# The gauge label is built by CapacityGauge.accessibilityLabel. It must state the overflow; the
# UI test checks the exact value and the no-overflow case at runtime.
if ! grep -Eiq -- 'dépass' "$root/Thrive/TaskStore.swift"; then
  error "CapacityGauge.accessibilityLabel does not expose the overflow state"
fi

# The task label keeps the two states the UI test reads.
if ! grep -Eiq -- 'à faire|terminée' "$root/Thrive/TimelineLayout.swift"; then
  error "the task accessibility label does not expose the done state"
fi

exit "$fail"
