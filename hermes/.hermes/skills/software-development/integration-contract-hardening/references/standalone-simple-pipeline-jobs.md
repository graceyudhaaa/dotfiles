# Standalone Simple-Pipeline Jobs

## When this applies

Use this recipe when a repository has executable scripts under `pipelines/**/jobs`, runs them directly, and does not build a project-specific Docker image. Sherlock is the reference case: the job directory is the execution boundary, while shared libraries may be supplied separately by the processing image.

## Implementation pattern

- Treat each job as a standalone entry point, not merely a module in a package.
- Do not add imports such as `from pipelines.<...>.jobs.<helper> import ...` to executable jobs.
- Do not import a sibling helper when that import only works with the repository root on `PYTHONPATH`.
- Put the pure helpers required by the job in that executable file when the job must run independently.
- Keep optional transport/shared-library imports inside the publishing function. This permits syntax checks, `--help`, and local payload tests without loading the transport dependency at module import time.
- Keep CLI parsing, filesystem access, AWS access, and network publishing out of module import time.
- A package `__init__.py` may support tests or tooling, but it does not replace direct-execution verification.

## Verification recipe

From the job's own directory, run the smallest safe command:

```bash
python3 -m py_compile send_to_polaris.py
uv run --no-project --with pandas python send_to_polaris.py --help
```

Then verify direct file loading independently of package imports:

```python
import importlib.util
from pathlib import Path

path = Path("send_to_polaris.py")
spec = importlib.util.spec_from_file_location("standalone_job", path)
assert spec is not None and spec.loader is not None
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
```

Scan executable jobs for prohibited imports and add a regression test that loads the target file by path. For a contract change, also construct representative local fixtures and assert the final envelope and catalog-safe keys without contacting external systems.

If the canonical harness is unavailable, use a temporary `/tmp/hermes-verify-*.py` probe and label its result **ad-hoc verification**. Report the exact PASS marker and cleanup path; never relabel that probe as a green suite.

## Sherlock contract example

For the DWH-5922 Polaris payload work, the standalone entry point is:

`/home/grace_yudha/code/sherlock/pipelines/seller_segmentation/jobs/send_to_polaris.py`

The payload helpers were kept in that file rather than imported from a `polaris_payload.py` sibling. The verification covered:

- direct standalone loading;
- absence of `from pipelines`, `import pipelines`, `from polaris_payload`, and `import polaris_payload`;
- behavior/history merge by `user_id_category`;
- exact directory-defined `HAS_NOT_PURCHASE_*` keys;
- the `{sync_id, data}` envelope;
- direct `--help` execution from the jobs directory.

The updated shared `scarlet-mlops` package still needs to be present in the runtime processing image for live Polaris publishing. That deployment dependency is distinct from the Sherlock job's standalone import-path requirement.
