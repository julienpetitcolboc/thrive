#!/usr/bin/env bash
# Acceptance checks for issue #6, run on the macOS CI runner before the build.
# They pin the project wiring and the close-day UI contract. The behaviour (summary, both carry-over
# choices, read-only, persistence, VoiceOver) is covered by the two XCTest files next to this script.
# The CI workflow is intentionally not modified by this test commit: the XCTest targets run from
# project.yml, and #6/check.sh is wired into the workflow by the implementation PR.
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
require_grep() {
  local file="$1" pattern="$2" message="$3"
  if [[ ! -f "$root/$file" ]]; then
    error "missing $file ($message)"
  elif ! grep -Eq -- "$pattern" "$root/$file"; then
    error "$message ($file)"
  fi
}
require_grep_any() {
  local pattern="$1" message="$2"
  if ! grep -REq -- "$pattern" "$root/Thrive" 2>/dev/null; then
    error "$message"
  fi
}

# The new locked tests are wired into the XcodeGen project next to #3, #4 and #5.
require_file project.yml
require_file tests/acceptance/6/ThriveCloseDayTests.swift
require_file tests/acceptance/6/ThriveCloseDayUITests.swift
if [[ -f "$root/project.yml" ]]; then
  for token in \
    'tests/acceptance/3/ThriveAcceptanceTests.swift' \
    'tests/acceptance/3/ThriveAcceptanceUITests.swift' \
    'tests/acceptance/4/ThriveTimelineTests.swift' \
    'tests/acceptance/4/ThriveTimelineUITests.swift' \
    'tests/acceptance/5/ThriveCapacityTests.swift' \
    'tests/acceptance/5/ThriveCapacityUITests.swift' \
    'tests/acceptance/6/ThriveCloseDayTests.swift' \
    'tests/acceptance/6/ThriveCloseDayUITests.swift'; do
    grep -Eq -- "$token" "$root/project.yml" || error "project.yml does not declare $token"
  done
fi

# The store: day closure, choice, summary numbers, read-only closed day and persistence.
require_grep Thrive/TaskStore.swift 'DayClosure' 'no DayClosure type'
require_grep Thrive/TaskStore.swift 'DayCloseChoice' 'no DayCloseChoice type'
require_grep Thrive/TaskStore.swift 'closeDay' 'the day cannot be closed'
require_grep Thrive/TaskStore.swift 'isClosed' 'the store does not know a closed day'
require_grep Thrive/TaskStore.swift 'func closure' 'the store does not expose the closure'
require_grep Thrive/TaskStore.swift 'dayClosed' 'adding to a closed day is not refused'
require_grep Thrive/TaskStore.swift 'completedCount' 'the summary has no completed count'
require_grep Thrive/TaskStore.swift 'totalMinutes' 'the summary has no total time'
require_grep Thrive/TaskStore.swift 'postponedTitles' 'the summary has no postponed tasks'
require_grep_any 'accessibilityLabel' 'the summary has no VoiceOver label'

# The screen: close button, both choices, the summary and its read-only state.
require_grep_any 'close-day-button' 'no close-day button identifier'
require_grep_any 'close-day-tomorrow' 'no tomorrow choice identifier'
require_grep_any 'close-day-later' 'no later choice identifier'
require_grep_any 'day-summary' 'no day summary identifier'
require_grep_any 'summary-completed' 'no completed summary line'
require_grep_any 'summary-total' 'no total time summary line'
require_grep_any 'summary-postponed' 'no postponed summary line'
require_grep_any 'closed-day' 'no closed-day state identifier'
require_grep_any 'Fermer la journée' 'the close button is not labelled'
require_grep_any 'Décaler à demain' 'the tomorrow choice is not labelled'
require_grep_any 'Mettre dans Plus tard' 'the later choice is not labelled'
require_grep_any 'Bilan de la journée' 'the summary is not announced as a bilan'

exit "$fail"
