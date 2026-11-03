# Retraining ONNX Pipeline Workflow

Use this reference when a retraining pipeline has a completed SageMaker training artifact but the training step is too long to include in the current test cycle.

## Tested workflow

1. Add a `ModelArtifactS3Uri` `ParameterString` whose default is the known completed artifact URI. This is a test-cycle input override, not a replacement for the eventual TrainingStep property flow.
2. Keep `RetrainModelStep` defined for later chaining, but comment it out of the active `Pipeline(steps=[...])` list. Leave only `ExportOnnxModelsStep` active.
3. Give the Processing step a `ProcessingInput` destination such as `/opt/ml/processing/input/model_artifact`; the exporter should accept either the downloaded archive or a directory containing exactly one archive.
4. Safely extract the archive, resolve the checkpoint by manifest basename, reconstruct both towers from checkpoint dimensions/state dicts, and export under `models/users/` and `models/ads/`.
5. Validate ONNX Runtime input/output names, dynamic batch axes, numerical equivalence with PyTorch, and the absence of `.data` sidecars.
6. Put `pipeline.upsert()` and `pipeline.start()` behind an explicit `__main__` deployment guard. Do not run AWS deployment or execution as part of local verification.

## Verification scopes

- Focused tests: synthetic `model.tar.gz`, unsafe tar member, missing checkpoint, ambiguous checkpoints, numerical ONNX equivalence, task paths, and active-step assertions.
- Ad-hoc verification: create a fresh OS-safe `/tmp/hermes-verify-*` script, run it with the export dependency extra, assert the same contract, and remove it after the command completes.
- Repository suite: report focused results separately from unrelated failures. A focused green result does not make a failing repository suite green.

## Dependency symmetry

The Processing image must install the same ONNX/PyTorch optional export extra used by local tests. Regenerate the lockfile after metadata changes; use the project lock command rather than relying on an unsupported extra flag for the lock operation.
