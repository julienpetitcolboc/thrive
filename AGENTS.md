# Thrive

A personal daily task app: a SwiftUI iOS app with a title and a duration per task, a persisted
"Aujourd'hui" list, a paper palette with one accent, no card shadow.

## Commands

The app is an Xcode project generated from `project.yml` by XcodeGen. The GitHub macOS runner
runs these commands; an agent without Xcode cannot build the app locally.

```bash
brew install xcodegen            # once, on the Mac
xcodegen generate                # writes Thrive.xcodeproj from project.yml
xcodebuild -project Thrive.xcodeproj -scheme Thrive \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=latest' build
xcodebuild -project Thrive.xcodeproj -scheme Thrive \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=latest' test
bash tests/acceptance/3/check.sh  # static acceptance checks, run by CI before the build
```

Xcode 16 and an iOS 17+ simulator. UI tests launch the app with `--uitest-reset` to start from an
empty store; a normal launch keeps the saved tasks.

## Structure

- `Thrive/`: SwiftUI app sources (`ThriveApp`, `ContentView`, `TaskStore`, `Theme`).
- `project.yml`: XcodeGen spec with the `Thrive`, `ThriveTests` and `ThriveUITests` targets.
- `tests/acceptance/<issue>/`: locked acceptance tests, written before the code.
  - issue #3: `check.sh` (project/UI/CI contract), `ThriveAcceptanceTests.swift` (store and
    validation) and `ThriveAcceptanceUITests.swift` (add, relaunch, validation, VoiceOver).
- `.github/workflows/`: macOS `ci` (acceptance checks, XcodeGen, build and test) and the shared
  `guards` and `incident` workflows.

## Conventions

- Branches: `feat/<issue>-<topic>`, `fix/<issue>-<topic>`, `chore/<issue>-<topic>`. Commits: Conventional Commits.
- Labels: `type: feature|bug|chore`, `priority: p1|p2|p3`, `status: ready|in progress|blocked`, `needs: decision`.
- Pull requests use the template: Why, What changes, How to verify, Watch out for. See `CONTRIBUTING.md`.
- A PR changes at most 400 lines, tests excluded.
- Never edit an existing test or a committed acceptance test; add a new one.

## Sensitive areas (extra scrutiny in review)

`AGENTS.md`, `CODEOWNERS`, `.github/`, `renovate.json`, the test configuration, `package.json`, the lockfile, and every migration.

## Merging

- Every change goes through a PR; `main` is protected.
- Required checks: `ci`, `guards` and `review`, the verdict posted on the latest commit by the repository's GitHub App. The PR must contain the current tip of `main`.
- No owner approval is required: the review verdict is the decision. The App merges in squash and deletes the branch.
- `CODEOWNERS` routes a review request to the owner on sensitive areas and marks what the Reviewer must scrutinise.

## Deployment

None yet.
