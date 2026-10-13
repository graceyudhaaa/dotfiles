# Specification-Compliance Review Checklist

Use this when reviewing a SageMaker migration against an approved implementation plan.

## Scope and evidence

1. Read the plan as the contract: required files, task boundaries, path conventions, and acceptance criteria.
2. Inspect the named commits and the current worktree separately. Use `git status --untracked-files=all` and do not treat untracked later-task work as committed evidence.
3. Report findings with severity and exact file/line references. Separate implementation defects, test-coverage gaps, and environment limitations.

## Contract tracing

Trace the complete data contract, not only isolated unit tests:

- extraction schema and stable filename;
- mounted ProcessingInput/output paths;
- classification input discovery and default text-column mapping;
- model result cardinality versus input rows;
- processed CSV and raw JSON schemas;
- pipeline step dependency and explicit AWS action boundaries.

A task can pass its focused tests while the chained default entry points disagree, such as extraction emitting `content` while classification defaults to `Review Text`. Add an end-to-end fixture or a direct schema assertion for every handoff.

## Adversarial checks

Look specifically for silent-success cases:

- valid model JSON with fewer or more records than the batch;
- mixed empty and non-empty source results;
- missing explicit config paths silently falling back to another environment;
- ambiguous input-file discovery;
- malformed or missing output artifacts;
- default CLI arguments that do not consume the preceding task's output.

Require a failed processing step, a clear error, or an explicitly documented empty-output contract. Do not accept `zip()`-based result assembly without a length check when row preservation matters.

## Reproducibility and hygiene

- Confirm pytest/lint/type-check tools are declared in project dependency groups and the lockfile; passing in a pre-populated virtualenv is not proof of clean setup reproducibility.
- Record the actual interpreter version used and compare it with the plan/container/CI version.
- Inspect generated `__pycache__`, `.pyc`, test caches, CSV/JSON outputs, plans, and other untracked files; do not delete or modify review artifacts without authorization.
- Scan tracked files for actual credential values/private keys separately from harmless secret names, ARNs, account IDs, bucket names, and CI variable references.
- Run `git diff --check` and report whitespace failures independently from functional findings.

## Reporting

Lead with blockers and concrete deviations. State exact test commands and outputs without treating focused green tests as proof of full plan compliance. Explicitly say whether the review changed files or performed any AWS execution.
