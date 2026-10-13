# SageMaker pipeline reconnaissance seam

Use this note when mapping a sparse repository or porting a historical SageMaker pipeline without editing source.

## Evidence checklist

1. Read the candidate ref directly with `git ls-tree` and `git show <ref>:<path>`; do not infer that a file on a remote branch exists in the checked-out tree.
2. Record the exact interfaces of the processor builder, pipeline session, processing steps, secret helpers, and configuration loader.
3. Trace one path contract end to end:
   - repository task filename;
   - `ProcessingStep.code`;
   - `ProcessingInput.destination`;
   - container workdir and copied files;
   - loader's SageMaker and local fallback paths;
   - processing output directory;
   - downstream step input path.
4. Search for import-time `upsert`, `start`, scheduling, cloud-client creation, Redshift reads, filesystem writes, and environment-variable indexing.
5. Inspect the target manifest, both lockfiles if present, Dockerfiles, CI, and tests. Compare the declared Python range with every container stage and the dependency installer actually used.

## Minimal offline test seams

- **Config:** inject a temporary TOML path and `ENV`; reset module-global Dynaconf/config caches between tests. Test missing files, environment selection, and AWS-config precedence separately.
- **Extraction:** expose a callable accepting Redshift readers, clock/date, output directory, and optional storage helper. Use fake DataFrames to assert query calls, source labels, concatenation, and CSV output. Avoid importing a script that performs I/O at module scope.
- **Classification:** inject a fake LLM with only the narrow response method used by the processor. Test text cleaning, JSON/fenced-JSON parsing, batch boundaries, input-column names, and result cardinality. If a concrete LLM is imported before constructor injection, patch the import tree first or move that import behind the seam.
- **Pipeline construction:** expose `build_pipeline(...)` returning the pipeline and/or step metadata. Keep `upsert()`, `start()`, scheduling, and secret retrieval outside pure construction. Mock SageMaker classes and secret helpers, then assert pipeline name, task filename, input/output paths, dependencies, processor settings, and tags.

## Failure patterns worth reporting

- Two configuration loaders with different relative-root behavior.
- A processing input mounted at `/opt/ml/processing/config/...` while the task checks `/opt/ml/processing/input/config/...`.
- A singular/plural task filename mismatch between the repository and `ProcessingStep.code`.
- Extraction emitting `content` while classification defaults to a different column such as `Review Text`.
- A missing module-level symbol imported by the concrete LLM client, making fake-client injection ineffective.
- Pipeline modules that perform AWS mutations on import.
- Python requirements newer than the Docker base image, or a Poetry/uv/lockfile mismatch.

Never claim a SageMaker result from local construction or mocks; report only what was actually executed.
