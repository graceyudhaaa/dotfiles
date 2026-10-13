# Manual STG training notebook checklist

Use this reference when a user wants a notebook to inspect a SageMaker training path manually.

## Required behavior

- Set `os.environ["ENV"] = "stg"` before importing `load_config()`.
- Print the resolved STG pipeline name, artifact URI, category-bucket count, and raw-mapping count.
- Use a configurable local directory such as `experiments/data/stg/`; require `manifest.json`, `ad_transformer.json`, `user_transformer.json`, `keys.npy`, and `embeddings.npy`.
- Do not silently download inputs, use production artifacts, upsert a pipeline, start an AWS execution, publish artifacts, or deploy a model.
- Set `RUN_TRAINING = False` by default. Bound the manual run with `MAX_TRAIN_BATCHES`, `MAX_VALIDATION_BATCHES`, `EPOCHS`, `BATCH_SIZE`, and `NUM_WORKERS`.
- Construct the repository's real `UserTransformer`, `AdTransformer`, `S3RecDataset`, `Tower`, `ClusterClassifier`, and `Trainer`; do not create a second training implementation.
- Print user/ad feature shapes before any training cell runs.
- If the STG smoke manifest has one chunk and validation is empty, reuse the training chunk for validation and print that this is not a quality measurement.
- Keep the notebook’s final interpretation explicit: feature dimensions and mapping behavior are being checked, not model quality or deployment readiness.

## Validation

Run a standard-library syntax check over every code cell after removing IPython magic lines:

```bash
uv run python - <<'PY'
import ast, json
from pathlib import Path
nb = json.loads(Path("experiments/manual_stg_training.ipynb").read_text())
for index, cell in enumerate(nb["cells"], 1):
    if cell["cell_type"] == "code":
        source = "\n".join(
            line for line in "".join(cell["source"]).splitlines()
            if not line.lstrip().startswith("%")
        )
        ast.parse(source, filename=f"cell_{index}")
print(f"valid notebook: cells={len(nb['cells'])}")
PY
```

This proves notebook structure and Python syntax only. It does not prove that the manifest, S3 URIs, credentials, transformer artifacts, or training runtime are valid. Keep those claims separate and run the notebook only after the user supplies/approves the STG inputs.
