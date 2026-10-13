# SageMaker Native Teardown Case

## Symptom

A training process can finish all epochs and write `/opt/ml/model` artifacts, then emit `Segmentation fault (core dumped)` and exit code 139. Treat this as a process-lifecycle failure until the final successful application boundary is disproven.

## Provenance checks

Record the chain:

```text
source commit → CI job → Docker target → ECR digest → pipeline definition → training job
```

A mutable tag such as `stg-retraining` does not prove that the running container was built from the current branch. Inspect the packaged source inside the exact image and record its digest.

## PyTorch/PyArrow teardown checks

`torch.utils.data.DataLoader` does not expose a public `shutdown()` method. Persistent worker shutdown is implemented on the active iterator as `_shutdown_workers()`. Cleanup must unwrap loader wrappers, call the iterator method when present, clear the iterator reference, drop loader/dataset/trainer references, run `gc.collect()`, and only then call `pyarrow.fs.finalize_s3()`.

A source-string test such as `assert "loader.shutdown()" in source` is insufficient. Use a behavioral test with an iterator double and assert that `_shutdown_workers()` is actually called.

## Acceptance checklist

- [ ] Log identifies the last successful application message and exact exit code.
- [ ] Image URI and immutable digest are recorded.
- [ ] Packaged training script contains the intended cleanup implementation.
- [ ] Regression test exercises worker-iterator shutdown behavior.
- [ ] Focused tests pass.
- [ ] Ruff/type/compile checks are reported separately.
- [ ] Pipeline is upserted after the image is published.
- [ ] Staging run exits 0 after artifact writes.
- [ ] Model artifact is read back and validated.

## Incident-derived lesson

When a claimed fix is present in a new image but the failure recurs, do not stop at source presence. Verify that the runtime object supports the called API, that cleanup is reachable, and that destruction order releases native resources before global finalization.
