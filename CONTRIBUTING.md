# Contributing

## Branches

`feat/<issue>-<topic>`, `fix/<issue>-<topic>`, `chore/<issue>-<topic>`.

## Commits

Conventional Commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`.

## Labels

`type: feature|bug|chore`, `priority: p1|p2|p3`, `status: ready|in progress|blocked`, `needs: decision`.

## A pull request

1. One PR per issue, with the template: Why, What changes, How to verify, Watch out for.
2. `ci` and `guards` must be green; the review verdict is posted by the repository's GitHub App.
3. At most 400 changed lines, tests excluded. Split above that.
4. Never edit an existing test; add a new one.
5. A PR touching a path listed in `CODEOWNERS` gets extra scrutiny in review, and the owner is requested as reviewer.
6. Squash only; the App merges and deletes the branch.
