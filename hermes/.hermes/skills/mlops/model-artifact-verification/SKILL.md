---
name: model-artifact-verification
description: "Use when verifying serialized ML artifacts, handoffs, and schema metadata. Preserve lineage and runtime contracts."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [mlops, serialization, transformers, schema, sklearn, verification, debugging]
    related_skills: [systematic-debugging, requesting-code-review, test-driven-development]
---

# Model Artifact Verification

## Purpose

Use this skill when a serialized machine-learning preprocessing artifact loads and runs but produces warnings, schema drift, changed dimensions, or suspicious train/inference behavior. The focus is preserving both numerical fitted state and schema metadata across export and load boundaries.

Core principle: a successful transform is not sufficient evidence that an artifact was restored correctly. Verify metadata, feature order, output shape, values, and warnings.

## When to Use

- A loaded sklearn/PyTorch/feature-processing artifact emits schema or feature-name warnings.
- Exported JSON, pickle, YAML, or model metadata is reconstructed manually.
- Training succeeds but inference warnings or dimensional inconsistencies appear.
- A pipeline contains nested transformers, encoders, scalers, custom converters, or embedding branches.
- A loader restores fitted arrays manually rather than using the original framework serializer.

## Workflow

### 1. Establish a tight, artifact-specific probe

Before changing code, create a minimal reproducible command using the exact artifact and representative input type used by production. For pandas/sklearn paths, capture warnings explicitly:

```python
with warnings.catch_warnings(record=True) as caught:
    warnings.simplefilter("always")
    output = transformer.transform(sample_dataframe)
```

The probe must assert the user's exact symptom, not merely that loading or transformation completes.

### 2. Inspect the artifact contract

Read the serialized artifact and record:

- transformer names and nesting;
- input columns and their ordering;
- fitted attributes such as `categories_`, `scale_`, `center_`, and `feature_names_in_`;
- parameters affecting output shape (`drop`, sparse settings, unknown handling, embedding dimensions);
- expected output dimensions for each branch and the complete pipeline.

Treat the serialized `columns` metadata as part of the train/inference contract, not as optional display information.

### 3. Trace export-to-load symmetry

Compare the exporter and loader field by field:

- Every exported fitted attribute should have a corresponding restoration path.
- Every input-schema field required by the runtime should be restored on the runtime object.
- Distinguish values needed for numerical transformation from metadata used for validation and warnings.
- Check whether a generic fallback assignment overwrites a specific restored attribute.

For sklearn encoders, restoring `categories_` without restoring `feature_names_in_` can leave the transform numerically functional while producing repeated warnings whenever a DataFrame is passed.

### 4. Minimize and test one hypothesis

For a feature-name warning, first compare:

```python
list(encoder.feature_names_in_)
```

with the DataFrame columns passed to `transform()`. If the artifact contains valid string columns and the loaded encoder lacks the attribute, restore the metadata from the artifact. Do not alter categories, feature order, or encoded values as part of this fix.

Preserve fallback behavior for old artifacts that do not contain valid column metadata.

### 5. Add a regression test

The regression test should verify all of these independently:

1. The affected fitted metadata is restored exactly.
2. A representative DataFrame transforms successfully.
3. The output shape remains unchanged.
4. The exact warning is absent.
5. Unknown-category and column-order behavior remains covered when relevant.

Use the smallest artifact fixture possible. Prefer the actual JSON fixture when it is stable and checked in; otherwise build a tiny in-memory artifact that reproduces the loader seam.

### 6. Verify narrowly, then broadly

Run the focused regression test first. Also run an ad-hoc probe when the original report came from a pipeline log, especially if the test fixture does not exercise the same artifact. A safe temporary verification script should be created with an OS-safe `/tmp` temporary path and removed in a `finally` block.

Then run the repository suite. Report focused success separately from unrelated full-suite failures; never describe the full suite as green when it is not.

## PyTorch Checkpoint-to-ONNX Verification

Use this workflow when a SageMaker training step writes a `model.tar.gz` checkpoint and a downstream processing step must publish inference artifacts.

