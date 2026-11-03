# Training-Output and ONNX-Export Contract Verification (SageMaker retraining)

Companion to `recent-archive-artifact-layouts.md` — covers the DOWNSTREAM half
of a retraining pipeline: what the training step must write, how the export
step consumes it, and the final handoff. Validated on gandalf-sagemaker
(branch DWH-6032) while verifying a successful staging run against the agreed
format.

## Training output contract (PyTorch TrainingStep)

1. Checkpoint saved under `SM_MODEL_DIR` (`/opt/ml/model`) named
   `gandalf_checkpoint_<run_id>.pt` with a timezone-aware run id
   (Asia/Jakarta `%Y%m%d_%H%M%S`). Must contain: both tower `state_dict`s,
   cluster classifiers, and the integer dims the exporter validates
   (`user_feature_dim`, `ad_feature_dim`, `embedding_dim`, `tower_hidden_dim`,
   `tower_num_layers`, `num_clusters`, `classifier_hidden_dim`,
   `classifier_num_layers`).
2. `training_manifest.json` written beside it: `run_id`, `checkpoint` path,
   `device`, `batch_size`, `epochs`, `max_batches`, dims, `learning_rate`.
3. SageMaker tars `SM_MODEL_DIR` into `model.tar.gz` at
   `s3://<bucket>/retraining/model-output/<TrainingStep-job>/output/`.
   The export step must consume the step PROPERTY
   (`retrain_model_step.properties.ModelArtifacts.S3ModelArtifacts`), never a
   hardcoded URI; a static settings URI may exist only as the default for a
   registered `ParameterString`.
4. Post-training teardown must run AFTER the checkpoint/manifest are saved:
   `loader.shutdown()` -> `gc.collect()` -> `pyarrow.fs.finalize_s3()`.
   Without it, pyarrow's S3 filesystem segfaults (exit 139) at interpreter
   exit. Assert ordering in a source-level regression test
   (`source.index("finalize_s3()") > source.index("Saved manifest")`).

## ONNX export contract

1. Safe extraction: reject symlinks/hardlinks, absolute or `..` member paths,
   ambiguous archives, missing checkpoints; resolve the checkpoint via the
   training manifest's `checkpoint` field before falling back to a unique
   `gandalf_checkpoint_*.pt` glob.
2. Load with `torch.load(weights_only=True)`; validate required fields with a
   strict positive-integer check (reject bools/floats); verify state dicts
   match the reconstructed architecture.
3. One self-contained ONNX file per tower: opset 14, constant folding,
   `external_data=False`, dynamic batch axis on input AND output. Names:
   `user_features -> user_embedding`, `ad_features -> ad_embedding`.
4. Validate with ONNX Runtime (`CPUExecutionProvider`): exactly one input and
   one output with the expected names and a dynamic (string) batch dimension.
   Assert each output directory contains exactly one `.onnx` file so external
   data files cannot leak out.
5. Final handoff = exactly five files at `<output>/YYYY/MM/final/`:
   `user_tower.onnx`, `ad_tower.onnx`, `user_transformer.json`,
   `ad_transformer.json`, `training_manifest.json` (schema_version 1). Raise
   if the directory contains anything outside the five-file set. The handoff
   manifest is also uploaded to
   `s3://<bucket>/retraining/final/training_manifest.json`.
6. Models ProcessingOutput publishes to a stable root (`s3://<bucket>/models/`);
   the task computes `YYYY/MM` at runtime (pipeline source must contain no
   `strftime` — assert the negative).

## Focused verification commands (what actually proves the contract)

```bash
uv run pytest tests/pipelines/retraining/ -q                      # full retraining suite
uv run pytest tests/pipelines/retraining/test_export_onnx_models.py \
  tests/pipelines/retraining/test_export_onnx_task.py \
  tests/pipelines/retraining/test_final_handoff.py \
  tests/gandalf/test_train_shutdown.py \
  tests/gandalf/test_train_chunk_split.py \
  tests/test_container_contract.py -q                            # training-output + ONNX slice
uv run python3 -m compileall -q <pkg-dirs> && git diff --check
uvx --from ruff ruff check <changed files>      # report pre-existing findings separately
uvx ty check <changed files>                    # unused # ty:ignore = pre-existing
```

The export test is high-value because it runs a REAL torch -> ONNX export and
asserts numeric equivalence against the original towers (rtol=1e-4) — not a
mock. Full-suite runs: report pre-existing unrelated failures separately
(verify by stash + re-run on base commit) rather than attributing them to the
change under test.

## Vault documentation pattern

After verification, the user expects a vault note (Obsidian, `bruh-vault`
`Works/Projects/` for cross-ticket project notes): agreed contract, verified
flow, exact commands + pass counts, expected staging S3 locations, and a
PASS verdict explicitly scoped as "executable-contract verification, not
independent AWS read-back". List the remaining operational sign-off reads
(actual S3 keys, object contents, manifest URI resolution) as follow-up, and
never claim a deployed run was verified when only offline tests were run.
