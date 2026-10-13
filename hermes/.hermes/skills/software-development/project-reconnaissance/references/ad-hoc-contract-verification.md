# Ad-hoc contract verification

Use this only as supplemental evidence when the repository's canonical suite is unavailable, inconclusive, or insufficiently focused.

1. Allocate a temporary script with an OS-safe name:
   ```python
   import tempfile
   handle = tempfile.NamedTemporaryFile(
       prefix="hermes-verify-", suffix=".py", delete=False
   )
   path = handle.name
   handle.close()
   ```
2. Write a narrow executable probe using the project interpreter. For uv projects, invoke it explicitly with `uv run python /tmp/hermes-verify-<suffix>.py` rather than relying on host `python`; this prevents a system interpreter from producing a false dependency failure. For cloud-backed definitions, inject fakes for sessions, builders, processors, and workflow classes rather than creating clients.
3. Assert externally meaningful contracts: graph order and dependencies, resource/script paths, input/output destinations, tags, and import-only side-effect safety. If a probe fails because its temporary fake or import harness is malformed, fix and rerun the harness; do not misclassify a harness error as a product blocker.
4. Run the probe in a separate command from cleanup, for example:
   ```bash
   .venv/bin/python /tmp/hermes-verify-<suffix>.py
   ```
5. Record the exact command, exit code, PASS marker, and any warnings. Call the result **ad-hoc verification**, never “full suite green.”
6. Clean up separately with `Path.unlink(missing_ok=True)` when possible. If cleanup is blocked, report the remaining path instead of hiding it.

Separating execution and cleanup preserves the verification result when a command policy blocks a compound command containing deletion.
