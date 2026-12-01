#!/usr/bin/env bash
# Acceptance checks for issue #5, run on the macOS CI runner before the build.
# They pin the project wiring and the capacity UI contract. The behaviour (92 %, overflow choices,
# postpone, later, recalculation) is covered by the two XCTest files next to this script.
# The CI workflow is intentionally not modified by this test commit: it runs the XCTest targets from
# project.yml, but this script has to be run by hand until the workflow is updated.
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

# The new locked tests are wired into the XcodeGen project next to #3 and #4.
require_file project.yml
require_file tests/acceptance/5/ThriveCapacityTests.swift
require_file tests/acceptance/5/ThriveCapacityUITests.swift
if [[ -f "$root/project.yml" ]]; then
  for token in \
    'tests/acceptance/3/ThriveAcceptanceTests.swift' \
    'tests/acceptance/3/ThriveAcceptanceUITests.swift' \
    'tests/acceptance/4/ThriveTimelineTests.swift' \
    'tests/acceptance/4/ThriveTimelineUITests.swift' \
    'tests/acceptance/5/ThriveCapacityTests.swift' \
    'tests/acceptance/5/ThriveCapacityUITests.swift'; do
    grep -Eq -- "$token" "$root/project.yml" || error "project.yml does not declare $token"
  done
fi

# The store: capacity, gauge, overflow task, the two day actions and the later list.
require_grep Thrive/TaskStore.swift 'capacityMinutes' 'the store has no capacity'
require_grep Thrive/TaskStore.swift 'setCapacity' 'the capacity cannot be changed'
require_grep Thrive/TaskStore.swift 'capacityGauge' 'the store has no capacity gauge'
require_grep Thrive/TaskStore.swift 'overflowTask' 'the store does not name the overflowing task'
require_grep Thrive/TaskStore.swift 'postponeToTomorrow' 'no postpone-to-tomorrow action'
require_grep Thrive/TaskStore.swift 'moveToLater' 'no move-to-later action'
require_grep Thrive/TaskStore.swift 'laterTasks' 'no Plus tard list'
require_grep Thrive/TaskStore.swift 'isLater' 'the task has no later state'

# The pure gauge: used, capacity, rounded percent, overflow and its VoiceOver label.
require_grep_any 'CapacityGauge' 'no CapacityGauge type'
require_grep_any 'usedMinutes' 'the gauge has no used minutes'
require_grep_any 'overflowMinutes' 'the gauge has no overflow minutes'
require_grep_any 'isOver' 'the gauge has no overflow state'
require_grep_any 'accessibilityLabel' 'the gauge has no VoiceOver label'

# The screen: gauge, capacity field and save button, overflow choices, later rows.
require_grep_any 'capacity-gauge' 'no capacity gauge identifier'
require_grep_any 'capacity-field' 'no capacity field identifier'
require_grep_any 'capacity-save' 'no capacity save button identifier'
require_grep_any 'capacity-overflow' 'no overflow prompt identifier'
require_grep_any 'capacity-choice-postpone' 'no postpone choice identifier'
require_grep_any 'capacity-choice-remove' 'no remove choice identifier'
require_grep_any 'capacity-choice-cancel' 'no cancel choice identifier'
require_grep_any 'later-task-' 'the Plus tard rows have no identifier'
require_grep_any 'Décaler à demain' 'the postpone choice is not labelled'
require_grep_any 'Retirer de la journée' 'the remove choice is not labelled'
require_grep_any 'Annuler' 'the cancel choice is not labelled'
require_grep_any 'Plus tard' 'the Plus tard section is not labelled'

exit "$fail"
