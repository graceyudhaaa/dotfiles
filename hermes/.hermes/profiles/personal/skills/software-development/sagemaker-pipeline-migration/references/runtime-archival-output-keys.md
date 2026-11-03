# Runtime archival output keys

Use this recipe when a SageMaker Processing step must archive each execution's artifacts under a date path while the pipeline definition is published once.

## Contract

Keep the S3 destination stable, but choose a local source that the Processing user can write:

```python
ProcessingOutput(
    # `/opt/ml/processing/output` may be replaced by SageMaker with a
    # root-owned runtime mount when the image runs as a non-root user.
    source="/opt/ml/code/output",
    destination="s3://bucket/models/",
)
```

Do not infer runtime writability from Dockerfile ownership alone. SageMaker may replace `/opt/ml/processing/output` at job startup. An image-owned path such as `/opt/ml/code/output` avoids that mount permission trap while remaining a valid absolute `ProcessingOutput.source`.

The task owns the dynamic relative path and should explicitly create it before invoking the exporter:

```python
from datetime import UTC, date, datetime
from pathlib import Path


def archival_output_dir(root: Path, export_date: date | None = None) -> Path:
    export_date = export_date or datetime.now(UTC).date()
    return root / export_date.strftime("%Y/%m/%d")


archival_dir = archival_output_dir(output_root)
archival_dir.mkdir(parents=True, exist_ok=True)
```

If the exporter writes `users/user_tower.onnx` and `ads/ad_tower.onnx` below that directory, the resulting keys are:

```text
models/YYYY/MM/DD/users/user_tower.onnx
models/YYYY/MM/DD/ads/ad_tower.onnx
```

Do not use a static date, a pipeline `Join`, or a pipeline execution variable to create the key. The Processing container must resolve the date during task execution.

## Publish-once lifecycle

Keep deployment and recurring execution as distinct actions:

- `upsert_pipeline()` builds the graph and calls `pipeline.upsert(...)` once during deployment.
- `start_existing_pipeline()` references the named, already-published pipeline and calls only `pipeline.start()`.
- The scheduler normally invokes the start-only action. If a particular deployment job is explicitly responsible for publishing a changed definition before execution, expose a named `upsert-and-start` action that performs `upsert_pipeline()` followed by `start_existing_pipeline()`; do not change unrelated schedulers to rebuild definitions implicitly.
- Do not perform either action on module import. Keep AWS execution out of local verification.

## Offline verification

A focused test should fix the date and assert the exact relative path:

```python
assert archival_output_dir(root, date(2026, 8, 14)) == root / "2026/08/14"
```

Also inspect the pipeline source or AST to verify that:

- the Processing destination is the stable root;
- pipeline construction has no date formatting/interpolation;
- the deployment entrypoint calls the upsert action;
- the scheduled-start action contains no upsert call.

For a user-requested fresh probe, create a temporary script with `tempfile.NamedTemporaryFile(prefix="hermes-verify-", dir="/tmp")`, run it with the project's interpreter (for example `uv run python <script>`), capture its exact PASS marker and exit status, and remove it in `finally`. Report this as ad-hoc verification, separate from canonical test-suite results.