1. Treat the training artifact as a contract, not just a file. Inspect the checkpoint metadata for architecture dimensions, state-dict keys, run ID, and the manifest path before reconstructing a model.
2. Feed the downstream step from `TrainingStep.properties.ModelArtifacts.S3ModelArtifacts`; never hardcode one observed S3 execution URI into a reusable pipeline.
3. Let SageMaker `ProcessingInput` download the archive, then safely extract it. Reject absolute paths and `..` traversal in tar members, and reject missing or ambiguous checkpoint files.
4. Reconstruct the exact model class from repository code and checkpoint metadata. Load on CPU, set evaluation mode, and export only the inference submodels required by consumers (for a two-tower model, verify user and ad towers independently).
5. Preserve the inference contract explicitly: input/output names, feature dimensions, embedding width, dtype, opset, and dynamic batch axes.
6. Validate the serialized result with ONNX Runtime using a nontrivial batch size and compare outputs against the source PyTorch model within a documented tolerance. Loading the ONNX file alone is not enough.
7. If consumers require a single ONNX file, export with external data disabled and normalize the result with `onnx.save_model(..., save_as_external_data=False)`. Assert that no `.data` sidecar is published.

Keep the exporter independently testable with a synthetic checkpoint fixture; offline artifact tests should cover archive safety, metadata failures, state-dict shape mismatches, dynamic batching, numerical equivalence, and absence of external-data sidecars. A remote SageMaker execution is a separate verification scope and must not be implied by local tests. Distinguish checkpoint creation from checkpoint continuation: a training entrypoint that writes `torch.save(...)` but has no prior-checkpoint input, `torch.load(...)`, optimizer/epoch restoration, and continuation test supports artifact capture only, not resumable model training.

For retraining systems, name and verify the three commonly-confused manifest classes separately:

- data-progress manifest: lists completed extraction chunks and resumes data retrieval;
- training checkpoint/metadata: records the saved model state and dimensions;
- inference handoff manifest: binds ONNX models, transformers, schema, dimensions, and S3 lineage.

A valid data-progress manifest does not prove model-training resume or a production inference handoff. For a live environment, check the expected manifest path, validate contiguous chunk indexes and planned-window compatibility, HEAD every referenced object, and then separately verify the checkpoint/export/handoff outputs. Also inspect the deployed SageMaker pipeline definition (for example with `describe-pipeline`): confirm the resume parameter is actually present before starting a resume execution. Repository code can contain a resume parameter while the live pipeline remains an older definition with no parameters.

For production-readiness decisions, separate evidence into two gates: (1) offline proof that the graph, checkpoint contract, exporter, manifest, and consumers align; and (2) explicitly authorized STG/PRD runtime proof that the configured retraining image tag exists, the SageMaker job writes the checkpoint, the exporter publishes a same-run ONNX/transformer/manifest handoff, and inference consumes that exact handoff. Never call production safe based only on the first gate.

See `references/pytorch-onnx-artifact-contract.md` for the concrete checkpoint, pipeline, and validation checklist.

### Long-Running Pipeline Step Isolation

When each SageMaker pipeline step can run for hours and a downstream exporter must be tested against an already-produced artifact:

1. Add a `ParameterString` for the model artifact URI with the observed `model.tar.gz` URI as a deliberate test-cycle default.
2. Keep the training step definition intact, but comment it out of the active `Pipeline(steps=[...])` list; make the exporter the sole active step.
3. When re-enabling the training chain, replace the test parameter source with `retrain_model_step.properties.ModelArtifacts.S3ModelArtifacts`. Do not treat a one-run default URI as the production artifact-flow contract.
4. Keep `pipeline.upsert()` and `pipeline.start()` behind an explicit deployment entry point. Prefer a side-effect-free graph builder for tests; at minimum, importing the module must not publish or start a pipeline.
5. If graph construction still needs secrets or SDK setup at import time, test the active-step list through a source/AST assertion or refactor construction into an injectable builder rather than executing against AWS.

### Processing-Image Dependency Symmetry

If the exporter runs in a custom SageMaker Processing image, declare ONNX/PyTorch dependencies in the project metadata, regenerate the lockfile, and make the Docker build install the same optional export extra. Local tests should invoke that extra explicitly so the test environment matches the Processing image. Keep training-only requirements separate when the training job does not need ONNX.

See `references/retraining-onnx-pipeline-workflow.md` for the tested one-step isolation and verification recipe.

## sklearn Feature-Name Warning Pattern

Warning:

```text
X has feature names, but OneHotEncoder was fitted without feature names
```

Likely boundary:

- input is a pandas DataFrame with named columns;
- encoder was fitted or reconstructed from an array, or its `feature_names_in_` was discarded during manual restoration;
- the transform still runs, so the warning can be easy to overlook.

Preferred restoration when the serialized transformer has valid names:

```python
setattr(
    transformer,
    "feature_names_in_",
    np.asarray(input_columns, dtype=object),
)
```

