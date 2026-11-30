#!/usr/bin/env bash
# Acceptance checks for issue #4, run on the macOS CI runner before the build.
# They pin the project wiring, the timeline UI contract and the flat time blocks. The behaviour
# (proportions, hour marks, check, remaining time, labels, scrolling) is covered by the two XCTest
# files next to this script; Xcode runs them on the macOS runner.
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

# The new locked tests are wired into the XcodeGen project next to the #3 tests.
require_file project.yml
require_file Thrive/ContentView.swift
require_file Thrive/TaskStore.swift
require_file Thrive/TimelineLayout.swift
require_file Thrive/TimelineView.swift
require_file tests/acceptance/4/ThriveTimelineTests.swift
require_file tests/acceptance/4/ThriveTimelineUITests.swift

if [[ -f "$root/project.yml" ]]; then
  for token in \
    'tests/acceptance/3/ThriveAcceptanceTests.swift' \
    'tests/acceptance/3/ThriveAcceptanceUITests.swift' \
    'tests/acceptance/4/ThriveTimelineTests.swift' \
    'tests/acceptance/4/ThriveTimelineUITests.swift'; do
    grep -Eq -- "$token" "$root/project.yml" || error "project.yml does not declare $token"
  done
fi

# The existing add form and today heading stay in place; the timeline is added, not substituted.
require_grep Thrive/ContentView.swift "Aujourd'hui" "ContentView has no Aujourd'hui heading"
require_grep Thrive/ContentView.swift 'task-title-field' 'ContentView lost the title field identifier'
require_grep Thrive/ContentView.swift 'task-duration-field' 'ContentView lost the duration field identifier'
require_grep Thrive/ContentView.swift 'add-task-button' 'ContentView lost the add button identifier'
require_grep Thrive/ContentView.swift 'validation-message' 'ContentView lost the validation message identifier'
require_grep Thrive/ContentView.swift 'TimelineView' 'ContentView does not show the timeline'

# The store carries the done state and the remaining time.
require_grep Thrive/TaskStore.swift 'isDone' 'the task model has no done state'
require_grep Thrive/TaskStore.swift 'toggleDone' 'the store cannot toggle a task'
require_grep Thrive/TaskStore.swift 'remainingMinutes' 'the store has no remaining time'

# The pure layout carries proportional blocks, hour marks and the block VoiceOver label.
require_grep Thrive/TimelineLayout.swift 'TimelineBlock' 'no TimelineBlock type'
require_grep Thrive/TimelineLayout.swift 'TimelineHourMark' 'no TimelineHourMark type'
require_grep Thrive/TimelineLayout.swift 'accessibilityLabel' 'no block accessibility label'
require_grep Thrive/TimelineLayout.swift 'func blocks' 'no layout blocks function'
require_grep Thrive/TimelineLayout.swift 'func hourMarks' 'no hour marks function'
require_grep Thrive/TimelineLayout.swift 'height' 'no block height'
require_grep Thrive/TimelineLayout.swift 'startMinute' 'no block start minute'

# The view: vertical scrolling, blocks sized by the layout, a toggle, remaining time, hour marks.
require_grep Thrive/TimelineView.swift 'ScrollView\(\.vertical\)' 'the timeline does not scroll vertically'
require_grep Thrive/TimelineView.swift 'TimelineLayout\.blocks' 'the view does not use the layout blocks'
require_grep Thrive/TimelineView.swift 'TimelineLayout\.hourMarks' 'the view does not use the hour marks'
require_grep Thrive/TimelineView.swift 'timeline-block-' 'the blocks have no accessibility identifier'
require_grep Thrive/TimelineView.swift 'timeline-toggle-' 'the blocks have no toggle identifier'
require_grep Thrive/TimelineView.swift 'timeline-remaining' 'the view does not show the remaining time'
require_grep Thrive/TimelineView.swift 'timeline-hour' 'the hour marks have no accessibility identifier'
require_grep Thrive/TimelineView.swift 'offset' 'the hour marks are not positioned on the timeline'
require_grep Thrive/TimelineView.swift '\.strikethrough\(' 'a checked task is not struck through'
require_grep Thrive/TimelineView.swift 'accessibilityLabel' 'the blocks have no VoiceOver label'
require_grep Thrive/TimelineView.swift 'block\.height' 'the block height is not taken from the layout'
require_grep Thrive/TimelineView.swift 'maxWidth: \.infinity' 'the timeline is not width-flexible'

if grep -Eq -- 'ScrollView\(\.horizontal\)' "$root/Thrive/TimelineView.swift" 2>/dev/null; then
  error 'the timeline scrolls horizontally'
fi

# No card shadow and no card border on the time blocks.
if grep -REq -- '\.shadow\(' "$root/Thrive" 2>/dev/null; then
  error 'the app uses a card shadow; the timeline must stay flat'
fi
if grep -Eq -- '\.stroke\(|\.border\(' "$root/Thrive/TimelineView.swift" 2>/dev/null; then
  error 'the timeline draws a card border'
fi

# A fixed width above 320 px would overflow a small phone; the layout must shrink.
while read -r value; do
  [[ -n "$value" ]] || continue
  if (( value > 320 )); then
    error "TimelineView fixes a width of ${value}px, wider than a 320px phone"
  fi
done < <(grep -Eho -- 'frame\(width: *[0-9]+' "$root/Thrive/TimelineView.swift" 2>/dev/null | grep -Eo '[0-9]+$')

# UI tests start from a known store and can seed the scrolling case.
require_grep_any '--uitest-seed' 'the app does not handle the --uitest-seed launch argument'

# The CI still runs the #3 checks and adds the #4 checks before the build.
require_file .github/workflows/ci.yml
require_grep .github/workflows/ci.yml 'tests/acceptance/3/check.sh' 'CI no longer runs the #3 acceptance check'
require_grep .github/workflows/ci.yml 'tests/acceptance/4/check.sh' 'CI does not run the #4 acceptance check'
require_grep .github/workflows/ci.yml 'runs-on: macos' 'CI does not run on macOS'
require_grep .github/workflows/ci.yml 'xcodebuild' 'CI does not use xcodebuild'

exit "$fail"
