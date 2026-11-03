# Retraining package layout and local-flow verification

Use this contract when reorganizing a retraining repository or adding a manual STG notebook.

## Source layout

Keep `pipelines/<feature>/` executable-only: pipeline definitions, `tasks/` entrypoints invoked by SageMaker ProcessingStep, and thin CLI wrappers. Put reusable retraining code under the application package, grouped by domain. For Gandalf:

```text
gandalf/retraining/
  __init__.py
  artifacts.py
  data.py
  embedding.py
  queries.py
  transformers.py
```

Do not leave duplicate root modules such as `gandalf/retraining_data.py`, and do not create a general-purpose `pipelines/retraining/utils/` directory. After moving modules, update production, test, and notebook imports; search for old import paths and filenames; remove generated caches; import/compile renamed modules; and run focused tests, Ruff, and `git diff --check`. A passing focused test does not prove stale imports or duplicate files are gone.

## Manual local/STG retraining flow

A validation notebook should recreate task boundaries without constructing or starting the AWS pipeline graph:

```text
get user data -> local chunks and manifest -> local ad embeddings
-> transformer refit from local inputs -> local training -> local ONNX export
```

Use opt-in flags defaulting to `False` for database reads, Bedrock calls, refitting, training, and ONNX export. Call production task-level functions where practical, write local artifacts, and refit before dataset/model construction. Loading an existing S3 transformer artifact is not a refit test.

Keep S3 uploads, SageMaker submission, pipeline upsert, and deployment disabled in the local notebook. If live STG retrieval or Bedrock is explicitly enabled, record exact paths and redact credentials. Ensure embeddings cover every ad ID used by training; filtering only the refit sample can hide later transformation failures. Prefer a complete artifact, or define and test a deliberate missing-embedding policy.
