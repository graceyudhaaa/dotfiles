# PyTorch Checkpoint-to-ONNX Artifact Contract

Use this reference for a SageMaker post-training export step that converts a `model.tar.gz` checkpoint into inference-ready ONNX files.

## Expected training artifact

A typical SageMaker checkpoint archive contains:

```text
model.tar.gz
├── gandalf_checkpoint_<run_id>.pt
└── training_manifest.json
```

The checkpoint should contain at least:

```python
{
    "user_tower": user_tower.state_dict(),
    "ad_tower": ad_tower.state_dict(),
    "user_feature_dim": int,
    "ad_feature_dim": int,
    "embedding_dim": int,
    "tower_hidden_dim": int,
    "tower_num_layers": int,
}
```

Classifier state, optimizer state, and training-only metadata should not be loaded into the exported inference towers.

## SageMaker pipeline contract

Use a dynamic property reference:

```python
ProcessingInput(
    source=training_step.properties.ModelArtifacts.S3ModelArtifacts,
    destination="/opt/ml/processing/input/model_artifact",
)
```

Do not replace this with an execution-specific URI observed in S3. Publish separate output directories when consumers expect separate stable prefixes:

```python
ProcessingOutput(
    output_name="user_model_output",
    source="/opt/ml/processing/output/users",
    destination=f"{s3_output_uri.rstrip('/')}/models/users/",
)
ProcessingOutput(
    output_name="ad_model_output",
    source="/opt/ml/processing/output/ads",
    destination=f"{s3_output_uri.rstrip('/')}/models/ads/",
)
```

## Safe archive extraction

Before calling `extractall`, reject absolute member names and members whose resolved path escapes the extraction root:

```python
root = extract_dir.resolve()
for member in archive.getmembers():
    target = (root / member.name).resolve()
    if target != root and root not in target.parents:
        raise ValueError(f"Unsafe archive member: {member.name}")
archive.extractall(root)
```

Also reject missing archives, multiple archives, missing checkpoints, and ambiguous checkpoint selection. Prefer the manifest's checkpoint path only after confirming it resolves inside the extracted root.

## Export contract

For each tower:

- opset: 14 unless the runtime contract requires another version;
- dtype: `float32`;
- dummy input: shape `(2, feature_dim)` so dynamic batch is exercised;
- user input/output: `user_features` → `user_embedding`;
- ad input/output: `ad_features` → `ad_embedding`;
- dynamic axis 0 named `batch_size` for both input and output;
- `tower.eval()` before export;
- CPU loading and export;
- `external_data=False` during `torch.onnx.export`.

Normalize and verify single-file output:

```python
model = onnx.load(str(path), load_external_data=True)
onnx.save_model(model, str(path), save_as_external_data=False)
```

Afterward, assert that the ONNX file is non-empty, can be opened by ONNX Runtime, and that no `.data` sidecar exists in the output directory.

## Offline verification matrix

Use a tiny synthetic checkpoint fixture and temporary directories. Verify:

1. both files are produced with stable names;
2. ONNX Runtime accepts batch size 2 or another value different from the export dummy batch;
3. output width equals checkpoint `embedding_dim`;
4. ONNX output is numerically close to the source PyTorch tower for the same input;
5. user and ad feature dimensions come from checkpoint metadata, not hardcoded sample values;
6. unsafe tar paths, missing metadata, duplicate checkpoints, and state-dict shape mismatches fail clearly;
7. no external-data sidecar is present.

Report this offline result separately from any remote SageMaker execution. A passing synthetic test does not prove that the configured AWS image, role, VPC, or S3 permissions work.
