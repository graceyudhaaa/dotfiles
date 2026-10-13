# Migration Path and Interface Contracts

Reusable checklist distilled from a sparse Play Store review migration into a SageMaker Processing pipeline.

## Donor/target inspection

```bash
git status --short --branch
git ls-tree -r --name-only HEAD
git ls-tree -r --name-only origin/<donor-ref>
git show origin/<donor-ref>:<path>
git diff --stat HEAD origin/<donor-ref>
```

Use an explicit donor path allowlist for baseline imports. Compare the target tree after import; remote-branch files are not present locally until deliberately copied.

## Path contract checklist

Trace these values as one chain:

1. Repository task file, e.g. `pipelines/tasks/extract_reviews.py`.
2. `ProcessingStep(code=...)` path; catch singular/plural mismatches.
3. `ProcessingInput(destination=...)` directory.
4. Container working directory and copied package/config files.
5. Loader's expected config path.
6. Processing output source and downstream input destination.

A common safe convention is to mount the TOML directory at `/opt/ml/processing/input/config`, then load `/opt/ml/processing/input/config/settings.toml`. Do not mount to `/opt/ml/processing/config` while the loader checks `/opt/ml/processing/input/config`.

## Import-side-effect audit

Before importing a donor module in tests, inspect whether it performs any of the following at module scope:

- loads secrets or dotenv files;
- constructs a cloud/model/database client;
- creates output directories;
- queries Redshift or object storage;
- constructs a PipelineSession or ProcessorBuilder;
- calls pipeline `upsert()` or `start()`.

Move these actions into `main()` or injected callables. A fake client cannot protect a test when the concrete client is imported or constructed before the injection point.

## Data-contract audit

Compare producer and consumer columns explicitly. In the representative donor, extraction produced `content`, while the existing classifier defaulted to `Review Text`. Resolve this at the task boundary with an explicit text-column argument or a documented normalization step. Test output cardinality so a short model response cannot silently truncate a batch through `zip()`.

## Pipeline test seam

A pure pipeline builder should accept settings, role/session values, paths, and a processor factory. Mock SageMaker and secret helpers in offline tests and assert:

- extraction and classification step names;
- code paths;
- config/input/output destinations;
- dependency ordering;
- image, role, network, environment, and tags;
- no `upsert()` or `start()` during import or construction.

Put mutating operations behind explicit CLI actions and test each action independently with a fake pipeline object.

## Verification commands

```bash
python3 -m compileall -q playstore_review pipelines main.py
python3 -m pytest -q tests/<focused-subset>
git diff --check
git status --short --branch
git show --stat --oneline <verified-commit>
```

Run checks in the parent context after a delegated agent reports completion. Clean generated caches before staging, and never include credentials or plans accidentally in a task commit.
