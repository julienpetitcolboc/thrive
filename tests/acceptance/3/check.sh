#!/usr/bin/env bash
# Acceptance checks for issue #3, run on the macOS CI runner before the build.
# They pin the project structure, the UI contract and the CI itself. The behaviour (add, persist,
# validation, VoiceOver) is covered by the two XCTest files next to this script.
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
  elif ! grep -Eq "$pattern" "$root/$file"; then
    error "$message ($file)"
  fi
}
require_grep_any() {
  local pattern="$1" message="$2"
  if ! grep -REq "$pattern" "$root/Thrive" 2>/dev/null; then
    error "$message"
  fi
}

# The app project, generated from project.yml by XcodeGen (no binary project in git).
require_file project.yml
require_file Thrive/ThriveApp.swift
require_file Thrive/ContentView.swift
require_file Thrive/TaskStore.swift
require_file Thrive/Theme.swift
require_file tests/acceptance/3/ThriveAcceptanceTests.swift
require_file tests/acceptance/3/ThriveAcceptanceUITests.swift

# XcodeGen: an app target, a unit test target and a UI test target, with the locked acceptance files.
require_file project.yml
if [[ -f "$root/project.yml" ]]; then
  for token in 'Thrive' 'ThriveTests' 'ThriveUITests' 'tests/acceptance/3/ThriveAcceptanceTests.swift' 'tests/acceptance/3/ThriveAcceptanceUITests.swift'; do
    grep -Eq "$token" "$root/project.yml" || error "project.yml does not declare $token"
  done
fi

# SwiftUI entry point.
require_grep Thrive/ThriveApp.swift '@main' 'the app has no @main entry point'
require_grep Thrive/ThriveApp.swift 'WindowGroup' 'the app has no SwiftUI window'

# The screen: French labels, the fixed accessibility identifiers and labels of the UI tests.
require_grep Thrive/ContentView.swift "Aujourd'hui" "the screen has no Aujourd'hui heading"
require_grep Thrive/ContentView.swift 'task-title-field' 'the title field has no accessibility identifier'
require_grep Thrive/ContentView.swift 'task-duration-field' 'the duration field has no accessibility identifier'
require_grep Thrive/ContentView.swift 'add-task-button' 'the add button has no accessibility identifier'
require_grep Thrive/ContentView.swift 'validation-message' 'the validation message has no accessibility identifier'
require_grep Thrive/ContentView.swift 'Titre de la tâche' 'the title field has no VoiceOver label'
require_grep Thrive/ContentView.swift 'Durée en minutes' 'the duration field has no VoiceOver label'
require_grep Thrive/ContentView.swift 'Ajouter la tâche' 'the add button has no VoiceOver label'
require_grep Thrive/ContentView.swift 'Titre' 'the title input is not labelled'
require_grep Thrive/ContentView.swift 'Durée' 'the duration input is not labelled'

# The model: validation messages and persistence through UserDefaults.
require_grep Thrive/TaskStore.swift 'class TaskStore' 'no TaskStore type'
require_grep Thrive/TaskStore.swift 'UserDefaults' 'the store does not persist in UserDefaults'
require_grep Thrive/TaskStore.swift 'emptyTitle' 'no empty-title validation'
require_grep Thrive/TaskStore.swift 'invalidDuration' 'no invalid-duration validation'
require_grep Thrive/TaskStore.swift 'LocalizedError' 'validation errors are not localized'
require_grep Thrive/TaskStore.swift 'func add\(' 'the store has no add function'
require_grep Thrive/TaskStore.swift 'func tasks\(' 'the store has no per-day task list'

# UI tests start from a known empty store.
require_grep_any 'uitest-reset' 'the app does not handle the --uitest-reset launch argument'

# Paper palette, one accent, no card shadow.
require_grep Thrive/Theme.swift 'paper' 'the theme has no paper colour'
require_grep Thrive/Theme.swift 'ink' 'the theme has no ink colour'
require_grep Thrive/Theme.swift 'accent' 'the theme has no accent colour'
require_grep_any 'Theme\.paper' 'the screen does not use the paper background'
require_grep_any 'Theme\.accent' 'the screen does not use the single accent colour'
if grep -REq '\.shadow\(' "$root/Thrive" 2>/dev/null; then
  error 'the app uses a card shadow; the screen must stay flat'
fi

# The CI builds and tests on macOS, from the generated project.
require_file .github/workflows/ci.yml
require_grep .github/workflows/ci.yml 'runs-on: macos' 'CI does not run on a macOS runner'
require_grep .github/workflows/ci.yml 'xcodegen' 'CI does not generate the Xcode project'
require_grep .github/workflows/ci.yml 'xcodebuild' 'CI does not use xcodebuild'
require_grep .github/workflows/ci.yml 'build test|test ' 'CI does not build and test the app'
require_grep .github/workflows/ci.yml 'tests/acceptance/3/check.sh' 'CI does not run this acceptance check'

# The build and test commands are documented for the next person.
require_grep AGENTS.md 'xcodegen generate' 'AGENTS.md does not document xcodegen generate'
require_grep AGENTS.md 'xcodebuild' 'AGENTS.md does not document xcodebuild'
require_grep AGENTS.md 'test' 'AGENTS.md does not document the test command'

exit "$fail"
