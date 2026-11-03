---
name: standalone-retraining-notebooks
description: "Use when creating standalone retraining notebooks."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [retraining, notebooks, mlops, artifacts, onnx, sagemaker, offline]
    related_skills: [sagemaker-pipeline-migration, test-driven-development, project-reconnaissance]
---

# Standalone Retraining Notebooks

Use this skill when a user asks for a manually runnable model-training notebook that follows a retraining flow but must not reuse the existing retraining notebook, task implementation, serialized transformers, embeddings, checkpoints, or exporter. The notebook is an independent experiment harness whose artifact boundary is explicit and whose AWS operations are opt-in.

## Core contract

- Treat the user's literal S3 URIs as an input contract. Preserve them exactly in the notebook and tests; do not normalize `s3://bucket/key`, insert `recent/`, infer a manifest, or substitute production paths.
- Distinguish the allowed reused inputs from the code path. A request may prohibit reuse of retraining code and generated model artifacts while explicitly allowing supplied `all_ads_text.parquet`, `embeddings.npy`, or `keys.npy`. Download and validate those inputs read-only; do not regenerate them or call Bedrock when supplied embeddings are authoritative.
- Build notebook-local stages when “from scratch” is requested: data materialization, supplied-artifact validation, fresh transformer fitting, split-specific transformation, fresh dataset iteration, model/training loop, checkpoint writing, ONNX export, and final handoff assembly.
- Keep the whole-chunk split explicit and deterministic. For seven ordered daily chunks, assert five train chunks, one validation chunk, and one test chunk. Do not silently replace it with row-level random splitting.
- Use a local output root and never publish generated artifacts by default. Separate flags for downloads, fitting, training, ONNX export, and upload; default all to disabled. If upload is outside scope, make the path unsupported rather than merely undocumented.

## Workflow

1. Inspect the repository's model input/output expectations and dependency groups, but do not import or call the existing retraining implementation in the standalone notebook. Use the existing code only as compatibility evidence when the request requires matching an inference contract.
2. Write a static notebook contract test first. Assert literal data/artifact URIs, split boundaries/counts, required notebook-local stage names, forbidden imports/calls to existing retraining helpers, expected final filenames, and absence of S3-write/SageMaker deployment APIs. Run it RED before creating the notebook.
3. Create a minimal notebook bootstrap that resolves the repository root from either the root or `experiments/`, defines a local output directory, and sets all expensive/external flags false.
4. Implement one strict read-only downloader for explicitly listed S3 files. Validate URI scheme/bucket/key and local existence. Never add an implicit fallback to another artifact prefix.
5. Validate supplied ad text and embedding arrays before transformation: non-empty ad table, unique keys, equal key/embedding row counts, expected embedding width, finite values, and a clear missing-file error. Keep supplied arrays immutable.
6. Fit fresh transformers using training chunks only. When the notebook must mirror production refitting, use an actual `sklearn.compose.ColumnTransformer`, not a dictionary/spec approximation. Pin the repository's canonical L2 vocabulary (currently `CANONICAL_L2_CATEGORIES`, 75 values), normalize raw and historical category values through the production mapping, and use `OneHotEncoder(categories=[L2_CATEGORIES], handle_unknown="ignore")` so a seven-day window cannot shrink the model width. Serialize fitted encoder attributes (`categories_`, `_n_features_outs`, `drop_idx_`, and related state) and verify the JSON can be reconstructed by the production loader; do not emit unsupported transformer types in an inference handoff. Transform validation/test only after fitting and assert matching feature widths and finite outputs.
7. Stream transformed chunks through a notebook-local batch iterator. Keep train/validation/test loaders separate, bounded, and replayable for multi-epoch training. Assert each required partition yields data before training.
8. Define fresh local model/trainer code when reuse is prohibited. Preserve only the requested architecture contract and hyperparameters; write a portable checkpoint manifest with split URIs, row counts, dimensions, seed, and hyperparameters.
9. Export fresh ONNX models locally, validate them with ONNX Runtime on a transformed held-out batch, copy only the expected transformer JSON files, and assert the exact five-file handoff: `user_tower.onnx`, `ad_tower.onnx`, `user_transformer.json`, `ad_transformer.json`, and `training_manifest.json`.
10. Parse every code cell after stripping Jupyter magics and execute the notebook once with all flags disabled. Report static/dry-run evidence separately from live S3, Bedrock, training, endpoint, or SageMaker evidence.

## Verification commands

```bash
uv run pytest tests/experiments/test_<notebook>.py -q
uv run python - <<'PY'
import ast, json
from pathlib import Path
path = Path("experiments/<notebook>.ipynb")
notebook = json.loads(path.read_text())
for index, cell in enumerate(notebook["cells"]):
    if cell["cell_type"] != "code":
        continue
    source = "\n".join(line for line in "".join(cell["source"]).splitlines() if not line.lstrip().startswith(("%", "!")))
    ast.parse(source, filename=f"{path}:cell-{index}")
print("notebook AST: PASS")
PY
uvx ruff check tests/experiments/test_<notebook>.py
uvx ty check tests/experiments/test_<notebook>.py
git diff --check
```

Do not call a local contract test “training succeeded.” A real artifact claim requires actual input materialization, fresh transformer fitting, training logs/metrics, ONNX Runtime validation, and the absolute final artifact path. Do not claim S3 publication, registration, deployment, or live inference without separate authorized evidence.

For the production-refit/category-vocabulary pattern, see `references/production-transformer-refit.md`.

See `references/standalone-retraining-contract.md` for reusable correction patterns.
