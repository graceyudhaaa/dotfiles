---
name: training-pipeline-porting
description: "Use when porting ML training pipelines across repositories."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [machine-learning, pytorch, sagemaker, repository-porting, regression-testing]
    related_skills: [test-driven-development, systematic-debugging, requesting-code-review]
---

# Training Pipeline Porting

## Purpose

Port a historical or reference ML training process into a new repository or managed training environment while preserving existing fixes and producing a runnable, verified artifact. This is a class-level workflow for PyTorch/two-tower models, streaming datasets, and SageMaker-style source packaging; adapt the details to the target project.

## Trigger

Use when model, loss, trainer, data-loader, or training-entrypoint code must move between repositories or into a SageMaker training source without regressing a prior fix.

## Workflow

### 1. Establish the baseline and protection boundary

- Inspect the source and target repositories before editing.
- Record the source model/loss/trainer files, package names, imports, entrypoint, dependency files, and tests.
- Inspect `git status` and the target diff before changing anything.
- Identify the previous fix explicitly: dependency constraints, transformer behavior, data-loading behavior, or runtime workaround.
- Preserve that fix in place; do not replace a working target implementation wholesale with the historical source.

### 2. Port the smallest complete package slice

Move the model, loss, and trainer components together when they form one execution unit. Add target-package exports so the entrypoint can import stable names. Adapt imports from the old package namespace to the target namespace and retain any target-specific data or transformer code.

For a PyTorch two-tower process, the minimum slice is:

- user tower and ad/item tower;
- cluster classifiers, if used by the objective;
- alignment and compactness losses;
- trainer and optimizer orchestration;
- package `__init__.py` exports;
- runtime dependencies in the actual training requirements file.

Do not stop at copying files: wire the entrypoint to build loaders, infer feature dimensions from a real batch, construct models, train, and write model artifacts.

### 3. Make streaming training safe

Treat `IterableDataset`/streaming loaders as first-class. A streaming loader may not implement `len()`, so count batches during iteration and reject empty train or validation streams explicitly. Add a replayable batch limiter controlled by an environment variable for a one-batch smoke test; do not bake the limiter into the production run.

Use container-safe runtime behavior:

- `from tqdm import tqdm`, not notebook-only progress helpers;
- AMP enabled only for CUDA (`device.type == "cuda"`);
- CPU fallback must execute a real optimizer step;
- `pin_memory` should be enabled only when CUDA is available;
- `persistent_workers` only when `num_workers > 0`;
- include every runtime import, such as `torch` and `tqdm`, in the training requirements copied into the SageMaker source.

### 4. Handle optimizer graph ordering deliberately

If classifier and tower optimizers share parameters or computation graphs, an optimizer step can invalidate tensors needed by a later backward pass. Either use disjoint parameter groups with a documented update order or detach classifier assignments before the later tower loss backward pass. Add a regression test that performs an actual CPU training step; import-only tests will not catch this failure.

Prefer explicit, named hyperparameters and save them with the checkpoint. Preserve historical defaults unless the new condition requires a deliberate change.

### 5. Package and persist artifacts

Verify the SageMaker pipeline copies the complete target package tree and the training requirements file into `source_dir`. The entrypoint should save under `SM_MODEL_DIR` (with a local fallback only for development), including:

- a checkpoint containing all required tower/classifier state dictionaries;
- feature dimensions and architecture settings;
- run identifier, device, batch size, epochs, and learning rate;
- a JSON manifest pointing to the checkpoint.

### 6. Verify in layers

Run, in order:

1. syntax/AST compilation of every changed Python file;
2. package import checks;
3. focused model/loss shape and finite-value tests;
4. a synthetic one-epoch CPU smoke test with a loader that has no `len()`;
5. relevant existing test subsets;
6. the full test suite, classifying failures by whether changed files are involved;
7. a source-package simulation if the deployment pipeline constructs a temporary archive.

A remote SageMaker run is a separate final verification step and must not be claimed unless it was actually launched and observed.

## Manual retraining notebooks must exercise refitting

When a notebook is intended to validate retraining behavior, loading previously exported transformer artifacts is not sufficient. Put an explicit transformer-refitting call before dataset/model construction, with a safe opt-in flag such as `RUN_REFIT = False` by default. The refit call must use the same manifest, source transformer URIs, category vocabulary, and data-column contract as the production retraining task, then point subsequent training cells at the newly written local artifacts. Keep publication, deployment, and SageMaker job submission out of the notebook unless separately and explicitly enabled.

For category/statistics refits, add regression coverage for legacy slugs, canonical display names, missing/unknown values, and empty history arrays. A successful S3 download does not prove the refit succeeded: inspect the derived arrays before fitting scalers/encoders and report any zero-row fallback explicitly.

## Regression and reporting rules

- Report the exact files changed and distinguish them from pre-existing working-tree modifications.
- State which prior fix was preserved and how it was checked.
- Distinguish focused tests, ad-hoc smoke tests, and the full suite.
- If unrelated tests fail, report their count and areas instead of claiming success or silently fixing unrelated code.
- Never present synthetic training output as evidence that the real S3/SageMaker data path works.

## Pitfalls

- Copying source modules while leaving imports pointed at the old package.
- Porting only model files while leaving the entrypoint in a debug-only state.
- Calling `len()` on a streaming loader.
- Using `tqdm.notebook` in a headless training container.
- Enabling CUDA AMP unconditionally on CPU instances.
- Updating classifier parameters and then backpropagating through the stale classifier graph.
- Adding dependencies to the project development group but not to the requirements file actually installed by SageMaker.
- Treating unrelated full-suite failures as regressions from the port.

## References

- `references/streaming-training-port.md` — concrete PyTorch/SageMaker port checklist, graph-ordering failure mode, and verification recipe.

## Completion checklist

- [ ] Source and target baselines inspected.
- [ ] Existing fix identified and preserved.
- [ ] Model, loss, trainer, exports, and entrypoint wired together.
- [ ] Streaming loader works without `len()`.
- [ ] CPU synthetic optimizer-step test passes.
- [ ] Runtime dependencies are present in the deployed requirements file.
- [ ] Checkpoint and manifest are written under `SM_MODEL_DIR`.
- [ ] Focused and relevant regression tests pass.
- [ ] Full-suite failures, if any, are honestly classified.
- [ ] Remote training is not claimed without real execution evidence.
