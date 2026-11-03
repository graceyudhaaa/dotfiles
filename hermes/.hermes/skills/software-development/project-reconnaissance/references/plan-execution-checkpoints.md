# Multi-Step Repository Plan Execution

Use this when asked to carry out a saved implementation plan. Complete one verifiable slice at a time; do not turn the plan into a broad batch of speculative edits.

## Reconcile first

1. Read the full plan, current branch, `HEAD`, and worktree status. Separate verified-complete, incomplete, blocked, and authorization-gated steps. Historical plan state is not current evidence.
2. Preserve pre-existing edits. Identify which files each remaining acceptance criterion owns.
3. Keep external operations (deploy, publish, cloud write, merge) separate from local implementation. A general “execute the plan” does not override an explicit readiness or authorization gate recorded in the plan.

## Execute in checkpoints

1. Order remaining work by dependency. Start with one behavior/configuration contract that can be tested in isolation.
2. For runtime changes, write one focused regression test, run it red for the expected reason, make the minimal change, and run it green before starting the next slice.
3. Before each targeted patch, read the exact surrounding source. Include enough unique context to avoid matching a nested expression or repeated literal. For multi-file patches, keep only independent edits together.
4. Inspect every patch result. If a diff changes a larger expression than intended, or reports new syntax/type diagnostics, stop and reread the file before continuing.
5. After each source edit, run a syntax/import check and its focused test. After each coherent plan phase, run the broader relevant tests and inspect `git diff --check` plus `git status`.
6. Keep live-service tests offline by default: mock service boundaries, mark credentialed tests for explicit opt-in, and prevent accidental unmarked network calls.

## Preserve a safe stopping point

Estimate plan size against available execution time/tool budget before expanding scope. Do not start another phase while the current one has an unverified or malformed edit. If work must stop, leave the checkout syntactically coherent; either finish the current slice or carefully revert only the new incomplete edits while preserving prior user work.

Do not call the plan complete when any acceptance criterion lacks evidence. Report the exact verified scope, failed or unrun commands, remaining steps, and whether an external gate was intentionally left untouched. Never imply a Docker build, deployment, or live execution occurred unless its output was observed.

## Final reconciliation

Compare each plan criterion to an artifact and its verification result. Update project/vault documentation to describe implemented behavior, not future intent. Run the final relevant test/lint/type/lock checks, verify the diff and untracked paths, and do not commit or deploy unless the request explicitly includes that action.