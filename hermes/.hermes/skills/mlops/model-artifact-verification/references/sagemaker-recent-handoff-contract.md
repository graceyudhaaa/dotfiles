# SageMaker Recent Handoff Contract

Use this reference when a retraining exporter publishes a mutable `models/recent/` handoff consumed by a Processing inference job.

## Contract checklist

- One `ProcessingInput` mounts the complete handoff directory.
- Stable files are present:
  - `user_tower.onnx`
  - `ad_tower.onnx`
  - `user_transformer.json`
  - `ad_transformer.json`
  - `training_manifest.json`
- The manifest has a supported `schema_version`.
- `final_files` contains exactly the four payload names, with no omissions or extras.
- Every payload exists locally beside the manifest.
- Every manifest URI equals `<expected_recent_uri>/<filename>`.
- Inference loads only the stable names after verification.
- An old timestamped filename is absent from source.

## Minimal verifier pattern

```python
from pathlib import Path
import json


def verify_recent_model_handoff(
    handoff_dir: Path,
    *,
    expected_base_uri: str,
) -> dict:
    manifest_path = handoff_dir / "training_manifest.json"
    if not manifest_path.is_file():
        raise ValueError("missing training_manifest.json")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("schema_version") != 1:
        raise ValueError("unsupported training manifest schema")

    payload_names = {
        "user_tower.onnx",
        "ad_tower.onnx",
        "user_transformer.json",
        "ad_transformer.json",
    }
    final_files = manifest.get("final_files")
    if not isinstance(final_files, dict) or set(final_files) != payload_names:
        raise ValueError("manifest final_files does not match the handoff contract")

    base_uri = expected_base_uri.rstrip("/")
    for name in payload_names:
        if not (handoff_dir / name).is_file():
            raise ValueError(f"missing required artifact: {name}")
        if final_files[name] != f"{base_uri}/{name}":
            raise ValueError(f"wrong manifest URI for {name}")
    return manifest
```

Adapt the error messages and typing to the repository, but keep the fail-closed behavior. Do not list S3 or download inside this helper.

## ProcessingOutput permission probe

A source-level `mkdir` is necessary but may not be sufficient when SageMaker overlays a runtime-created directory:

```python
output_path = Path("/opt/ml/processing/output/users_features")
output_path.mkdir(parents=True, exist_ok=True)
probe = output_path / ".write_probe"
probe.write_text("ok", encoding="utf-8")
probe.unlink()
```

Use the probe in a container-level or authorized STG test only; do not leave probe files in production outputs. Static tests should assert the exact child-directory creation and the intended Docker runtime-user contract.

## Verification boundaries

Offline verification can establish:

- the pipeline mounts `<s3_output_uri>/models/recent/`;
- the task uses stable filenames;
- the manifest verifier rejects incomplete or cross-prefix fixtures;
- the Docker target has the intended write-capable runtime user.

It cannot establish that a live S3 prefix contains a particular run or that SageMaker mounted it successfully. For live STG verification, log the manifest `run_id`, expected S3 base URI, all five local filenames, and successful creation of `validation.json`; obtain readiness confirmation before starting the job.
