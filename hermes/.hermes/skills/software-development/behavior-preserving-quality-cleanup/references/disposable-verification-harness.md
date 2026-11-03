# Disposable Focused Verification Harness

Use this for a fresh behavioral probe after implementation when repository tests should not be modified.

## Pattern

- Create with `tempfile.NamedTemporaryFile(mode="w", suffix=".py", prefix="hermes-verify-", dir="/tmp", delete=False)`.
- Put the repository root on `sys.path` before importing project modules because the script executes from `/tmp`.
- Invoke the exact temporary path, not only its basename.
- Exercise the changed behavior directly: normal output, null/empty output, timeout propagation, and unexpected-exception propagation as applicable.
- Remove the file in `finally` and verify it no longer exists.
- Record the result as ad-hoc verification; it does not establish that the canonical test suite is green.

## Minimal cleanup skeleton

```python
with tempfile.NamedTemporaryFile(
    mode="w", suffix=".py", prefix="hermes-verify-", dir="/tmp", delete=False
) as handle:
    path = pathlib.Path(handle.name)
    handle.write(script)

try:
    result = terminal(f"{python} {path}", workdir=str(repo_root), timeout=180)
finally:
    path.unlink(missing_ok=True)
```

Keep credentials, external calls, and deployment side effects out of the harness unless the user explicitly authorizes them.
