# Thrive

## Commands

No code yet. The commands (install, lint, typecheck, test, build) arrive with the first ticket and are listed here.

`ci` checks that the standard files are present and that every JSON file parses. The project's own checks replace it with the first ticket.

## Structure

- `.github/` workflows, issue and pull request templates.
- `tests/acceptance/` one folder per issue, holding the acceptance tests written before the code.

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
