---
name: model-artifact-verification
description: "Verify serialized ML artifacts and fitted schema metadata."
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

Keep the exporter independently testable with a synthetic checkpoint fixture; offline artifact tests should cover archive safety, metadata failures, state-dict shape mismatches, dynamic batching, numerical equivalence, and absence of external-data sidecars. A remote SageMaker execution is a separate verification scope and must not be implied by local tests.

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

## Output-Dimension Checks

Warnings and dimensions are separate signals. When a pipeline reports user/ad feature dimensions:

- verify each base transformer output shape independently;
- verify embedding dimensions and repetition limits separately;
- verify concatenation order and total shape;
- do not infer a dimension bug solely from a metadata warning.

A shape assertion such as `assert output.shape == (1, expected_features)` catches accidental changes while the warning assertion catches schema-metadata loss.

## Pitfalls

- **Only checking that transform succeeds:** metadata can be wrong while numerical execution continues.
- **Suppressing the warning globally:** this hides a schema-contract defect instead of fixing the loader.
- **Restoring only categories/scalers:** fitted numerical state and fitted schema metadata are distinct.
- **Using the full DataFrame schema for a nested transformer:** use the exact columns assigned to that transformer.
- **Changing feature ordering to silence the warning:** restore metadata to match the established training order.
- **Claiming the full suite is green after a focused pass:** report each verification scope separately.
- **Leaving temporary scripts behind:** always clean them up, including on assertion or command failure.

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
