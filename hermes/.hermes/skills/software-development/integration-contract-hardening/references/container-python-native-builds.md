# Container Python Native-Build Debugging Reference

## Symptom pattern

A slim Python image can fail during `pip install -r requirements.txt` when a dependency has no compatible wheel and pip selects a source distribution. For `mysqlclient`, an error like:

```text
Exception: Can not find valid pkg-config name.
Specify MYSQLCLIENT_CFLAGS and MYSQLCLIENT_LDFLAGS env vars manually
```

indicates that the package's build metadata cannot discover the MySQL/MariaDB client configuration. It is not, by itself, evidence that pip or `mysqlclient` is incompatible with the Python version.

## Evidence-driven fix

1. Read the full build log and identify the failing phase. A package-manager/build-metadata error is different from a compiler/linker error and different again from a Docker image-export timeout.
2. Inspect a working sibling Dockerfile. In Debian slim images, `default-libmysqlclient-dev` supplies development headers/libraries, while `pkg-config` supplies the discovery command and `.pc` lookup path. Installing only the former can leave `mysqlclient` unable to resolve its flags.
3. Add `pkg-config` to the existing APT install list. Prefer the supported discovery path over hardcoded `MYSQLCLIENT_CFLAGS`/`MYSQLCLIENT_LDFLAGS` unless the package metadata proves that a supported package is unavailable.
4. Add a focused contract test that reads the Dockerfile and asserts both package names. Run the test before the edit to confirm RED, then after the edit to confirm GREEN.

Minimal dependency declaration:

```dockerfile
RUN apt-get update && \\
    apt-get install -y --no-install-recommends pkg-config \\
        uwsgi gcc build-essential libgomp1 default-libmysqlclient-dev && \\
    apt-get clean && \\
    rm -rf /var/lib/apt/lists/*
```

## Verification sequence

Build the actual image, without pushing it:

```bash
docker build --pull --progress=plain \\
  -t pricing-price-sync-cron:mysqlclient-pkg-config \\
  -f Dockerfile-cron .
```

Require exit code 0. Seeing `Successfully built mysqlclient` proves only that the extension wheel compiled; a later export/unpack timeout still means the image build is incomplete. If the build is large, use a tracked background process or a terminal command with a sufficient timeout, and report build-layer success separately from command completion.

Then verify the runtime extension without starting cron, Django, or external services:

```bash
docker run --rm --entrypoint python pricing-price-sync-cron:mysqlclient-pkg-config \\
  -c 'import MySQLdb; print(MySQLdb.version_info)'
```

Expected output is a successful version tuple such as `(2, 2, 8, 'final', 0)`.

## Safe ad-hoc probes

When the canonical test harness is unavailable, create a disposable probe with an OS-safe path and explicit cleanup:

```python
from pathlib import Path
import tempfile

with tempfile.NamedTemporaryFile(
    mode="w", prefix="hermes-verify-", suffix=".py", dir="/tmp", delete=False
) as handle:
    probe = Path(handle.name)
try:
    # write assertions, run the probe, and preserve exit status
    pass
finally:
    probe.unlink(missing_ok=True)
```

The probe should assert the changed behavior directly, print an explicit PASS marker and exit code, and be reported as **ad-hoc verification** rather than “suite green.” If a full rebuild inside the probe exceeds the tool wrapper's timeout, clean up the abandoned file and run a narrower probe against the already-built image; do not treat the timeout as a package failure.

## Reporting boundaries

Keep these results distinct:

- focused Dockerfile contract test;
- Ruff/type-check results for the new test;
- full Docker build result and the phase where it completed or failed;
- `MySQLdb` runtime smoke test;
- application tests blocked by missing imports, services, or resource limits.

Do not change `requirements.txt`, remove unrelated instrumentation, or deploy/push while fixing this narrow build dependency unless separate evidence and explicit scope require it.