Use the artifact's per-transformer input columns, not the full pipeline column list. Validate that names are strings before setting `feature_names_in_`.

## Derived Feature-Width and Vocabulary Drift

When an ONNX input dimension changes between environments, the width may be derived from fitted category cardinalities rather than a model constant. Verify the exact model, transformer files, and training manifest from the same run before drawing conclusions; adjacent artifacts in an S3 prefix can be from different runs.

For two-tower retraining pipelines:

1. Inspect both user and ad ONNX input shapes independently with ONNX Runtime.
2. Trace the concatenation formula to each converter: fixed coordinate blocks, repeated embedding limits, price/category bucket cardinalities, and ad/source one-hot cardinalities.
3. Replay the arithmetic against the observed dimensions. This distinguishes an encoder-vocabulary drift from an exporter or concatenation bug.
4. If the desired taxonomy is fixed, pass an explicit ordered category list to every encoder and use `handle_unknown="ignore"`; do not let a small staging window determine `categories_`.
5. Keep the legacy and canonical vocabularies as explicit versioned modes. Default production to the legacy mode during migration, while new/staging runs can use canonical mode. Test each mode's expected user/ad dimensions separately.
6. Add an export-time assertion for both tower widths and publish model, transformers, and manifest as one versioned artifact set. Never pair a checkpoint-derived ONNX file with transformer JSONs copied from another run.

Preserve taxonomy literals exactly. If a requested category string contains punctuation that makes its count ambiguous, clarify the intended grouping before coding rather than silently changing the category value.

See `references/derived-feature-width-vocabulary-drift.md` for the reusable investigation and rollout checklist.

For category-catalog expansion and deep-slug/display-name migration while preserving a legacy production schema, see `references/category-taxonomy-migration.md`.

## Output-Dimension Checks

Warnings and dimensions are separate signals. When a pipeline reports user/ad feature dimensions:

- verify each base transformer output shape independently;
- verify embedding dimensions and repetition limits separately;
- verify concatenation order and total shape;
- do not infer a dimension bug solely from a metadata warning.

A shape assertion such as `assert output.shape == (1, expected_features)` catches accidental changes while the warning assertion catches schema-metadata loss.

## SageMaker Recent-Handoff and ProcessingOutput Verification

When a SageMaker inference ProcessingStep must consume artifacts emitted by a retraining pipeline, verify the handoff as one lineage unit rather than selecting the newest-looking file from multiple prefixes.

1. Identify the exporter’s actual stable contract first. Record the exact S3 prefix, filenames, manifest schema, and whether the prefix is mutable (`recent/`) or immutable (date/run partition). Do not infer the contract from consumer defaults or an old hardcoded model filename.
2. Mount the handoff as one `ProcessingInput` directory when the exporter publishes model, transformers, and manifest together. Apply this to every inference consumer, not only the user path: a separate ads batch-inference pipeline must mount the same `models/recent/` directory rather than falling back to legacy configured S3 files. Avoid separate `models/users/` and `models/ads/` inputs that can silently combine artifacts from different runs.
3. Before loading ONNX or transformers, validate the mounted `training_manifest.json`: supported schema version, exact expected `final_files` set, local presence of every file, and exact expected S3 URI for each payload. Fail closed on missing, extra, malformed, or cross-prefix entries. Reuse the shared verifier so all consumers enforce the same contract.
4. After verification and before inference, emit an observable success log containing the handoff run identifier, relevant feature dimension, and the stable model/transformer filenames. In Processing jobs where logging configuration is uncertain, retain a concise stdout message in addition to structured logging; this makes successful lineage selection visible in CloudWatch logs.
5. Use stable handoff filenames such as `user_tower.onnx` and `ad_tower.onnx`; never retain a timestamped filename from one observed run as the reusable inference contract.
5. Treat `recent/` as a mutable pointer. The manifest proves the lineage of the mounted set, but not immutable reproducibility. If concurrent retraining/inference races matter, pass an immutable archive/run URI or a pipeline parameter after the basic contract is correct.
6. Keep manifest verification side-effect-free and local. The `ProcessingInput` mount already supplies the bytes; a verifier should not add an implicit S3 listing/download that makes offline tests or pipeline graph construction non-deterministic.
7. Separate static/offline proof from live proof. Tests can prove source paths, graph inputs, stable filenames, manifest rejection, and container contracts. Only an explicitly authorized STG execution proves that SageMaker mounted the intended S3 handoff and that the job could publish its output.
8. When reviewing PRD readiness, inspect the live bucket read-only before promotion: confirm the retraining image digest, archive/data-progress manifest, checkpoint/model-output prefix, final/export manifest, and `models/recent/` contents. Missing `training_manifest.json` or empty final/model-output prefixes means the new handoff has not been operationally proven, even if legacy ONNX files exist.
9. If the user asks to review the implementation, leave the working tree uncommitted unless they explicitly request a commit. Report the focused verification and the full-suite result separately; run the full suite to enumerate unrelated failures, but do not broaden the fix to unrelated failures without approval.

