# Cloud-backed contract migration checklist

Use this checklist when a pipeline reads cloud snapshots and publishes an externally consumed contract.

## Discovery

1. Inspect the current publisher, snapshot loader, retry loop, checkpoint writer, CLI, pipeline wiring, and environment config.
2. Inspect the installed client signature:

```bash
uv run python - <<'PY'
import inspect
from scarlet_mlops.polaris import PolarisClient
print(inspect.signature(PolarisClient.publish))
PY
```

3. Record whether an ordering/partition keyword actually exists. Never invent one from the RFC prose.

## Contract implementation

- Preserve the old payload builder and publisher as the default compatibility path.
- Add a pure adapter from internal deltas to the RFC event shape.
- Validate the final event immediately before transport serialization.
- Make ordering deterministic: stable segment ordering, deduplicated/sorted IDs, and explicit conflict semantics.
- Use separate checkpoint keys or a validated schema discriminator for each contract version.
- Save a successful snapshot only after all requests succeed; save only unsent work after retry exhaustion.

## Fixture workflow

```bash
aws s3api list-objects-v2 \
  --bucket <bucket> \
  --prefix <prefix> \
  --query 'Contents[].Key' --output text

mkdir -p tests/fixtures/<domain>
aws s3 cp s3://<bucket>/<newest-key> tests/fixtures/<domain>/<basename>
aws s3 cp s3://<bucket>/<previous-key> tests/fixtures/<domain>/<basename>
```

Then inspect only metadata:

```bash
uv run python - <<'PY'
from pathlib import Path
import pandas as pd
for path in sorted(Path("tests/fixtures/<domain>").glob("*.csv")):
    frame = pd.read_csv(path)
    print(path, frame.shape, list(frame.columns))
PY
```

Do not print full rows or identifiers. If `*.csv` is ignored, use `git add -f` only for the approved fixture paths after checking repository policy and file sizes.

## Offline verification

Test the RFC event model, aggregation, one-request-per-event transport behavior, retry pending-work semantics, version-specific checkpoint behavior, and deterministic real-fixture transformation. Run focused tests, then the full suite, Ruff, compilation, and `git diff --check`.

Document and execute a dry-run command that uses local fixture paths, explicit connection/topic arguments, an explicit contract version, and `--dry_run`. The command must load and transform data but must not instantiate a live publisher or write checkpoints. Require a log line such as:

```text
Dry run enabled; no work was published or checkpointed
```

This is evidence of local contract preparation only, not evidence of successful cloud delivery.