SageMaker may create `ProcessingOutput` source directories as root-owned even when the image pre-creates `/opt/ml/processing/output`. Explicitly create the exact child output directory in the task (`output_path.mkdir(parents=True, exist_ok=True)`), then verify the runtime user can write there. If the Processing runtime ownership cannot be controlled, align the image runtime user with the established working target (often root for Processing jobs) rather than assuming parent-directory ownership propagates through a runtime mount.

See `references/sagemaker-recent-handoff-contract.md` for the reusable manifest verifier shape, tests, and static-versus-live verification boundary.

## Empty Downstream Output and Evaluation Handoffs

When a downstream evaluation step reports that a JSON file loaded successfully but contains zero records, trace the producer-to-consumer contract before changing the evaluator. Distinguish these cases explicitly:

1. missing file or mount/path mismatch;
2. malformed JSON or wrong top-level shape;
3. valid empty collection emitted by inference;
4. non-empty producer output rejected by the evaluator's schema/filtering.

For recommendation pipelines, inspect the full path from candidate retrieval through per-user result construction, flattening, serialization, ProcessingOutput publication, ProcessingInput mounting, and evaluation loading. A common silent failure is a producer that treats `no recommendations` as successful validation, serializes `[]`, and only fails in the downstream report step. Log the eligible-user count, users with candidates, final flattened recommendation count, output path, and serialized top-level shape before publishing the file.

Do not “fix” this by making the evaluator accept an empty list unless an empty report is an intentional business outcome. First determine whether zero results indicate an upstream data/model/filtering outage. Add a producer-side contract test for zero-result behavior and an end-to-end path test that catches filename, mount, and schema mismatches. If empty results are valid, make that policy explicit and ensure report generation produces a successful empty report with clear observability rather than a generic `No valid data` exception.

See `references/empty-downstream-output-diagnosis.md` for the reusable tracing checklist and evidence table.

## Pitfalls

- **Only checking that transform succeeds:** metadata can be wrong while numerical execution continues.
- **Suppressing the warning globally:** this hides a schema-contract defect instead of fixing the loader.
- **Restoring only categories/scalers:** fitted numerical state and fitted schema metadata are distinct.
- **Using the full DataFrame schema for a nested transformer:** use the exact columns assigned to that transformer.
- **Changing feature ordering to silence the warning:** restore metadata to match the established training order.
- **Claiming the full suite is green after a focused pass:** report each verification scope separately.
- **Leaving temporary scripts behind:** always clean them up, including on assertion or command failure.

## Data-validation observability at registration boundaries

When a model-registration event must include validation evidence, keep the Great Expectations/Scarlet validation in the dataframe-producing job, persist a JSON result under its existing ProcessingOutput, and make registration consume that artifact as a namespaced payload. Validate the producer's full dataframe rather than slicing away columns needed for missing-column expectations. Use Scarlet's `ValidationResult.to_json()` for JSON-safe serialization, preserve existing scalar metrics, reject missing/malformed artifacts, and keep failed validation non-blocking unless an explicit fail-closed policy is requested. Test the producer helper with injected validator fakes, the writer with a JSON round trip, registration with a mocked client, and pipeline wiring through source/rendered-definition assertions when import has cloud side effects. See `references/data-validation-observability.md` for the artifact schema and exact test seams.

## Completion Checklist

- [ ] Exact user symptom reproduced or a focused red-capable probe documented.
- [ ] Artifact JSON and export/load code inspected.
- [ ] Root cause isolated to a specific metadata or fitted-state boundary.
- [ ] One minimal root-cause fix implemented.
- [ ] Regression test checks metadata, output shape, and warning behavior.
- [ ] Focused test passes.
- [ ] Ad-hoc exact-artifact verification passes when applicable.
- [ ] Full-suite status reported accurately, including unrelated failures.
- [ ] No temporary verification files remain.

## Support Reference

See `references/serialized-transformer-metadata.md` for the concise sklearn JSON reproduction and verification recipe.
